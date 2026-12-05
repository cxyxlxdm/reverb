import { describe, it, expect } from '@ohos/hypium';
import { FeedAliasResolver } from '../main/ets/net/FeedAliasResolver';

/** H320:小宇宙源自动换址的识别与白名单边界(纯逻辑,不发网络请求)。 */
export default function feedAliasResolverTest(): void {
  describe('FeedAliasResolver', () => {
    it('只识别小宇宙源', 0, () => {
      expect(FeedAliasResolver.isXyzFeed('https://feed.xyzfm.space/q88r8mmm6v8q')).assertTrue();
      expect(FeedAliasResolver.isXyzFeed('http://feed.xyzfm.space/tewruhycd3hp')).assertTrue();
      expect(FeedAliasResolver.isXyzFeed('https://feed.xyzfm.space/')).assertFalse();
      expect(FeedAliasResolver.isXyzFeed('https://rssgen.podwise.ai/rss/xyz/abc')).assertFalse();
      expect(FeedAliasResolver.isXyzFeed('https://feed.example.com/q88r8mmm6v8q')).assertFalse();
    });

    it('换址目标必须在白名单内', 0, () => {
      expect(FeedAliasResolver.isAllowedTarget('https://rssgen.podwise.ai/rss/xyz/q88r8mmm6v8q')).assertTrue();
      expect(FeedAliasResolver.isAllowedTarget('http://rssgen.podwise.ai/rss/xyz/q88r8mmm6v8q')).assertFalse();
      expect(FeedAliasResolver.isAllowedTarget('https://rssgen.podwise.ai/other/q88r8mmm6v8q')).assertFalse();
      expect(FeedAliasResolver.isAllowedTarget('https://evil.example/rss/xyz/q88r8mmm6v8q')).assertFalse();
    });
  });
}
