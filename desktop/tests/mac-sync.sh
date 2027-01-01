#!/bin/bash
# macOS only. Real Swift session over loopback, no app database or production identity.
set -eu
cd "$(dirname "$0")"/../..
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/Check.swift" <<'SWIFT'
import Foundation
import Network
enum LanSyncIdentity { struct Material { let deviceId: String, name: String } }
enum Log {
    static func i(_ tag: String, _ text: String) {}
    static func w(_ tag: String, _ text: String) {}
}
@main struct Check {
    static func main() async throws {
        let port = NWEndpoint.Port(rawValue: UInt16(CommandLine.arguments[1])!)!
        let conn = NWConnection(host: "127.0.0.1", port: port, using: .tcp)
        let value = String(repeating: "音", count: 100000)
        let session = LanSyncSession(identity: .init(deviceId:"test", name:"Mac"), connection: conn,
            initiator: true, buildSnapshot: { "\"" + value + "\"" }, applySnapshot: { data in
                precondition(data.contains("Desktop"))
                return [:]
            }, confirm: { _, pin in
                FileHandle.standardOutput.write(Data((pin + "\n").utf8))
                return true
            }, stage: { _,_,_ in })
        _ = try await session.run()
        let ep = Episode(id:"ep", title:"Desk", description:"", audioUrl:"https://example.org/a.mp3",
                         artworkUrl:"", podcastTitle:"Show")
        let live = session.makeLive(provider: {
            LanPlaybackStatus(episode:ep, positionMs:5000, durationMs:30000, playing:true, rate:1, atMs:0)
        }, pauseForTake: {
            LanPlaybackStatus(episode:ep, positionMs:8750, durationMs:30000, playing:false, rate:1, atMs:0)
        }, onPeer: { _,_ in }, onTaken: { _,_ in }, onEnded: {})!
        await live.run()
        session.close()
    }
}
SWIFT
swiftc -enable-bare-slash-regex macos/Sources/Reverb/{Data/{Models,Station},Sync/LanSync{Session,Crypto,Wire,Live}}.swift "$tmp/Check.swift" -o "$tmp/check"
cat desktop/ui/{feed,settings,sync}.js > "$tmp/test.cjs"
cat >> "$tmp/test.cjs" <<'JS'
const net=require('node:net'),assert=require('node:assert/strict');
let peer,audio;
const isAudius=()=>false;
const deadline=setTimeout(()=>process.exit(1),15000);
const server=net.createServer(async socket=>{
  server.close();
  const stream=socket.iterator();
  let buf=Buffer.alloc(0);
  async function read(size) {
    while (buf.length<size) buf=Buffer.concat([buf,(await stream.next()).value]);
    const result=buf.subarray(0,size);
    buf=buf.subarray(size);
    return result;
  }
  async function transport(op,msg) {
    if (op==='read') return (await read((await read(4)).readUInt32BE())).toString();
    const size=Buffer.alloc(4);
    size.writeUInt32BE(Buffer.byteLength(msg));
    socket.write(Buffer.concat([size,Buffer.from(msg)]));
  }
  const pin=new Promise(resolve=>peer.stdout.once('data',data=>resolve(data.toString().trim())));
  await exchange(transport,false,async code=>{assert.equal(code,await pin);return true;},
    data=>assert.equal(data,'音'.repeat(100000)),()=>({name:'Desktop'}),async(send,receive)=>{
      const result=await handoffSession(send,receive,(ep,pos,take)=>{
        assert.equal(ep.id,'ep');
        assert.equal(pos,5000);
        take();
      },()=>{});
      assert.equal(result.seconds,8.75);
      assert.equal(result.entry.media,'https://example.org/a.mp3');
    });
  socket.end();
});
server.listen(0,'127.0.0.1',()=>{
  peer=require('node:child_process').spawn(process.argv[2],[String(server.address().port)],{stdio:['ignore','pipe','inherit']});
  peer.on('exit',code=>{assert.equal(code,0);clearTimeout(deadline);console.log('Swift ↔ Desktop LAN v1 passed');});
});
JS
node "$tmp/test.cjs" "$tmp/check"
