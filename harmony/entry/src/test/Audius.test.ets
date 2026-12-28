import { describe, it, expect } from '@ohos/hypium';
import { Audius, isMusic, musicKey } from '../main/ets/net/Audius';
import { LocalMusic } from '../main/ets/store/LocalMusic';

const PUBLIC = '{"id":"Ab123","title":" Test ","duration":42,"user":{"name":"Artist"},' +
  '"is_available":true,"is_unlisted":false,"is_streamable":true,"is_stream_gated":false,"access":{"stream":true}}';

function countRows(row: string): number {
  return Audius.parse(JSON.parse('{"data":[' + row + ']}') as Record<string, Object>).length;
}

export default function audiusTest(): void {
  describe('Audius', () => {
    it('trendingMatchesGenreNotTitle', 0, () => {
      const row = PUBLIC.replace('" Test "', '"Pop","genre":"Jazz"');
      const response = JSON.parse('{"data":[' + row + ']}') as Record<string, Object>;
      expect(Audius.parse(response, 'Jazz').length).assertEqual(1);
      expect(Audius.parse(response, 'Pop').length).assertEqual(0);
    });
    it('公开曲目去重，只使用来源编号', 0, () => {
      expect(countRows(PUBLIC + ',' + PUBLIC)).assertEqual(1);
      const song = Audius.parse(JSON.parse('{"data":[' + PUBLIC + ']}') as Record<string, Object>)[0];
      expect(song.title).assertEqual('Test');
      expect(song.podcastTitle).assertEqual('Artist');
      expect(song.durationSec).assertEqual(42);
      expect(song.audioUrl).assertEqual('audius-track:Ab123');
      expect(Audius.stream(song.id)).assertEqual('https://api.audius.co/v1/tracks/Ab123/stream');
      expect(isMusic(song)).assertTrue();
      expect(musicKey(song)).assertEqual(song.id);
      expect(LocalMusic.audio(musicKey(song))).assertFalse();
    });
    it('过滤私有、付费、受限和权限字段缺失的结果', 0, () => {
      expect(countRows(PUBLIC.replace('is_available', 'missing'))).assertEqual(0);
      expect(countRows(PUBLIC.replace('unlisted":false', 'unlisted":true'))).assertEqual(0);
      expect(countRows(PUBLIC.replace('streamable":true', 'streamable":false'))).assertEqual(0);
      expect(countRows(PUBLIC.replace('gated":false', 'gated":true'))).assertEqual(0);
      expect(countRows(PUBLIC.replace('stream":true', 'stream":"true"'))).assertEqual(0);
      expect(countRows(PUBLIC.replace('"access":', '"access_authorities":["x"],"access":'))).assertEqual(0);
      expect(countRows(PUBLIC.replace('"access":', '"allowed_api_keys":["x"],"access":'))).assertEqual(0);
    });
    it('拒绝路径和替换地址', 0, () => {
      expect(countRows(PUBLIC.replace('Ab123', '../other'))).assertEqual(0);
      expect(Audius.stream('audius-track:id?')).assertEqual('');
      const song = Audius.episode('audius-track:ok', 'Test', '', 0);
      song.audioUrl = 'https://example.invalid/';
      expect(Audius.allowed(song, true)).assertFalse();
    });
    it('关闭开关时屏蔽在线歌曲，保留本地键', 0, () => {
      const song = Audius.episode('audius-track:ok', 'Test', '', 0);
      const local = LocalMusic.episode('A - B.mp3');
      expect(Audius.allowed(song, false)).assertFalse();
      expect(Audius.allowed(song, true)).assertTrue();
      expect(Audius.allowed(local, false)).assertTrue();
      expect(isMusic(local)).assertTrue();
      expect(musicKey(local)).assertEqual('A - B.mp3');
      expect(isMusic(null)).assertFalse();
    });
  });
}
