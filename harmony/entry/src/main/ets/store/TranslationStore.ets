import fs from '@ohos.file.fs';
import { Episode, TranscribedSegment } from '../model/Models';
import { J } from '../net/Http';
import { OpusMtEngine, TransOutcome, TranslationDir, dirForLanguages } from '../playback/translate/OpusMtEngine';
import { TranscriptTranslation } from '../playback/translate/TranscriptTranslation';
import { Log } from '../util/Logger';

/** 翻译状态。与 Android `TranslationStore.State` 一一对应(ArkTS 枚举带不了负载,进度另放字段)。 */
export enum TransState {
  Idle = 0,
  Preparing = 1,
  DownloadingModel = 2,
  LoadingModel = 3,
  Translating = 4,
  Done = 5,
  Failed = 6,
  Unsupported = 7,
  NeedUnmetered = 8
}

/**
 * 逐字稿翻译的状态机与缓存(鸿蒙)。对应 Android `data/local/TranslationStore.kt`、
 * Apple `TranscriptTranslator`。语义三端一致:
 *  - 方向由正文判定(中→英、英→中),不跟界面语言;
 *  - 40 句一批,进度可见;
 *  - 译文按「集 × 源语言 × 目标语言」缓存,与逐字稿同目录(`transcripts/`);
 *  - 缓存失效 = 版本 + 归属 id + 正文 SHA-256 摘要三重判据;
 *  - 换集 / 重转时 `reset()` 作废在途任务与旧译文。
 */
@Observed
export class TranslationStore {
  private static readonly TAG: string = 'Translate';
  private static readonly DIR: string = 'transcripts';
  private static readonly BATCH_SIZE: number = 40;

  state: TransState = TransState.Idle;
  /// 与 `segments` 逐条对齐;空串表示这一句没有译文(原文为空)。
  lines: string[] = [];
  showsTranslation: boolean = false;
  sourceLanguage: string = '';
  targetLanguage: string = '';

  /// 模型下载进度(枚举带不了负载,与 `TranscriptStore.modelDone/modelTotal` 同口径)
  modelDone: number = 0;
  modelTotal: number = 0;
  /// 翻译进度
  done: number = 0;
  total: number = 0;

  private filesDir: string = '';
  private episodeId: string = '';
  private transcriptKey: string = '';
  private generation: number = 0;

  init(filesDir: string): void {
    this.filesDir = filesDir;
    try {
      const d = `${filesDir}/${TranslationStore.DIR}`;
      if (!fs.accessSync(d)) fs.mkdirSync(d);
    } catch (e) {
      Log.w(TranslationStore.TAG, `建译文目录失败:${(e as Error).message}`);
    }
  }

  isBusy(): boolean {
    return this.state === TransState.Preparing || this.state === TransState.DownloadingModel
      || this.state === TransState.LoadingModel || this.state === TransState.Translating;
  }

  /**
   * 切集 / 重转时作废在途任务与当前译文(不删磁盘缓存)。
   * 界面在换集与稿子内容变化时调;同一集的同一份稿重复调是无害的。
   */
  sync(episodeId: string, segments: TranscribedSegment[]): void {
    const first = segments.length > 0 ? segments[0].startMs : -1;
    const last = segments.length > 0 ? segments[segments.length - 1].startMs : -1;
    const key = `${segments.length}:${first}:${last}`;
    if (episodeId === this.episodeId && key === this.transcriptKey) return;
    const sameEpisode = episodeId === this.episodeId;
    // 同一集正在翻译、稿子只是流式追加(转写还没结束)时不打断;只有换集或稿子换了一份才作废
    if (sameEpisode && this.isBusy() && segments.length >= this.lines.length
      && this.transcriptKey.length > 0) {
      this.transcriptKey = key;
      return;
    }
    this.reset();
    this.episodeId = episodeId;
    this.transcriptKey = key;
  }

  reset(): void {
    this.generation += 1;
    this.state = TransState.Idle;
    this.lines = [];
    this.showsTranslation = false;
    this.sourceLanguage = '';
    this.targetLanguage = '';
    this.modelDone = 0;
    this.modelTotal = 0;
    this.done = 0;
    this.total = 0;
    this.episodeId = '';
    this.transcriptKey = '';
  }

  toggleVisible(): void {
    if (this.lines.length === 0) return;
    this.showsTranslation = !this.showsTranslation;
  }

  /**
   * 用户点「翻译」:判定语言 → 命中缓存就秒显 → 否则启动后台任务。
   */
  async begin(episode: Episode, segments: TranscribedSegment[], engine: OpusMtEngine | null): Promise<void> {
    if (segments.length === 0 || this.isBusy()) return;
    this.generation += 1;
    const gen = this.generation;
    this.episodeId = episode.id;
    this.lines = [];
    this.showsTranslation = false;
    this.modelDone = 0;
    this.modelTotal = 0;
    this.done = 0;
    this.total = 0;

    const source = TranscriptTranslation.sourceLanguage(segments);
    const target = source === null ? null : TranscriptTranslation.targetFor(source);
    const dir = source !== null && target !== null ? dirForLanguages(source, target) : null;
    if (source === null || target === null || dir === null) {
      this.sourceLanguage = '';
      this.targetLanguage = '';
      this.state = TransState.Unsupported;
      Log.i(TranslationStore.TAG, `源语言不在中英范围内,不提供翻译 id=${episode.id}`);
      return;
    }
    if (engine === null) {
      this.state = TransState.Failed;
      return;
    }
    this.sourceLanguage = source;
    this.targetLanguage = target;
    this.state = TransState.Preparing;
    const digest = await TranscriptTranslation.digest(segments, target);
    if (gen !== this.generation) return;
    const cached = await this.loadCache(episode.id, source, target, digest);
    if (gen !== this.generation) return;
    if (cached !== null) {
      this.lines = cached;
      this.state = TransState.Done;
      this.showsTranslation = true;
      Log.i(TranslationStore.TAG, `命中译文缓存 ${cached.length} 句 id=${episode.id}`);
      return;
    }
    await this.runTranslate(gen, episode.id, segments, source, target, dir, digest, engine);
  }

  private async runTranslate(gen: number, id: string, segments: TranscribedSegment[],
    source: string, target: string, dir: TranslationDir, digest: string,
    engine: OpusMtEngine): Promise<void> {
    const total = segments.length;
    const out: string[] = [];
    for (let i = 0; i < total; i++) out.push('');
    this.total = total;
    this.done = 0;
    this.state = TransState.Translating;
    let i = 0;
    while (i < total) {
      if (gen !== this.generation) return;
      const end = Math.min(i + TranslationStore.BATCH_SIZE, total);
      for (let idx = i; idx < end; idx++) {
        if (gen !== this.generation) return;
        const text = segments[idx].text.trim();
        if (text.length === 0) continue;
        const outcome: TransOutcome = await engine.translate(text, dir,
          (stage: string, done: number, bytesTotal: number) => {
            if (gen !== this.generation) return;
            if (stage === 'downloading') {
              this.state = TransState.DownloadingModel;
              this.modelDone = done;
              this.modelTotal = bytesTotal;
            } else if (stage === 'loading') {
              this.state = TransState.LoadingModel;
            }
          });
        if (gen !== this.generation) return;
        if (outcome.kind === 'ok') {
          out[idx] = outcome.text;
        } else if (outcome.kind === 'unmetered') {
          this.state = TransState.NeedUnmetered;
          return;
        } else {
          this.state = TransState.Failed;
          Log.w(TranslationStore.TAG, `第 ${idx} 句翻译失败 id=${id}`);
          return;
        }
      }
      if (gen !== this.generation) return;
      this.lines = out.slice();
      this.done = end;
      this.total = total;
      this.state = TransState.Translating;
      i = end;
    }
    this.state = TransState.Done;
    this.showsTranslation = true;
    await this.saveCache(id, source, target, digest, out);
    Log.i(TranslationStore.TAG, `翻译完成 ${out.length} 句 id=${id}`);
  }

  // ── 缓存 ──

  private cachePath(episodeId: string, source: string, target: string): string {
    return `${this.filesDir}/${TranslationStore.DIR}/${TranscriptTranslation.cacheFileName(episodeId, source, target)}`;
  }

  private async loadCache(episodeId: string, source: string, target: string,
    expectDigest: string): Promise<string[] | null> {
    const path = this.cachePath(episodeId, source, target);
    try {
      if (!await fs.access(path)) return null;
      const root = JSON.parse(await fs.readText(path)) as Record<string, Object>;
      if (J.num(root, 'version') !== TranscriptTranslation.CACHE_VERSION) return null;
      if (J.str(root, 'episodeId') !== episodeId) return null;
      if (J.str(root, 'source') !== source || J.str(root, 'target') !== target) return null;
      if (J.str(root, 'digest') !== expectDigest) return null;
      const arr = J.arr(root, 'lines');
      const out: string[] = [];
      for (let i = 0; i < arr.length; i++) out.push(J.asStr(arr[i]));
      return out;
    } catch (e) {
      Log.w(TranslationStore.TAG, `译文缓存读坏了,当作没有:${(e as Error).message}`);
      return null;
    }
  }

  private async saveCache(episodeId: string, source: string, target: string,
    digest: string, lines: string[]): Promise<void> {
    const path = this.cachePath(episodeId, source, target);
    const tmp = `${path}.tmp`;
    const arr: Object[] = [];
    for (let i = 0; i < lines.length; i++) arr.push(lines[i]);
    const root: Record<string, Object> = {
      'version': TranscriptTranslation.CACHE_VERSION,
      'episodeId': episodeId,
      'source': source,
      'target': target,
      'digest': digest,
      'lines': arr
    };
    let file: fs.File | null = null;
    try {
      file = await fs.open(tmp, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      await fs.write(file.fd, JSON.stringify(root));
      await fs.fsync(file.fd);
      await fs.close(file);
      file = null;
      try {
        await fs.rename(tmp, path);
      } catch (e) {
        try {
          if (await fs.access(path)) await fs.unlink(path);
        } catch (e2) {
          // 忽略
        }
        await fs.rename(tmp, path);
      }
    } catch (e) {
      if (file !== null) {
        try {
          await fs.close(file);
        } catch (e2) {
          // 忽略
        }
      }
      Log.w(TranslationStore.TAG, `译文缓存写失败:${(e as Error).message}`);
    }
  }
}
