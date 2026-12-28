import { describe, it, expect } from '@ohos/hypium';
import { navHeight, navMargin } from '../main/ets/util/NavGeometry';

export default function navGeometryTest(): void {
  describe('navGeometry', () => {
    it('reservesWidthForThreeTabs', 0, () => {
      expect(navMargin(0)).assertEqual(12);
      expect(navMargin(300)).assertEqual(0);
      expect(navMargin(320)).assertEqual(8);
      expect(navMargin(430)).assertEqual(12);
      expect(navHeight(16)).assertEqual(56);
      expect(navHeight(35.1)).assertEqual(74);
    });
  });
}
