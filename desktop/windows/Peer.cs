using System.Buffers.Binary;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Text;
using System.Text.Json;

sealed partial class Reverb
{
    // One explicit pairing at a time. Bind only the selected interface, never Any.
    sealed class Peer : IDisposable
    {
        TcpClient? socket;
        TcpListener? listener;
        readonly CancellationTokenSource lifetime = new(TimeSpan.FromMinutes(4));
        public void Dispose()
        {
            lifetime.Cancel();
            listener?.Stop();
            socket?.Dispose();
            lifetime.Dispose();
        }
        public static bool Local(IPAddress ip)
        {
            byte[] b = ip.GetAddressBytes();
            return b.Length == 4 && (b[0] is 10 or 127 || b[0] == 192 && b[1] == 168 ||
                b[0] == 172 && b[1] is >= 16 and <= 31);
        }
        public static string Addresses() => JsonSerializer.Serialize(NetworkInterface.GetAllNetworkInterfaces()
            .Where(n => n.OperationalStatus == OperationalStatus.Up)
            .SelectMany(n => n.GetIPProperties().UnicastAddresses).Select(a => a.Address)
            .Where(a => Local(a) && !IPAddress.IsLoopback(a)).Select(a => a.ToString()).Distinct());

        public async Task<string> Run(string op, string data)
        {
            using var timeout = CancellationTokenSource.CreateLinkedTokenSource(lifetime.Token);
            timeout.CancelAfter(TimeSpan.FromSeconds(op == "connect" ? 7 : 90));
            var token = timeout.Token;
            if (op is "connect" or "listen") {
                var address = IPEndPoint.Parse(data);
                if (!Local(address.Address) || address.Port < 1024 || address.ToString() != data)
                    throw new IOException();
                if (op == "listen") {
                    listener = new TcpListener(address);
                    listener.Start(1);
                } else {
                    socket = new TcpClient(AddressFamily.InterNetwork);
                    await socket.ConnectAsync(address.Address, address.Port, token);
                }
            } else if (op == "accept") {
                var accepted = await listener!.AcceptTcpClientAsync(token);
                if (token.IsCancellationRequested || !Local(((IPEndPoint)accepted.Client.RemoteEndPoint!).Address)) {
                    accepted.Dispose();
                    throw new IOException();
                }
                socket = accepted;
                listener.Stop();
            } else {
                var stream = socket!.GetStream();
                byte[] header = new byte[4];
                if (op == "read") {
                    await stream.ReadExactlyAsync(header, token);
                    int size = BinaryPrimitives.ReadInt32BigEndian(header);
                    if (size <= 0 || size > 8 << 20) throw new IOException();
                    var bytes = new byte[size];
                    await stream.ReadExactlyAsync(bytes, token);
                    return new UTF8Encoding(false, true).GetString(bytes);
                }
                if (op != "write") throw new IOException();
                var body = Encoding.UTF8.GetBytes(data);
                if (body.Length == 0 || body.Length > 8 << 20) throw new IOException();
                BinaryPrimitives.WriteInt32BigEndian(header, body.Length);
                await stream.WriteAsync(header, token);
                await stream.WriteAsync(body, token);
            }
            return "ok";
        }
    }

    Peer? peer;
    async Task<string> Pair(string data)
    {
        using var doc = JsonDocument.Parse(data);
        var op = doc.RootElement.GetProperty("op").GetString()!;
        if (op == "addresses") return Peer.Addresses();
        if (op == "close") {
            peer?.Dispose();
            peer = null;
            return "ok";
        }
        if (op is "connect" or "listen") {
            if (peer != null) throw new IOException();
            peer = new Peer();
        }
        return await peer!.Run(op, doc.RootElement.GetProperty("data").GetString()!);
    }
}
