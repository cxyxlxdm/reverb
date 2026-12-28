import { describe, it, expect } from '@ohos/hypium';
import { ACCENTS, Theme, lerpColor } from '../main/ets/theme/Theme';

function channel(hex: string, start: number): number {
  const v = parseInt(hex.substring(start, start + 2), 16) / 255;
  return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
}

function luminance(color: string): number {
  return 0.2126 * channel(color, 1) + 0.7152 * channel(color, 3) + 0.0722 * channel(color, 5);
}

function readable(text: string, background: string): void {
  const a = luminance(text) + 0.05;
  const b = luminance(background) + 0.05;
  expect(Math.max(a, b) / Math.min(a, b) >= 4.5).assertTrue();
}

export default function themeContrastTest(): void {
  describe('ThemeContrast', () => {
    it('三种底色与四套强调色的普通文字对比度', 0, () => {
      for (let i = 0; i < ACCENTS.length; i++) {
        for (let mode = 1; mode <= 3; mode++) {
          const s = Theme.scheme(mode, i, false);
          for (const bg of [s.background, s.surface, s.surfaceVariant]) {
            readable(s.primary, bg);
            readable(s.secondary, bg);
            readable(s.onSurfaceVariant, bg);
          }
          readable(s.onPrimary, s.primaryContainer);
          readable(s.onSurfaceVariant, s.surfaceVariant);
          if (i === 3 && !s.isDark) {
            expect(s.primaryContainer).assertEqual('#366A31');
            expect(s.primary).assertEqual('#386832');
            expect(ACCENTS[i].primaryLight).assertEqual('#4E8E43');
          }
          readable(s.onPrimary, s.primary);
          readable(s.onSecondary, s.secondary);
          const strip = lerpColor(s.background, s.surface, 0.6);
          readable(s.primary, lerpColor(strip, s.primary, 0.12));
        }
      }
    });
  });
}
