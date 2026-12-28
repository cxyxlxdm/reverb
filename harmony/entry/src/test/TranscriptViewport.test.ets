import { describe, it, expect } from '@ohos/hypium';
import { TranscriptViewport } from '../main/ets/util/TranscriptViewport';

export default function transcriptViewportTest(): void {
  describe('TranscriptViewport', () => {
    it('未翻页时保留专注前的位置，即使接近结尾被上移', 0, () => {
      const v = new TranscriptViewport();
      v.resize(true, 810);
      expect(v.consume()).assertEqual(810);
      v.resize(false, 510);
      expect(v.consume()).assertEqual(810);
      expect(v.consume()).assertEqual(-1);
    });
    it('双语翻阅后保留新位置，切集作废待恢复位置', 0, () => {
      const v = new TranscriptViewport();
      v.resize(true, 170);
      v.moved();
      v.resize(false, 356);
      expect(v.consume()).assertEqual(356);
      v.resize(true, 100);
      v.moved();
      expect(v.consume()).assertEqual(-1);
    });
  });
}
