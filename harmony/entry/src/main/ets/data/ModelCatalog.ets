/**
 * **按需下载资源**的清单。1.1.2 起语音识别模型不再随包,改为用到才下
 * (设计口径见 `docs/ON-DEMAND-ASSETS.md`)；1.1.7 起端侧翻译模型也挂同一份清单
 * (`docs/ON-DEVICE-TRANSLATION.md`)。
 *
 * 与 Android `data/assets/ModelCatalog.kt` **逐字对齐**:同一份 sha256、同一批字节数、
 * 同一组下载地址。两端各写一份而不是抽成共享物料,是因为 ArkTS 与 Kotlin 没法共用数据类;
 * 但要改就**两端一起改**,否则一端能下、另一端永远校验失败。
 *
 * 为什么清单写在代码里、不引入远端 manifest:manifest 能让"不更新 App 就换模型",
 * 但也让**远端可以替换模型内容**。这个文件是要喂给 native 的二进制,sha256 必须钉在客户端。
 */
export interface AssetFile {
  name: string;
  bytes: number;
  sha256: string;
}

/** 一个模型 = 若干文件 + 一串候选源模板(`{file}` 会被替换成文件名,按序尝试)。 */
export class ModelSpec {
  id: string;
  version: number;
  /** 落点目录名,在 `filesDir/` 下。 */
  dir: string;
  files: AssetFile[];
  sources: string[];

  constructor(id: string, version: number, dir: string, files: AssetFile[], sources: string[]) {
    this.id = id;
    this.version = version;
    this.dir = dir;
    this.files = files;
    this.sources = sources;
  }

  totalBytes(): number {
    let sum = 0;
    for (let i = 0; i < this.files.length; i++) sum += this.files[i].bytes;
    return sum;
  }

  url(sourceIndex: number, file: string): string {
    return this.sources[sourceIndex % this.sources.length].replace('{file}', file);
  }
}

export class ModelCatalog {
  private static readonly MIRROR: string = 'https://cxyxl.cn/reverb/models';
  private static readonly GITHUB: string = 'https://github.com/cxyxlxdm/reverb/releases/download';

  /**
   * SenseVoiceSmall int8。与 1.0.8~1.1.1 随包分发的是**同一份文件**,许可证不变
   * (FunASR Model Open Source License 1.1)。
   */
  static readonly ASR_ID: string = 'asr-sensevoice-int8';
  static readonly ASR_VERSION: number = 1;
  /** 落点目录名,在 `filesDir/` 下。**必须与 1.1.1 从 rawfile 拷贝的目标路径一致**(`sensevoice`),
   * 否则老用户升级后会重下 228 MB —— 见文档第五节。 */
  static readonly ASR_DIR: string = 'sensevoice';

  static readonly ASR_MODEL: AssetFile = {
    name: 'model.int8.onnx',
    bytes: 239233841,
    sha256: 'c71f0ce00bec95b07744e116345e33d8cbbe08cef896382cf907bf4b51a2cd51'
  };

  static readonly ASR_TOKENS: AssetFile = {
    name: 'tokens.txt',
    bytes: 315894,
    sha256: 'f449eb28dc567533d7fa59be34e2abca8784f771850c78a47fb731a31429a1dc'
  };

  // ── 端侧翻译模型(1.1.7,Opus-MT int8,来源 onnx-community/opus-mt-*,cc-by-4.0)──
  // 文件名带方向前缀:GitHub Release 资产名是扁平的,两个方向都有 encoder.onnx 会互相覆盖。
  static readonly TRANSLATE_EN_ZH_ID: string = 'translate-opus-mt-en-zh';
  static readonly TRANSLATE_ZH_EN_ID: string = 'translate-opus-mt-zh-en';
  static readonly TRANSLATE_DIR_EN_ZH: string = 'translate-en-zh';
  static readonly TRANSLATE_DIR_ZH_EN: string = 'translate-zh-en';

  static readonly EN_ZH_ENCODER: AssetFile = {
    name: 'en-zh-encoder.int8.onnx',
    bytes: 52875078,
    sha256: 'cb02c542d2ab3010766031f3ce04e9041ffb6bd2df15caa7c41f3aead7cfe6dc'
  };
  static readonly EN_ZH_DECODER: AssetFile = {
    name: 'en-zh-decoder.int8.onnx',
    bytes: 193290224,
    sha256: 'c6fe901b5bae6235237f07ac0dfb421bf2a14aaaa02d4024bd1965be5b1d215e'
  };
  static readonly EN_ZH_TOKENIZER: AssetFile = {
    name: 'en-zh-tokenizer.json',
    bytes: 6380952,
    sha256: 'd0c7da27056e8f42adce9e76d8e792e5daa64e15f5acd2e7aabf0121877dd4c1'
  };
  static readonly ZH_EN_ENCODER: AssetFile = {
    name: 'zh-en-encoder.int8.onnx',
    bytes: 52875078,
    sha256: '86b0dc5a1d5d8062583800654864aae1311fce2172bba80910d02020d3693577'
  };
  static readonly ZH_EN_DECODER: AssetFile = {
    name: 'zh-en-decoder.int8.onnx',
    bytes: 193290224,
    sha256: '714881fafd326c8cb56bc6e3e542d1d106a5acf90e6abb71e20423ebf1b47875'
  };
  static readonly ZH_EN_TOKENIZER: AssetFile = {
    name: 'zh-en-tokenizer.json',
    bytes: 6381339,
    sha256: 'b306d0301cf280bfd647d7067b5ade2a97b987e6d678df110703c002433643ff'
  };

  private static sources(id: string, version: number): string[] {
    return [
      `${ModelCatalog.MIRROR}/${id}/v${version}/{file}`,
      `${ModelCatalog.GITHUB}/models-v1/{file}`
    ];
  }

  static asr(): ModelSpec {
    return new ModelSpec(
      ModelCatalog.ASR_ID,
      ModelCatalog.ASR_VERSION,
      ModelCatalog.ASR_DIR,
      [ModelCatalog.ASR_MODEL, ModelCatalog.ASR_TOKENS],
      ModelCatalog.sources(ModelCatalog.ASR_ID, ModelCatalog.ASR_VERSION)
    );
  }

  static translateEnZh(): ModelSpec {
    return new ModelSpec(
      ModelCatalog.TRANSLATE_EN_ZH_ID,
      1,
      ModelCatalog.TRANSLATE_DIR_EN_ZH,
      [ModelCatalog.EN_ZH_ENCODER, ModelCatalog.EN_ZH_DECODER, ModelCatalog.EN_ZH_TOKENIZER],
      ModelCatalog.sources(ModelCatalog.TRANSLATE_EN_ZH_ID, 1)
    );
  }

  static translateZhEn(): ModelSpec {
    return new ModelSpec(
      ModelCatalog.TRANSLATE_ZH_EN_ID,
      1,
      ModelCatalog.TRANSLATE_DIR_ZH_EN,
      [ModelCatalog.ZH_EN_ENCODER, ModelCatalog.ZH_EN_DECODER, ModelCatalog.ZH_EN_TOKENIZER],
      ModelCatalog.sources(ModelCatalog.TRANSLATE_ZH_EN_ID, 1)
    );
  }
}
