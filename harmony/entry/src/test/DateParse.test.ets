import { describe, it, expect } from '@ohos/hypium';
import { inboxDate, parsePubMillis, formatPubDate, formatPubDateWithLang, formatCachedAt } from '../main/ets/util/DateParse';

/**
 * RSS 时间解析的三端共享判据。Android 与 macOS 各有同一套断言(`DateParseTest` /
 * `CredentialTests` 旁的日期用例),这里逐条对齐 —— 同一份订阅在四端显示的日期必须一致。
 */
export default function dateParseTest(): void {
  describe('DateParse', () => {

    it('追更只缩短近期日期，读屏仍有年月日', 0, () => {
      const raw = new Date(2026, 11, 28, 12).toISOString();
      const now = new Date(2026, 11, 28, 21).getTime();
      expect(inboxDate(raw, now, 'zh-CN')).assertEqual('今天');
      expect(inboxDate(raw, now, 'fr')).assertEqual('Aujourd’hui');
      expect(inboxDate(raw, now, 'es')).assertEqual('Hoy');
      expect(inboxDate(raw, new Date(2027, 0, 2).getTime(), 'zh-TW')).assertEqual('週一');
      expect(inboxDate(raw, new Date(2027, 0, 5).getTime(), 'en')).assertEqual('Dec 28, 2026');
      expect(inboxDate(new Date(2026, 11, 21, 12).toISOString(), now, 'zh')).assertEqual('12月21日');
      expect(inboxDate('bad', now, 'zh')).assertEqual('');
      expect(formatPubDateWithLang(raw, 'zh')).assertEqual('2026年12月28日');
    });

    it('RFC-822 带数字时区', 0, () => {
      // Fri, 21 Aug 2026 12:30:00 +0800 ⇒ UTC 04:30
      const ms = parsePubMillis('Fri, 21 Aug 2026 12:30:00 +0800');
      expect(ms).assertEqual(Date.UTC(2026, 7, 21, 4, 30, 0));
    });

    it('RFC-822 不带星期与秒,缩写时区', 0, () => {
      // 21 Aug 2026 12:30 GMT
      expect(parsePubMillis('21 Aug 2026 12:30 GMT')).assertEqual(Date.UTC(2026, 7, 21, 12, 30, 0));
      // EST = -300 分钟 ⇒ UTC 17:30
      expect(parsePubMillis('21 Aug 2026 12:30 EST')).assertEqual(Date.UTC(2026, 7, 21, 17, 30, 0));
    });

    it('ISO-8601 的 Z 与 ±HH:MM', 0, () => {
      expect(parsePubMillis('2026-08-21T04:30:00Z')).assertEqual(Date.UTC(2026, 7, 21, 4, 30, 0));
      expect(parsePubMillis('2026-08-21T12:30:00+08:00')).assertEqual(Date.UTC(2026, 7, 21, 4, 30, 0));
      // 只有日期时按当天 00:00 UTC
      expect(parsePubMillis('2026-08-21')).assertEqual(Date.UTC(2026, 7, 21, 0, 0, 0));
    });

    it('空串与垃圾输入返回 0(排最后)', 0, () => {
      expect(parsePubMillis('')).assertEqual(0);
      expect(parsePubMillis('   ')).assertEqual(0);
      expect(parsePubMillis('not a date')).assertEqual(0);
    });

    it('展示格式跟随界面语言:中文年月日 / 英法西各自本地化', 0, () => {
      const raw = 'Fri, 21 Aug 2026 12:30:00 +0800';
      // 时区依赖本机,只断言形状与关键片段(与苹果端 lproj 的格式串逐字对齐)
      expect(/^2026年\d{1,2}月\d{1,2}日$/.test(formatPubDateWithLang(raw, 'zh-CN'))).assertTrue();
      expect(/^Aug \d{1,2}, 2026$/.test(formatPubDateWithLang(raw, 'en-US'))).assertTrue();
      expect(formatPubDateWithLang(raw, 'fr-FR').indexOf('août') > 0).assertTrue();
      expect(formatPubDateWithLang(raw, 'es-ES').indexOf('ago.') > 0).assertTrue();
      // 默认入口跟当前界面语言,结果必为上述四种之一
      const s = formatPubDate(raw);
      expect(/^2026年|^[A-Za-zéû.]+ \d{1,2},? 2026$/.test(s)).assertTrue();
    });

    it('解析不出时退回原始串前 16 字符', 0, () => {
      const raw = 'yesterday-ish 00:00';
      expect(formatPubDate(raw)).assertEqual(raw.substring(0, 16));
    });

    it('缓存时刻 0 返回空串', 0, () => {
      expect(formatCachedAt(0)).assertEqual('');
      expect(formatCachedAt(-1)).assertEqual('');
    });
  });
}
