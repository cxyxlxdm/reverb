import { describe, it, expect } from '@ohos/hypium';
import { postcardText, shareCaption } from '../main/ets/util/Postcard';

export default function postcardTest(): void {
  describe('Postcard', () => {
    it('onlyAddsTheWebsiteWhenEnabled', 0, () => {
      const name = postcardText('夜航船 https://example.org/rss?token=test');
      expect(shareCaption(name, '来自余音 · Reverb', false)).assertEqual('夜航船');
      expect(shareCaption(name, '来自余音 · Reverb', true))
        .assertEqual('夜航船\n\n来自余音 · Reverb\nhttps://cxyxl.cn/reverb/');
    });
  });
}
