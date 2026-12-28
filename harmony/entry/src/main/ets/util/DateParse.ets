/// RSS pubDate 解析。ArkTS 无 SimpleDateFormat,手写 RFC-822 + ISO-8601 解析器,
/// 覆盖 Android `InboxStore` 的 8 个模板所能处理的形态。解析失败返回 0(排最后)。
import i18n from '@ohos.i18n';
import { Log } from './Logger';

const MONTHS: Record<string, number> = {
  'jan': 0, 'feb': 1, 'mar': 2, 'apr': 3, 'may': 4, 'jun': 5,
  'jul': 6, 'aug': 7, 'sep': 8, 'oct': 9, 'nov': 10, 'dec': 11
};

/// 常见时区缩写 → 相对 UTC 的分钟偏移。
const TZ: Record<string, number> = {
  'ut': 0, 'utc': 0, 'gmt': 0, 'z': 0,
  'est': -300, 'edt': -240, 'cst': -360, 'cdt': -300,
  'mst': -420, 'mdt': -360, 'pst': -480, 'pdt': -420,
  'cet': 60, 'cest': 120, 'jst': 540, 'kst': 540
};

/// 解析为毫秒时间戳;失败返回 0。
export function parsePubMillis(raw: string): number {
  const s = raw.trim();
  if (s.length === 0) return 0;
  const rfc = parseRfc822(s);
  if (rfc > 0) return rfc;
  const iso = parseIso8601(s);
  if (iso > 0) return iso;
  return 0;
}

/// RFC-822/1123:`[Ddd, ]D Mmm YYYY HH:MM[:SS] TZ`
/// 覆盖:带/不带星期前缀、带/不带秒、数字时区(+0800)与缩写时区(GMT/EST…)。
function parseRfc822(input: string): number {
  let s = input;
  // 去掉星期前缀
  const comma = s.indexOf(',');
  if (comma >= 0 && comma <= 4) s = s.substring(comma + 1).trim();

  const parts = s.split(/\s+/);
  if (parts.length < 4) return 0;

  const day = parseInt(parts[0], 10);
  const mon = MONTHS[parts[1].toLowerCase().substring(0, 3)];
  let year = parseInt(parts[2], 10);
  if (isNaN(day) || mon === undefined || isNaN(year)) return 0;
  if (year < 100) year += year < 70 ? 2000 : 1900;   // 两位年份

  const hms = parts[3].split(':');
  const hh = parseInt(hms[0], 10);
  const mm = hms.length > 1 ? parseInt(hms[1], 10) : 0;
  const ss = hms.length > 2 ? parseInt(hms[2], 10) : 0;
  if (isNaN(hh) || isNaN(mm) || isNaN(ss)) return 0;

  const offsetMin = parts.length > 4 ? parseOffset(parts[4]) : 0;
  return Date.UTC(year, mon, day, hh, mm, ss) - offsetMin * 60000;
}

/// ISO-8601:`YYYY-MM-DD[THH:MM[:SS][.sss]][Z|±HH:MM]`,也接受仅日期。
function parseIso8601(input: string): number {
  const m = input.match(
    /^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2}))?(?:\.\d+)?\s*(Z|[+-]\d{2}:?\d{2})?)?/
  );
  if (m === null) return 0;
  const year = parseInt(m[1], 10);
  const mon = parseInt(m[2], 10) - 1;
  const day = parseInt(m[3], 10);
  const hh = m[4] !== undefined ? parseInt(m[4], 10) : 0;
  const mm = m[5] !== undefined ? parseInt(m[5], 10) : 0;
  const ss = m[6] !== undefined ? parseInt(m[6], 10) : 0;
  const offsetMin = m[7] !== undefined ? parseOffset(m[7]) : 0;
  return Date.UTC(year, mon, day, hh, mm, ss) - offsetMin * 60000;
}

/// `+0800` / `+08:00` / `GMT` / `EST` → 相对 UTC 的分钟偏移。
function parseOffset(raw: string): number {
  const s = raw.trim();
  if (s.length === 0) return 0;
  const sign = s.charAt(0);
  if (sign === '+' || sign === '-') {
    const body = s.substring(1).replace(':', '');
    if (body.length < 4) return 0;
    const h = parseInt(body.substring(0, 2), 10);
    const m = parseInt(body.substring(2, 4), 10);
    if (isNaN(h) || isNaN(m)) return 0;
    const v = h * 60 + m;
    return sign === '-' ? -v : v;
  }
  const named = TZ[s.toLowerCase()];
  return named === undefined ? 0 : named;
}

/**
 * 缓存时刻的短格式:`MM-DD HH:mm`(本机时区)。
 *
 * 刻意用纯数字格式而不带"年月日":这串会拼进 5 种语言的「离线内容 · 上次更新 %s」,
 * 数字格式在各语言下都读得通,不必为此再加 5 条本地化。
 * 同理不用 `toISOString()` —— 它固定输出 UTC,显示会比用户手机上的时间差若干小时。
 */
export function formatCachedAt(ms: number): string {
  if (ms <= 0) return '';
  const d = new Date(ms);
  const p = (n: number): string => n < 10 ? `0${n}` : `${n}`;
  return `${p(d.getMonth() + 1)}-${p(d.getDate())} ${p(d.getHours())}:${p(d.getMinutes())}`;
}

/// 展示用月份缩写(解析用 MONTHS 是「缩写→序号」,方向相反)。四端格式串对齐苹果 lproj:
/// en=`MMM d, yyyy`、fr/es=`d MMM yyyy`,月份名也按各自语言,与 NSLocalizedDate 行为一致。
const MONTH_ABBR_EN: string[] = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const MONTH_ABBR_FR: string[] = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
  'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
const MONTH_ABBR_ES: string[] = ['ene.', 'feb.', 'mar.', 'abr.', 'may.', 'jun.',
  'jul.', 'ago.', 'sept.', 'oct.', 'nov.', 'dic.'];

/// 当前界面语言标签:应用内覆盖优先('' 表示跟随系统),与 NumberFmt.currentTag() 同口径。
function currentLangTag(): string {
  try {
    const pref = i18n.System.getAppPreferredLanguage();
    if (pref.length > 0) return pref;
  } catch (e) {
    Log.w('DateParse', `getAppPreferredLanguage 失败,回落系统 locale`);
  }
  try {
    return i18n.System.getSystemLocaleInstance().toString();
  } catch (e) {
    return 'en';
  }
}

/**
 * 单集发布日期的展示形态:中文 `2026年8月21日`,英文 `Aug 21, 2026`,法西 `21 août 2026`。
 *
 * 2026-12-04 格式演化:先按 issue reverb-cast#1 固定中文年月日(用户看不懂英文),
 * 同日用户补充"切到英文要自动变回英文日期",故改为**跟随界面语言**。语言取自
 * `i18n.System.getAppPreferredLanguage()`(应用内切换会当场写进去,见 SettingsStore.applyLanguage),
 * 各语言格式串与苹果端 lproj 对齐:zh=`yyyy年M月d日` / en=`MMM d, yyyy` / fr·es=`d MMM yyyy`。
 * 时区按本机(用 `new Date(ms)` 的本地取值,不用 `toISOString`,那个固定 UTC,见 H24)。
 * 解析不出来时退回原始串截前 16 字符。
 */
export function formatPubDate(raw: string): string {
  return formatPubDateWithLang(raw, currentLangTag());
}

/// 可注入语言标签的版本,供单测覆盖各语言分支;生产只走上面的 formatPubDate。
export function formatPubDateWithLang(raw: string, lang: string): string {
  const ms = parsePubMillis(raw);
  if (ms === 0) return raw.trim().substring(0, 16);
  const d = new Date(ms);
  const tag = lang.toLowerCase();
  const y = `${d.getFullYear()}`;
  const mo = d.getMonth() + 1;
  const day = `${d.getDate()}`;
  if (tag.startsWith('zh')) return `${y}年${mo}月${day}日`;
  if (tag.startsWith('fr')) return `${day} ${MONTH_ABBR_FR[d.getMonth()]} ${y}`;
  if (tag.startsWith('es')) return `${day} ${MONTH_ABBR_ES[d.getMonth()]} ${y}`;
  return `${MONTH_ABBR_EN[d.getMonth()]} ${day}, ${y}`;
}

const INBOX_LABELS: Record<string, string[]> = {
  'zh': ['周日', '周一', '周二', '周三', '周四', '周五', '周六', '今天'],
  'tw': ['週日', '週一', '週二', '週三', '週四', '週五', '週六', '今天'],
  'fr': ['dim.', 'lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'Aujourd’hui'],
  'es': ['dom.', 'lun.', 'mar.', 'mié.', 'jue.', 'vie.', 'sáb.', 'Hoy'],
  'en': ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Today']
};

function calendarDay(d: Date): number {
  return Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 86400000;
}

// 以本地日历计算天数，夏令时切换日也按一天处理。
export function inboxDate(raw: string, now: number = Date.now(), lang: string = currentLangTag()): string {
  const millis = parsePubMillis(raw);
  if (millis === 0) return '';
  const published = new Date(millis);
  const today = new Date(now);
  const days = calendarDay(today) - calendarDay(published);
  const tag = lang.toLowerCase();
  const language = tag.startsWith('zh') && (tag.includes('hant') || tag.includes('tw') || tag.includes('hk')) ?
    'tw' : tag.substring(0, 2);
  const labels = INBOX_LABELS[language] ?? INBOX_LABELS['en'];
  if (days === 0) return labels[7];
  if (days > 0 && days < 7) return labels[published.getDay()];
  if (published.getFullYear() !== today.getFullYear()) return formatPubDateWithLang(raw, lang);
  const month = published.getMonth();
  const day = published.getDate();
  if (tag.startsWith('zh')) return `${month + 1}月${day}日`;
  if (language === 'fr') return `${day} ${MONTH_ABBR_FR[month]}`;
  if (language === 'es') return `${day} ${MONTH_ABBR_ES[month]}`;
  return `${MONTH_ABBR_EN[month]} ${day}`;
}
