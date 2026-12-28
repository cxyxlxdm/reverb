import { describe, it, expect } from '@ohos/hypium';
import { minutesNeeded } from '../main/ets/util/TimeBudget';

export default function timeBudgetTest(): void {
  describe('timeBudget', () => {
    it('usesSecondsBeforeRounding', 0, () => {
      expect(minutesNeeded(1400000, 50000, 1.25, 18)).assertEqual(18);
      expect(minutesNeeded(1401000, 50000, 1.25, 18)).assertEqual(0);
      expect(minutesNeeded(1400000, 50000, 1, 18)).assertEqual(0);
      expect(minutesNeeded(50001, 50000, 1, 18)).assertEqual(1);
      expect(minutesNeeded(0, 0, 1, 18)).assertEqual(0);
    });
  });
}
