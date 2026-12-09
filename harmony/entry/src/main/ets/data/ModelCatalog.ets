/**
 * **按需下载资源**的清单。1.1.2 起语音识别模型不再随包,改为用到才下
 * (设计口径见 `docs/ON-DEMAND-ASSETS.md`)。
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

  static files(): AssetFile[] {
    return [ModelCatalog.ASR_MODEL, ModelCatalog.ASR_TOKENS];
  }

  static totalBytes(): number {
    return ModelCatalog.ASR_MODEL.bytes + ModelCatalog.ASR_TOKENS.bytes;
  }

  /**
   * 下载地址模板,`{file}` 会被替换成文件名。**按序尝试**:主路镜像挂了自动落到 GitHub。
   * ⚠️ 上线前必须把两个文件传到这两个地址(用 `android/tools/pack-models.sh` 生成并核对)。
   */
  static sources(file: string): string[] {
    return [
      `${ModelCatalog.MIRROR}/${ModelCatalog.ASR_ID}/v${ModelCatalog.ASR_VERSION}/${file}`,
      `${ModelCatalog.GITHUB}/models-v1/${file}`
    ];
  }
}
