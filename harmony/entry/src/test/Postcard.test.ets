import { describe, it, expect } from '@ohos/hypium';
import { emptyPodcast } from '../main/ets/model/Models';
import { channelArtwork, postcardText, shareCaption } from '../main/ets/util/Postcard';

export default function postcardTest(): void {
  describe('Postcard', () => {
    it('requiresAMatchingFeedForArtwork', 0, () => {
      const show = emptyPodcast();
      show.artworkUrl = 'channel';
      expect(channelArtwork('', [show])).assertEqual('');
      show.feedUrl = 'rss';
      expect(channelArtwork('other', [show])).assertEqual('');
      expect(channelArtwork('rss', [show])).assertEqual('channel');
    });

    it('onlyAddsTheWebsiteWhenEnabled', 0, () => {
      const name = postcardText('夜航船 https://example.org/rss?token=test');
      expect(shareCaption(name, '来自余音 · Reverb', false)).assertEqual('夜航船');
      expect(shareCaption(name, '来自余音 · Reverb', true))
        .assertEqual('夜航船\n\n来自余音 · Reverb\nhttps://cxyxl.cn/reverb/');
    });
  });
}
