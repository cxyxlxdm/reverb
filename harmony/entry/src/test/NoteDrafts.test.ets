import { describe, it, expect } from '@ohos/hypium';
import { NoteDrafts } from '../main/ets/store/NoteDrafts';

export default function noteDraftsTest(): void {
  describe('NoteDrafts', () => {
    it('恢复两百字和原始时间，保存只清当前集', 0, () => {
      const drafts = new NoteDrafts([]);
      const body = '潮声'.repeat(100);
      drafts.update('A', 728000, body);
      drafts.update('B', 3000, '下一集');
      const restored = new NoteDrafts(JSON.parse(JSON.stringify(drafts.snapshot())) as Object[]);
      expect(restored.open('A', 900000).positionMs).assertEqual(728000);
      expect(restored.open('A', 900000).text).assertEqual(body);
      restored.update('A', 728000, '');
      expect(restored.open('A', 900000).positionMs).assertEqual(900000);
      expect(restored.open('A', 900000).text).assertEqual('');
      expect(restored.open('B', 0).text).assertEqual('下一集');
    });
  });
}
