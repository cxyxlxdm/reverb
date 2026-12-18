import util from '@ohos.util';
import cryptoFramework from '@ohos.security.cryptoFramework';
import { TranscribedSegment } from '../../model/Models';

/**
 * 逐字稿翻译的**口径**:语言判定、方向、缓存键。与 Android `TranscriptTranslation.kt`、
 * Apple `TranscriptTranslation.swift` 同一套语义(`docs/TRANSCRIPT.md` 第六节)。
 *
 * **为什么只做中英**:现有模型只有 en→zh 与 zh→en 两个方向;判定不出中/英的稿子
 * 一律落到 `unsupported`,不硬塞进模型 —— 把法语稿按英语译会得到一段读起来像样、
 * 实际全错的文字,比明确说「暂不支持」更糟。
 */
export class TranscriptTranslation {
  static readonly CACHE_VERSION: number = 1;

  static readonly ZH_HANS: string = 'zh-Hans';
  static readonly ZH_HANT: string = 'zh-Hant';
  static readonly EN: string = 'en';

  /**
   * 从正文判定源语言。只看开头约 1200 个字符 —— 判语种几十个字符就够,
   * 整篇喂进来是白花时间。
   */
  static sourceLanguage(segments: TranscribedSegment[]): string | null {
    let sample = '';
    for (let i = 0; i < segments.length; i++) {
      sample += segments[i].text;
      sample += '\n';
      if (sample.length >= 1200) break;
    }
    const trimmed = sample.trim();
    if (trimmed.length === 0) return null;

    let han = 0;
    let latin = 0;
    let other = 0;
    for (let i = 0; i < trimmed.length; i++) {
      const c = trimmed.charCodeAt(i);
      if (TranscriptTranslation.isHan(c)) {
        han++;
      } else if (TranscriptTranslation.isLatinLetter(c)) {
        latin++;
      } else if (TranscriptTranslation.isOtherLetter(c)) {
        other++;
      }
    }
    // 日文(汉字 + 假名)、韩文等混排:只要"其它文字"占到一定比例就不当中英处理。
    // 不这么做的话,日文稿里的汉字会被判成中文,然后被硬塞进中→英模型。
    if (other > 0 && other * 8 > han + latin + other) return null;
    if (han === 0 && latin === 0) return null;
    if (han > 0 && han * 2 >= latin) {
      return TranscriptTranslation.containsTraditional(trimmed)
        ? TranscriptTranslation.ZH_HANT : TranscriptTranslation.ZH_HANS;
    }
    if (latin > han) {
      return TranscriptTranslation.looksEnglish(trimmed) ? TranscriptTranslation.EN : null;
    }
    return null;
  }

  /** 译到哪去:中→英、英→中(目标中文统一用简体:模型输出就是简体)。 */
  static targetFor(source: string): string | null {
    if (source.startsWith('zh')) return TranscriptTranslation.EN;
    if (source === TranscriptTranslation.EN) return TranscriptTranslation.ZH_HANS;
    return null;
  }

  static isChinese(tag: string): boolean {
    return tag.startsWith('zh');
  }

  /**
   * 正文摘要 + 目标语言。译文缓存的**归属键**:同一集重转后句子切法变了,
   * 摘要随之变,旧译文自然失效。用 SHA-256 而不是 hashCode —— 后者跨进程不稳定。
   */
  static async digest(segments: TranscribedSegment[], target: string): Promise<string> {
    const md = cryptoFramework.createMd('SHA256');
    const enc = new util.TextEncoder();
    await md.update({
      data: enc.encodeInto(`v${TranscriptTranslation.CACHE_VERSION}|${target}|`)
    } as cryptoFramework.DataBlob);
    for (let i = 0; i < segments.length; i++) {
      await md.update({ data: enc.encodeInto(`${segments[i].text}\n`) } as cryptoFramework.DataBlob);
    }
    const out = await md.digest();
    let hex = '';
    for (let i = 0; i < out.data.length; i++) {
      const b = out.data[i].toString(16);
      hex += b.length === 1 ? `0${b}` : b;
    }
    return hex;
  }

  /** 缓存文件名,与逐字稿同目录(`transcripts/`),清缓存会连译文一起清。 */
  static cacheFileName(episodeId: string, source: string, target: string): string {
    const safe = TranscriptTranslation.sanitize(episodeId).substring(0, 120);
    return `${safe}.${source}.${target}.translation.json`;
  }

  static sanitize(s: string): string {
    let out = '';
    for (let i = 0; i < s.length; i++) {
      const c = s.charCodeAt(i);
      const alnum = (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122);
      out += alnum ? s.charAt(i) : '_';
    }
    return out;
  }

  private static isHan(c: number): boolean {
    return (c >= 0x4E00 && c <= 0x9FFF) || (c >= 0x3400 && c <= 0x4DBF)
      || (c >= 0xF900 && c <= 0xFAFF);
  }

  private static isLatinLetter(c: number): boolean {
    if (c >= 0x41 && c <= 0x5A) return true;   // A-Z
    if (c >= 0x61 && c <= 0x7A) return true;   // a-z
    return c >= 0xAA && c <= 0x24F && !(c >= 0xD7 && c <= 0xD8);  // 带重音的拉丁扩展
  }

  private static isOtherLetter(c: number): boolean {
    // 日文假名 / 谚文 / 西里尔 / 阿拉伯 / 泰文……都不是中英
    if (c >= 0x3040 && c <= 0x30FF) return true;      // 平假名 / 片假名
    if (c >= 0xAC00 && c <= 0xD7AF) return true;      // 谚文音节
    if (c >= 0x1100 && c <= 0x11FF) return true;      // 谚文字母
    if (c >= 0x0400 && c <= 0x052F) return true;      // 西里尔
    if (c >= 0x0590 && c <= 0x06FF) return true;      // 希伯来 / 阿拉伯
    if (c >= 0x0E00 && c <= 0x0E7F) return true;      // 泰文
    return false;
  }

  /**
   * 拉丁字母不只有英文。西语/法语/德语稿也是拉丁字母,光数字母会被当成英文,
   * 再被硬译成中文(结果读起来像样、实际全错)。这里用高频功能词打分:
   * 英语功能词命中多 → 英文;其它语言的功能词或带重音的字母多 → 不是英文(null)。
   */
  private static looksEnglish(sample: string): boolean {
    let en = 0;
    let other = 0;
    let word = '';
    const flush = (): void => {
      if (word.length === 0) return;
      const w = word.toLowerCase();
      if (TranscriptTranslation.EN_WORDS.indexOf(w) >= 0) en++;
      if (TranscriptTranslation.OTHER_WORDS.indexOf(w) >= 0) other++;
      word = '';
    };
    for (let i = 0; i < sample.length; i++) {
      const c = sample.charCodeAt(i);
      if ((c >= 65 && c <= 90) || (c >= 97 && c <= 122) || TranscriptTranslation.isLatinLetter(c)) {
        if (c > 0x7F) other += 2;
        word += sample.charAt(i);
      } else {
        flush();
      }
    }
    flush();
    return en > other || (en === other && other === 0);
  }

  /**
   * 繁体判据:常见繁体专用字(简体不会出现的字形)。不求完备 —— 判错的后果只是
   * 缓存文件名写 zh-Hant 还是 zh-Hans,翻译方向与模型完全相同。
   */
  private static readonly TRADITIONAL: string =
    '們這說國會為來時對開關後裡點種麼樣學電話聽歡愛書車門問間題經歷現實現發萬與無為從業個東兩為樂習讓應該錢買賣讀寫畫說話語誰認識記億記憶體網絡連結';

  private static containsTraditional(s: string): boolean {
    for (let i = 0; i < s.length; i++) {
      if (TranscriptTranslation.TRADITIONAL.indexOf(s.charAt(i)) >= 0) return true;
    }
    return false;
  }

  /** 英语高频功能词(只收不会与其它语言撞车的拼写)。 */
  private static readonly EN_WORDS: string[] = [
    'the', 'and', 'of', 'to', 'in', 'is', 'that', 'it', 'you', 'for', 'on', 'with',
    'this', 'are', 'was', 'be', 'as', 'at', 'by', 'or', 'from', 'but', 'not', 'have',
    'has', 'had', 'we', 'they', 'i', 'a', 'an', 'what', 'when', 'which', 'there',
    'their', 'can', 'will', 'would', 'about', 'if', 'so', 'do', 'does', 'did', 'he',
    'she', 'his', 'her', 'them', 'our', 'your', 'my', 'been', 'were', 'just', 'like',
    'know', 'think', 'really', 'one', 'all', 'more', 'some', 'how', 'why', 'who',
    'then', 'than', 'into', 'over', 'after', 'before', 'because', 'also', 'very',
    'well', 'going', 'got', 'get', 'make', 'say', 'said', 'says', 'us', 'out', 'up'
  ];

  /** 西/法/德等拉丁字母语言的高频功能词(避开英文里也常见的词)。 */
  private static readonly OTHER_WORDS: string[] = [
    'le', 'la', 'les', 'des', 'du', 'et', 'est', 'une', 'pour', 'que', 'qui', 'dans',
    'pas', 'vous', 'nous', 'je', 'il', 'elle', 'ce', 'sont', 'avec', 'sur', 'au', 'aux',
    'el', 'los', 'las', 'del', 'y', 'en', 'por', 'para', 'con', 'se', 'lo', 'como',
    'pero', 'sus', 'ya', 'este', 'esta', 'es', 'al', 'der', 'die', 'das', 'und', 'ist',
    'nicht', 'ein', 'eine', 'mit', 'von', 'zu', 'den', 'dem', 'ich', 'sie', 'wir', 'auf',
    'für', 'sich', 'auch', 'de', 'het', 'een', 'van', 'niet', 'zijn', 'che', 'non', 'per',
    'sono', 'una', 'gli', 'delle', 'nel'
  ];
}
