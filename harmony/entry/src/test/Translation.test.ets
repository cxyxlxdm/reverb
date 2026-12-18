import { describe, it, expect } from '@ohos/hypium';
import { TranscribedSegment } from '../main/ets/model/Models';
import { TranscriptTranslation } from '../main/ets/playback/translate/TranscriptTranslation';
import { ModelCatalog } from '../main/ets/data/ModelCatalog';
import { decoderFile, dirForLanguages, dirPrefix, encoderFile, tokenizerFile, TranslationDir } from '../main/ets/playback/translate/OpusMtEngine';

/**
 * 逐字稿翻译的口径(语言判定 / 方向 / 缓存键 / 模型清单对齐)。
 * 与 Android `TranscriptTranslationTest.kt` 同一组判据:日文、韩文、法语、西语稿都不能被当成中英。
 */
function seg(text: string, start: number): TranscribedSegment {
  return { text: text, startMs: start, endMs: start + 1000, words: [] };
}

function segs(texts: string[]): TranscribedSegment[] {
  const out: TranscribedSegment[] = [];
  for (let i = 0; i < texts.length; i++) out.push(seg(texts[i], i * 1000));
  return out;
}

export default function translationTest(): void {
  describe('TranscriptTranslation', () => {

    it('sourceLanguage:英文稿判成 en', 0, () => {
      const text = 'Hello and welcome to the podcast. Today we are going to talk about '
        + 'technology and the future of work, and why it matters to all of us.';
      expect(TranscriptTranslation.sourceLanguage(segs([text]))).assertEqual('en');
    });

    it('sourceLanguage:简体与繁体中文分别判成 zh-Hans / zh-Hant', 0, () => {
      const hans = '大家好，欢迎收听本期节目。今天我们来聊一聊人工智能对工作的影响，以及我们应该怎么面对这些变化。';
      const hant = '大家好，歡迎收聽本期節目。今天我們來聊一聊人工智慧對工作的影響，以及我們應該怎麼面對這些變化。';
      expect(TranscriptTranslation.sourceLanguage(segs([hans]))).assertEqual('zh-Hans');
      expect(TranscriptTranslation.sourceLanguage(segs([hant]))).assertEqual('zh-Hant');
    });

    it('sourceLanguage:法语与西语稿不当中英处理', 0, () => {
      const fr = "Bonjour à tous et bienvenue dans ce podcast. Aujourd'hui nous parlons de "
        + "l'avenir du travail et des outils numériques. Vous pouvez nous écrire pour donner votre avis.";
      const es = 'Hola a todos y bienvenidos a este podcast. Hoy hablamos sobre el futuro del trabajo '
        + 'y de las herramientas digitales. Puedes escribirnos para darnos tu opinión sobre este tema.';
      expect(TranscriptTranslation.sourceLanguage(segs([fr]))).assertNull();
      expect(TranscriptTranslation.sourceLanguage(segs([es]))).assertNull();
    });

    it('sourceLanguage:日文不因含汉字被判成中文,韩文也不当中英', 0, () => {
      const ja = 'こんにちは、ポッドキャストへようこそ。今日はテクノロジーと仕事の未来について話します。';
      const ko = '안녕하세요, 팟캐스트에 오신 것을 환영합니다. 오늘은 기술과 일의 미래에 대해 이야기합니다.';
      expect(TranscriptTranslation.sourceLanguage(segs([ja]))).assertNull();
      expect(TranscriptTranslation.sourceLanguage(segs([ko]))).assertNull();
    });

    it('sourceLanguage:空稿与纯符号稿判不出来', 0, () => {
      expect(TranscriptTranslation.sourceLanguage([])).assertNull();
      expect(TranscriptTranslation.sourceLanguage(segs(['   ', '12345 !!!']))).assertNull();
    });

    it('方向固定为中英互译', 0, () => {
      expect(TranscriptTranslation.targetFor('zh-Hans')).assertEqual('en');
      expect(TranscriptTranslation.targetFor('zh-Hant')).assertEqual('en');
      expect(TranscriptTranslation.targetFor('en')).assertEqual('zh-Hans');
      expect(TranscriptTranslation.targetFor('fr')).assertNull();
      expect(TranscriptTranslation.isChinese('zh-Hant')).assertTrue();
      expect(TranscriptTranslation.isChinese('en')).assertFalse();
    });

    it('缓存文件名保留归属并清洗非法字符', 0, () => {
      expect(TranscriptTranslation.cacheFileName('abc:def/123', 'en', 'zh-Hans'))
        .assertEqual('abc_def_123.en.zh-Hans.translation.json');
      const long = TranscriptTranslation.cacheFileName('x'.repeat(200), 'zh-Hans', 'en');
      expect(long.endsWith('.zh-Hans.en.translation.json')).assertTrue();
      expect(long.substring(0, long.indexOf('.')).length <= 120).assertTrue();
    });

    it('两个方向与模型清单逐项对得上', 0, () => {
      expect(dirPrefix(TranslationDir.EnZh)).assertEqual('>>cmn_Hans<<');
      expect(dirPrefix(TranslationDir.ZhEn)).assertEqual('');
      expect(dirForLanguages('en', 'zh-Hans')).assertEqual(TranslationDir.EnZh);
      expect(dirForLanguages('zh-Hant', 'en')).assertEqual(TranslationDir.ZhEn);
      expect(dirForLanguages('fr', 'zh-Hans')).assertNull();
      expect(ModelCatalog.translateEnZh().files[0].name).assertEqual(encoderFile(TranslationDir.EnZh));
      expect(ModelCatalog.translateEnZh().files[1].name).assertEqual(decoderFile(TranslationDir.EnZh));
      expect(ModelCatalog.translateEnZh().files[2].name).assertEqual(tokenizerFile(TranslationDir.EnZh));
      expect(ModelCatalog.translateZhEn().files[0].name).assertEqual(encoderFile(TranslationDir.ZhEn));
      expect(ModelCatalog.translateZhEn().files[1].name).assertEqual(decoderFile(TranslationDir.ZhEn));
      expect(ModelCatalog.translateZhEn().files[2].name).assertEqual(tokenizerFile(TranslationDir.ZhEn));
      // 每方向 246 MB 量级;两个方向各自独立
      expect(ModelCatalog.translateEnZh().totalBytes() > 240000000).assertTrue();
      expect(ModelCatalog.translateZhEn().totalBytes() > 240000000).assertTrue();
    });
  });
}
