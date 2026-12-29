import { InboxReading, inboxPrefixCount } from '../main/ets/store/InboxReading';
import { HOME_LATEST_MAX, playInboxEpisode } from '../main/ets/playback/InboxPlayback';
import { describe, it, expect } from '@ohos/hypium';
import { Episode } from '../main/ets/model/Models';
import { QueueContext } from '../main/ets/playback/QueueContext';

function episode(id: string): Episode {
  return { id: id, title: id, description: '', audioUrl: id, artworkUrl: '', podcastTitle: '',
    durationSec: 0, pubDate: '', feedUrl: '', transcriptUrl: '', transcriptType: '', chaptersUrl: '', chaptersType: '' };
}

export default function queueContextTest(): void {
  describe('QueueContext', () => {
    it('关闭时按实际播放项保留随机顺序，换集解析中的游标不影响恢复', 0, () => {
      const list = [episode('a'), episode('b'), episode('c')];
      const context = new QueueContext(list, 1, [2, 0, 1], 2);
      const saved = context.snapshot(list[0]);
      context.episodes.splice(0, 1);
      context.shuffle.reverse();
      expect(saved.episodes[saved.index].id).assertEqual('a');
      expect(saved.cursor).assertEqual(1);
      expect(saved.following([])?.id).assertEqual('b');
      const single = context.snapshot(episode('other'));
      expect(single.episodes.length).assertEqual(1);
      expect(single.episodes[single.index].id).assertEqual('other');
      expect(single.cursor).assertEqual(-1);
    });
    it('缓存第八十行在头部新增十集时保持原位，往期补齐不算更新', 0, () => {
      const full: Episode[] = [];
      for (let i = -9; i <= 130; i++) full.push(episode(String(i)));
      const cache = full.slice(10, 110);
      const n = inboxPrefixCount(cache, full);
      expect(n).assertEqual(10);
      expect(full.slice(n)[79].id).assertEqual(cache[79].id);
      expect(inboxPrefixCount(cache, full.slice(10))).assertEqual(0);
      expect(inboxPrefixCount(cache, [episode('other')])).assertEqual(0);
    });
    it('只把已订阅节目上次首集之前的单集算作新增', 0, () => {
      const old = episode('old');
      old.feedUrl = 'A';
      const update = episode('update');
      update.feedUrl = 'A';
      const archive = episode('archive');
      archive.feedUrl = 'B';
      const previous = new InboxReading([old], {}, '', new Set<string>());
      const all = [archive, update, old];
      const now = new InboxReading(all, previous.heads, '', new Set<string>());
      expect(now.boundary).assertEqual(1);
      expect(now.rows[0].id).assertEqual('update');
      const visible = new InboxReading(all, previous.heads, 'A', new Set<string>(['update']));
      expect(visible.rows.length).assertEqual(1);
      expect(visible.rows[0].id).assertEqual('old');
      expect(new InboxReading([update], previous.heads, '', new Set<string>()).boundary).assertEqual(0);
      expect(new InboxReading(all, now.heads, '', new Set<string>()).boundary).assertEqual(0);
    });

    it('首页第三集仍能按追更模式续播第四集', 0, () => {
      const all = [episode('A'), episode('B'), episode('C'), episode('D')];
      const preview = all.slice(0, HOME_LATEST_MAX);
      expect(preview.length).assertEqual(3);
      const plays: string[] = [];
      const play = (e: Episode, list: Episode[], tag: string): void => {
        const index = list.findIndex((item: Episode) => item.id === e.id);
        const next = new QueueContext(list, index).following([]);
        plays.push(tag + ':' + next?.id);
      };
      playInboxEpisode(preview[2], all, play);
      playInboxEpisode(all[2], all, play);
      playInboxEpisode(preview[2], [all[0]], play);
      expect(plays.join(',')).assertEqual('inbox:D,inbox:D');
    });
    it('预告与实播跳过已手动排入的单集', 0, () => {
      const context = new QueueContext([episode('A'), episode('B'), episode('C')], 0);
      const played = context.inserting(episode('X')).inserting(episode('B'));
      expect(context.following([episode('X'), episode('B')])?.id).assertEqual('C');
      expect(played.episodes[played.index + 1].id).assertEqual('C');
      expect(played.episodes.length).assertEqual(4);
      expect(context.following(context.episodes) === null).assertTrue();
    });
    it('手动插播保留已洗好的随机表与游标', 0, () => {
      const context = new QueueContext([episode('A'), episode('B'), episode('C')], 0, [2, 0, 1], 1);
      const played = context.inserting(episode('X'));
      expect(played.cursor).assertEqual(2);
      expect(played.shuffle.map((i: number) => played.episodes[i].id).join('')).assertEqual('CAXB');
      expect(played.inserting(episode('B')).following([]) === null).assertTrue();
    });
  });
}
