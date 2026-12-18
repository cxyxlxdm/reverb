import worker from '@ohos.worker';
import type { MessageEvents, ErrorEvent } from '@ohos.worker';
import type common from '@ohos.app.ability.common';
import { ModelCatalog, ModelSpec } from '../../data/ModelCatalog';
import { ModelEnsure, ModelStore } from '../../data/ModelStore';
import { SettingsStore } from '../../store/SettingsStore';
import { Log } from '../../util/Logger';

/** 中英互译的两个方向。 */
export enum TranslationDir {
  EnZh = 0,
  ZhEn = 1
}

export function dirSource(dir: TranslationDir): string {
  return dir === TranslationDir.EnZh ? 'en' : 'zh-Hans';
}

export function dirTarget(dir: TranslationDir): string {
  return dir === TranslationDir.EnZh ? 'zh-Hans' : 'en';
}

/** en→zh 在源句首加语言标记 `>>cmn_Hans<<`;zh→en 不加。 */
export function dirPrefix(dir: TranslationDir): string {
  return dir === TranslationDir.EnZh ? '>>cmn_Hans<<' : '';
}

export function dirModel(dir: TranslationDir): ModelSpec {
  return dir === TranslationDir.EnZh ? ModelCatalog.translateEnZh() : ModelCatalog.translateZhEn();
}

export function dirForLanguages(source: string, target: string): TranslationDir | null {
  if (source === 'en' && target.startsWith('zh')) return TranslationDir.EnZh;
  if (source.startsWith('zh') && target === 'en') return TranslationDir.ZhEn;
  return null;
}

export function encoderFile(dir: TranslationDir): string {
  return dir === TranslationDir.EnZh ? ModelCatalog.EN_ZH_ENCODER.name : ModelCatalog.ZH_EN_ENCODER.name;
}

export function decoderFile(dir: TranslationDir): string {
  return dir === TranslationDir.EnZh ? ModelCatalog.EN_ZH_DECODER.name : ModelCatalog.ZH_EN_DECODER.name;
}

export function tokenizerFile(dir: TranslationDir): string {
  return dir === TranslationDir.EnZh ? ModelCatalog.EN_ZH_TOKENIZER.name : ModelCatalog.ZH_EN_TOKENIZER.name;
}

interface TranslateCommand {
  cmd: string;
  jobId: number;
  encoder: string;
  decoder: string;
  tokenizer: string;
  prefix: string;
  text: string;
  maxTokens: number;
}

interface TranslateReply {
  cmd: string;
  jobId: number;
  ok: boolean;
  text: string;
  message: string;
}

/** 一次翻译调用的结局。 */
export class TransOutcome {
  kind: string;   // 'ok' | 'unmetered' | 'failed'
  text: string;

  constructor(kind: string, text: string) {
    this.kind = kind;
    this.text = text;
  }

  static ok(text: string): TransOutcome {
    return new TransOutcome('ok', text);
  }

  static unmetered(): TransOutcome {
    return new TransOutcome('unmetered', '');
  }

  static failed(): TransOutcome {
    return new TransOutcome('failed', '');
  }
}

/**
 * 端侧翻译引擎(鸿蒙)。对应 Android `playback/translate/TranslateEngine.kt`。
 *
 * 两件事分开:**模型就绪**走 `ModelStore`(下载、校验、蜂窝闸门),**推理**走
 * `TranslateWorker` + `libreverb_translate.so`(共享 C++ 核心,与 Android 同一份)。
 * 两个方向各自一个 `ModelStore`,独立下载、独立删除;Worker 里同一时刻只常驻一个方向。
 *
 * ⚠️ 1.1.7 真机上曾把推理挪到主线程试过:模型加载读 240 MB + ORT 建会话超过 6 秒,
 * 直接被系统按 THREAD_BLOCK_6S 杀掉。native 侧 ORT 加载/IR 兼容修好后 Worker 才是正解:
 * 模型 `open` 与每句 `translate` 都在 Worker 线程,UI 只收结果。
 */
export class OpusMtEngine {
  private static readonly TAG: string = 'Translate';
  private static readonly WORKER_URL: string = 'entry/ets/playback/translate/TranslateWorker.ets';

  private enZhStore: ModelStore;
  private zhEnStore: ModelStore;
  private wk: worker.ThreadWorker | null = null;
  private jobSeq: number = 0;
  private pending: Map<number, (ok: boolean, text: string, message: string) => void> =
    new Map<number, (ok: boolean, text: string, message: string) => void>();

  constructor(ctx: common.UIAbilityContext, settings: SettingsStore | null) {
    this.enZhStore = new ModelStore(ctx, settings, ModelCatalog.translateEnZh());
    this.zhEnStore = new ModelStore(ctx, settings, ModelCatalog.translateZhEn());
  }

  /** 设置页与进度读的是这一份 ModelStore 的状态(同一实例,不另建)。 */
  store(dir: TranslationDir): ModelStore {
    return dir === TranslationDir.EnZh ? this.enZhStore : this.zhEnStore;
  }

  /**
   * 翻译一句。模型没就绪时先下载(经 `onStage` 报进度)。
   * @param onStage `(stage, done, total)`,stage 为 'downloading' | 'loading'
   */
  async translate(text: string, dir: TranslationDir,
    onStage: (stage: string, done: number, total: number) => void): Promise<TransOutcome> {
    const store = this.store(dir);
    if (store.sizesMatch()) onStage('loading', 0, 0);
    const ensure = await store.ensure((done: number, total: number) => {
      onStage('downloading', done, total);
    });
    if (ensure === ModelEnsure.NeedUnmetered) return TransOutcome.unmetered();
    if (ensure !== ModelEnsure.Ready) {
      Log.w(OpusMtEngine.TAG, `翻译模型下载失败 dir=${dir}`);
      return TransOutcome.failed();
    }
    onStage('loading', 0, 0);
    const w = this.ensureWorker();
    if (w === null) return TransOutcome.failed();
    const jobId = this.jobSeq + 1;
    this.jobSeq = jobId;
    const maxTokens = Math.min(256, Math.max(32, text.length * 2 + 16));
    return await new Promise<TransOutcome>((resolve) => {
      this.pending.set(jobId, (ok: boolean, out: string, message: string) => {
        if (!ok) {
          Log.w(OpusMtEngine.TAG, `翻译失败:${message}`);
          resolve(TransOutcome.failed());
        } else {
          resolve(TransOutcome.ok(out));
        }
      });
      try {
        w.postMessage({
          cmd: 'translate',
          jobId: jobId,
          encoder: store.pathOf(encoderFile(dir)),
          decoder: store.pathOf(decoderFile(dir)),
          tokenizer: store.pathOf(tokenizerFile(dir)),
          prefix: dirPrefix(dir),
          text: text,
          maxTokens: maxTokens
        } as TranslateCommand);
      } catch (e) {
        Log.e(OpusMtEngine.TAG, `派发翻译任务失败:${(e as Error).message}`);
        this.pending.delete(jobId);
        this.dropWorker();
        resolve(TransOutcome.failed());
      }
    });
  }

  /** 释放 Worker(连同其中加载的模型句柄)。下次翻译会重新加载模型。 */
  release(): void {
    this.dropWorker();
  }

  private ensureWorker(): worker.ThreadWorker | null {
    if (this.wk !== null) return this.wk;
    try {
      const w = new worker.ThreadWorker(OpusMtEngine.WORKER_URL);
      w.onmessage = (e: MessageEvents): void => {
        const m = e.data as TranslateReply;
        if (m.cmd !== 'result') return;
        const cb = this.pending.get(m.jobId);
        if (cb === undefined) return;
        this.pending.delete(m.jobId);
        cb(m.ok, m.text, m.message);
      };
      w.onerror = (err: ErrorEvent): void => {
        Log.e(OpusMtEngine.TAG, `翻译线程出错:${err.message}`);
        this.dropWorker();
      };
      this.wk = w;
      return w;
    } catch (e) {
      Log.e(OpusMtEngine.TAG,
        `创建翻译线程失败(检查 build-profile 的 sourceOption.workers):${(e as Error).message}`);
      return null;
    }
  }

  private dropWorker(): void {
    const w = this.wk;
    this.wk = null;
    if (w !== null) {
      try {
        w.terminate();
      } catch (e) {
        // 忽略
      }
    }
    // 线程没了,在途的调用不会再有回音 —— 统一按失败结算,别让调用方永远挂着
    this.pending.forEach((cb: (ok: boolean, text: string, message: string) => void) => {
      cb(false, '', 'worker terminated');
    });
    this.pending.clear();
  }
}
