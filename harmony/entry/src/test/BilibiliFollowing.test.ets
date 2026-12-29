import { describe, it, expect } from '@ohos/hypium';
import { BiliFollowingList, BiliUser, FollowingsPage } from '../main/ets/net/BilibiliSource';

export default function bilibiliFollowingTest(): void {
  describe('BilibiliFollowing', () => {
    it('searchAcrossFollowingPages', 0, () => {
      const first: BiliUser[] = [];
      for (let i = 1; i <= 50; i++) first.push(new BiliUser(String(i), '作者' + i, '', 'Tim'));
      const last = new BiliUser('912345', 'Tim潘子', '', '');
      const partial = new BiliFollowingList().appending(new FollowingsPage(first, 0));
      expect(partial !== null).assertTrue();
      if (!partial) return;
      expect(partial.hasMore).assertTrue();
      expect(partial.matching('tim').length).assertEqual(0);
      expect(partial.appending(new FollowingsPage(first, 51)) === null).assertTrue();
      expect(partial.appending(new FollowingsPage([], 51)) === null).assertTrue();
      const full = partial.appending(new FollowingsPage([first[49], last], 51));
      expect(full !== null).assertTrue();
      if (!full) return;
      expect(full.hasMore).assertFalse();
      expect(full.page).assertEqual(2);
      expect(full.matching(' tIM潘 ')[0].mid).assertEqual(last.mid);
      expect(full.matching('912345').length).assertEqual(1);
      expect(full.matching(' ').length).assertEqual(51);
    });
  });
}
