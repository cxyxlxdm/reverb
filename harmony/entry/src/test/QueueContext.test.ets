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
