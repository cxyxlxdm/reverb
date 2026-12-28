import { describe, it, expect } from '@ohos/hypium';
import { replayWindow, toggleReplay } from '../main/ets/playback/ReplayPlan';

export default function replayPlanTest(): void {
  describe('ReplayPlan', () => {
    it('首尾裁剪，时长未知和无效位置', 0, () => {
      expect(replayWindow(1000, 25)?.start).assertEqual(0);
      expect(replayWindow(22000, 25)?.end).assertEqual(25000);
      expect(replayWindow(21000, 0)?.end).assertEqual(41000);
      expect(replayWindow(26000, 25) === null).assertTrue();
      expect(replayWindow(-1, 25) === null).assertTrue();
    });
    it('取消再勾选按新顺序，原列表不动', 0, () => {
      const ids = ['b', 'a', 'c'];
      expect(toggleReplay(toggleReplay(ids, 'a'), 'a').join()).assertEqual('b,c,a');
      expect(ids.join()).assertEqual('b,a,c');
      expect(toggleReplay(['a'], 'a').length).assertEqual(0);
    });
  });
}
