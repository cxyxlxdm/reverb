import { describe, it, expect } from '@ohos/hypium';
import { LocalMusic } from '../main/ets/store/LocalMusic';

export default function localMusicTest(): void {
  describe('LocalMusic', () => {
    it('只允许私有目录下的音频', 0, () => {
      expect(LocalMusic.audio('../a.m4a')).assertFalse();
      expect(LocalMusic.audio('.import.mp3')).assertFalse();
      expect(LocalMusic.audio('a.txt')).assertFalse();
      expect(LocalMusic.audio('歌手 - Title.MP3')).assertTrue();
      const ep = LocalMusic.episode('歌手 - Title - 2.mp3');
      expect(ep.podcastTitle).assertEqual('歌手');
      expect(ep.title).assertEqual('Title - 2');
    });
    it('多时间标签排序并过滤无效行', 0, () => {
      const lines = LocalMusic.parse('[01:00][00:03.25]A\n[00:60]X\n[ar:test]\n[00:00.50]B');
      expect(lines.length).assertEqual(3);
      expect(lines[0].time).assertEqual(500);
      expect(lines[1].time).assertEqual(3250);
      expect(lines[2].time).assertEqual(60000);
    });
  });
}
