import worker from '@ohos.worker';
import type { MessageEvents, ErrorEvent } from '@ohos.worker';
import http from '@ohos.net.http';
import fs from '@ohos.file.fs';
import type common from '@ohos.app.ability.common';
import { Episode, TranscribedSegment } from '../../model/Models';
import { TranscriptState, TranscriptSink, SpeechTranscriberLike } from '../../store/TranscriptStore';
import { SettingsStore } from '../../store/SettingsStore';
import { ModelEnsure, ModelStore } from '../../data/ModelStore';
import { blockedByCellular } from '../../util/CellularGate';
import { Log } from '../../util/Logger';
import { PcmReader } from '../PcmReader';
import { SenseVoiceText } from './SenseVoiceText';

interface ModelFiles {
  model: string;
  tokens: string;
}

interface AsrCommand {
  cmd: string;
  jobId: number;
  audio: string;
  model: string;
  tokens: string;
  lang: string;
  /// 语音搜索(`cmd='samples'`)带的那段 PCM;其余命令传空数组
  samples: Float32Array;
}

interface AsrMessage {
  cmd: string;
  jobId: number;
  ok: boolean;
  message: string;
  seg: TranscribedSegment | null;
  /// 仅 `samples` 任务(语音搜索)的 `text` 消息带它
  text?: string;
}

/**
 * 本机离线识别:**sherpa-onnx + SenseVoiceSmall int8**(1.0.8 起替换系统 Core Speech Kit)。
 *
 * 为什么换掉系统识别(真机实测的结论,见 Features.LOCAL_ASR 的注释与 H62):
 * 系统的 Core Speech Kit 离线档是给"短语音输入/命令词"设计的 —— 一次会话的 VAD
 * 检测到句末静音就收工,10 分钟的中文单集只出 14 行碎片。换成本端后同一段素材能出完整稿件,
 * 中文准确率也明显更好;代价是模型 228 MB(与 Android 同一取舍,用户已拍板)。
 * **1.1.2 起这 228 MB 不再随包**,改为首次使用时从镜像下载(见 `docs/ON-DEMAND-ASSETS.md`),
 * 落点仍是 `filesDir/sensevoice/` —— 与 1.1.1 从 rawfile 拷贝的目标路径一致,老用户零下载。
 *
 * 结构上与 Android `SenseVoiceEngine` 一一对应,但**多一层 Worker**:
 * sherpa 的 `decode()` 是同步阻塞的 native 调用,放在 UI 线程上每块 26 秒音频要冻两三秒
 * (见 `asr/AsrWorker.ets` 的文件头)。宿主这里只负责:下载音频 → 让 `ModelStore` 备好模型
 * → 起 Worker → 把 Worker 回传的句子转给 `TranscriptStore`。
 *
 * 与另三端的差别(写在这里免得对不上):
 *  - 官方逐字稿那条路不经过这里,与引擎是否可用无关;
 *  - 模型只认 zh / en / ja / ko / yue,法语西语界面由 `supports` 提前说清原因。
 */
export class SenseVoiceTranscriber implements SpeechTranscriberLike {
  private static readonly TAG: string = 'SenseVoice';
  private static readonly MODEL_NAME: string = 'model.int8.onnx';
  private static readonly TOKENS_NAME: string = 'tokens.txt';
  /// Worker 脚本路径:相对模块根(entry),不是相对本文件。改路径要同时改
  /// `entry/build-profile.json5` 的 sourceOption.workers,否则构造时报 10200007。
  private static readonly WORKER_URL: string = 'entry/ets/playback/asr/AsrWorker.ets';
  /// 本进程内的临时件序号,给 `asr_*` 文件名加唯一性(与 SpeechTranscriber 同一条)
  private static seq: number = 0;

  private ctx: common.UIAbilityContext;
  /// 蜂窝闸门的判据要读它(用户那个开关)。构造时由 `AppContainer` 传进来。
  private settings: SettingsStore | null;
  /**
   * 按需下载的模型(1.1.2 起模型不再随包,见 `docs/ON-DEMAND-ASSETS.md`)。
   * 与设置页共用同一个实例 —— 否则一边在下、另一边还写着"未下载"。
   */
  private models: ModelStore;
  private cancelled: boolean = false;
  /// 常驻 Worker:模型只加载一次,复用同一线程(理由见 AsrWorker 文件头)
  private wk: worker.ThreadWorker | null = null;
  private jobSeq: number = 0;
  private currentJob: number = -1;
  /**
   * 语音搜索专用的 Worker。
   *
   * 为什么不复用整集转写那个:worker 里的任务**串行排队**(见 AsrWorker 的 pump),
   * 一整集转写会把它占上几十秒,用户点一下麦克风要等整集跑完才出字。
   * 代价是模型在这条线程里再加载一份(首次数秒、常驻内存) —— 与"点一下就能说话"
   * 相比值得;它只在用户第一次用语音搜索之后才存在。
   */
  private voiceWk: worker.ThreadWorker | null = null;
  private voiceJobSeq: number = 0;
  /// 当前这次调用的收尾函数。取消时直接结算,不让调用方等 worker 跑完这一块
  private settle: ((ok: boolean) => void) | null = null;
  /// 在途的音频下载。取消时顺手断掉 —— 否则切集之后那几十 MB 还会继续下完才停
  /// (数据最终会被 stale 分支清掉,但流量与时间已经花了)
  private req: http.HttpRequest | null = null;
  /**
   * 上一次 `downloadToCache` 是不是**被闸门拦下**的。
   *
   * 为什么要一个字段:那个方法用空串表示"没拿到音频",而"被闸门拦下"与"网络失败"
   * 是两件必须说不同话的事(前者改个开关就能用,后者只能重试)。加一个返回值类型会牵动
   * 所有调用点,而这里只有一个调用点 —— 一个私有布尔更小。
   */
  private audioBlocked: boolean = false;

  constructor(ctx: common.UIAbilityContext, settings: SettingsStore | null, models: ModelStore) {
    this.ctx = ctx;
    this.settings = settings;
    this.models = models;
  }

  /// 设置页那一行要显示"已下载 / 未下载 / 进度",它读的就是同一个 `ModelStore`
  modelStore(): ModelStore {
    return this.models;
  }

  /**
   * 引擎在这台设备上能不能用。两条都要:**native 的 PCM 解码模块在**
   * (ArkTS 层没有解封装/解码 API,只能走 native,见 `PcmReader`),而且模型下得下来。
   *
   * **不看模型在不在**:模型是 228 MB 的外部资源,1.1.2 起按需下载 —— 把它算进
   * "能不能用"会让第一次使用的用户在按钮出现之前就被判成"没有引擎"。
   * 模型缺失由 `transcribe` 里那一步下载负责(它会如实报下载进度或失败)。
   */
  available(): boolean {
    return PcmReader.available();
  }

  /// 这个界面语言有没有对应的本机识别。法语 / 西语界面返回 false(界面据此说清原因)
  supports(localeId: string): boolean {
    return SenseVoiceText.supports(localeId);
  }

  cancel(): void {
    this.cancelled = true;
    if (this.settle !== null) {
      const done = this.settle;
      this.settle = null;
      done(false);
    }
    if (this.wk !== null && this.currentJob >= 0) {
      try {
        this.wk.postMessage({
          cmd: 'cancel', jobId: this.currentJob, audio: '',
          model: '', tokens: '', lang: '', samples: new Float32Array(0)
        } as AsrCommand);
      } catch (e) {
        // 忽略:worker 已经没了,下一次起任务会重建
      }
    }
    this.currentJob = -1;
    if (this.req !== null) {
      try {
        this.req.destroy();
      } catch (e) {
        // 忽略:下载线程已经结束
      }
    }
  }

  async transcribe(
    episode: Episode,
    localPath: string,
    localeId: string,
    sink: TranscriptSink,
    onState: (s: TranscriptState) => void,
    stale: () => boolean,
    onModelProgress: (done: number, total: number) => void
  ): Promise<boolean> {
    this.cancelled = false;
    const lang = SenseVoiceText.engineLanguage(localeId);
    if (lang.length === 0) {
      Log.w(SenseVoiceTranscriber.TAG, `这个界面语言没有可用的本机识别 locale=${localeId}`);
      return false;
    }

    // 1) 音频:已下载的直接用;否则先下到缓存目录(转完就删)
    let audio = localPath;
    let temp = '';
    if (audio.length === 0 || !SenseVoiceTranscriber.exists(audio)) {
      onState(TranscriptState.DownloadingAudio);
      temp = await this.downloadToCache(episode);
      if (temp.length === 0) {
        // 被闸门拦下时要说清"改哪个开关",不要落成泛泛的失败(见 TranscriptState.NeedUnmetered);
        // 网络失败仍然是失败,两者不能混成一句话
        if (!this.cancelled && this.audioBlocked) onState(TranscriptState.NeedUnmetered);
        return false;
      }
      audio = temp;
    }
    if (stale() || this.cancelled) {
      SenseVoiceTranscriber.cleanup(temp);
      return false;
    }

    // 2) 模型:1.1.2 起**按需下载**(首次 228 MB)。老用户文件已在 filesDir/sensevoice/,只补一次 sha
    if (this.models.sizesMatch()) {
      // 文件齐了,但可能还要补一次 228 MB 的 sha256(约 1~2 s):先占位,别让界面停在上一态
      onState(TranscriptState.Running);
    } else {
      onState(TranscriptState.DownloadingModel);
      onModelProgress(0, this.models.totalBytes());
    }
    const ensure = await this.models.ensure(onModelProgress);
    if (ensure === ModelEnsure.NeedUnmetered) {
      SenseVoiceTranscriber.cleanup(temp);
      onState(TranscriptState.NeedUnmetered);
      return false;
    }
    if (ensure !== ModelEnsure.Ready) {
      Log.e(SenseVoiceTranscriber.TAG, '模型不可用,本次无法转写');
      SenseVoiceTranscriber.cleanup(temp);
      return false;
    }
    if (stale() || this.cancelled) {
      SenseVoiceTranscriber.cleanup(temp);
      return false;
    }
    onState(TranscriptState.Running);
    const files: ModelFiles = {
      model: this.models.modelPath(),
      tokens: this.models.tokensPath()
    };

    // 3) 起 Worker,流式拿句子
    const w = this.ensureWorker();
    if (w === null) {
      SenseVoiceTranscriber.cleanup(temp);
      return false;
    }
    const jobId = this.jobSeq + 1;
    this.jobSeq = jobId;
    this.currentJob = jobId;

    return await new Promise<boolean>((resolve) => {
      let settled = false;
      const finish = (ok: boolean): void => {
        if (settled) return;
        settled = true;
        if (this.currentJob === jobId) {
          this.currentJob = -1;
          this.settle = null;
        }
        SenseVoiceTranscriber.cleanup(temp);
        resolve(ok);
      };
      this.settle = finish;

      w.onmessage = (e: MessageEvents): void => {
        const m = e.data as AsrMessage;
        // 上一个任务的尾巴(宿主已取消/已切集)一律丢掉 —— 不带 jobId 判断会把
        // 上一集的句子写进这一集(与 `TranscriptStore` 的代次判据同一件事)。
        if (m.jobId !== jobId) return;
        if (m.cmd === 'segment') {
          if (m.seg !== null && !stale() && !this.cancelled) sink.onSegment(m.seg);
        } else if (m.cmd === 'done') {
          finish(m.ok && !stale() && !this.cancelled);
        } else if (m.cmd === 'error') {
          Log.e(SenseVoiceTranscriber.TAG, `识别失败:${m.message}`);
          finish(false);
        }
      };
      w.onerror = (err: ErrorEvent): void => {
        Log.e(SenseVoiceTranscriber.TAG, `Worker 出错:${err.message}`);
        // 线程已经不健康了:丢掉句柄,下一次转写重建(模型会重新加载,但这是失败路径)
        this.dropWorker();
        finish(false);
      };

      try {
        w.postMessage({
          cmd: 'start', jobId: jobId, audio: audio,
          model: files.model, tokens: files.tokens, lang: lang, samples: new Float32Array(0)
        } as AsrCommand);
      } catch (e) {
        Log.e(SenseVoiceTranscriber.TAG, `派发转写任务失败:${(e as Error).message}`);
        this.dropWorker();
        finish(false);
      }
    });
  }

  // ── 内部 ──

  /**
   * 语音搜索:识别一段已经录好的 16k 单声道 PCM。
   *
   * 与 `transcribe` 共用模型拷贝与引擎配置,但不读文件、不分块、不要时间轴 ——
   * 录音上限 30 秒,SenseVoice 一窗吃完;结果原样返回给界面填进搜索框。
   * 返回 null 表示没识别出内容、模型不可用或出错(三种都由界面统一提示"没听清")。
   *
   * 只认 `engineLanguage` 支持的语言(zh/en/ja/ko/yue),法语西语界面在点麦克风之前
   * 就由 `supports` 拦下,这里再兜一次。
   */
  async transcribeSamples(samples: Float32Array, localeId: string): Promise<string | null> {
    const lang = SenseVoiceText.engineLanguage(localeId);
    if (lang.length === 0 || samples.length === 0) return null;
    // 语音搜索也会触发模型下载(首次 228 MB)。这里没有阶段可报 ——
    // 界面上是搜索按钮自己在转圈,见 docs/ON-DEMAND-ASSETS.md 第六节。
    const ensure = await this.models.ensure((done: number, total: number) => {});
    if (ensure !== ModelEnsure.Ready) return null;
    const files: ModelFiles = {
      model: this.models.modelPath(),
      tokens: this.models.tokensPath()
    };
    const w = this.ensureVoiceWorker();
    if (w === null) return null;
    const jobId = this.voiceJobSeq + 1;
    this.voiceJobSeq = jobId;

    return await new Promise<string | null>((resolve) => {
      let settled = false;
      const finish = (text: string | null): void => {
        if (settled) return;
        settled = true;
        resolve(text);
      };
      w.onmessage = (e: MessageEvents): void => {
        const m = e.data as AsrMessage;
        if (m.jobId !== jobId) return;
        if (m.cmd === 'text') {
          const text = m.text === undefined ? '' : m.text;
          // 纯标记([音乐] / (掌声))与空串都按"没听清"处理,不把括号塞进搜索框
          finish(SenseVoiceText.keep(text, '') ? text : null);
        } else if (m.cmd === 'done') {
          finish(null);
        } else if (m.cmd === 'error') {
          Log.e(SenseVoiceTranscriber.TAG, `语音查询识别失败:${m.message}`);
          this.dropVoiceWorker();
          finish(null);
        }
      };
      w.onerror = (err: ErrorEvent): void => {
        Log.e(SenseVoiceTranscriber.TAG, `语音查询线程出错:${err.message}`);
        this.dropVoiceWorker();
        finish(null);
      };
      try {
        w.postMessage({
          cmd: 'samples', jobId: jobId, audio: '',
          model: files.model, tokens: files.tokens, lang: lang, samples: samples
        } as AsrCommand);
      } catch (e) {
        Log.e(SenseVoiceTranscriber.TAG, `派发语音查询失败:${(e as Error).message}`);
        this.dropVoiceWorker();
        finish(null);
      }
    });
  }

  private ensureVoiceWorker(): worker.ThreadWorker | null {
    if (this.voiceWk !== null) return this.voiceWk;
    try {
      this.voiceWk = new worker.ThreadWorker(SenseVoiceTranscriber.WORKER_URL);
      return this.voiceWk;
    } catch (e) {
      Log.e(SenseVoiceTranscriber.TAG, `创建语音查询线程失败:${(e as Error).message}`);
      return null;
    }
  }

  private dropVoiceWorker(): void {
    const w = this.voiceWk;
    this.voiceWk = null;
    if (w === null) return;
    try {
      w.terminate();
    } catch (e) {
      // 忽略
    }
  }

  private ensureWorker(): worker.ThreadWorker | null {
    if (this.wk !== null) return this.wk;
    try {
      this.wk = new worker.ThreadWorker(SenseVoiceTranscriber.WORKER_URL);
      return this.wk;
    } catch (e) {
      Log.e(SenseVoiceTranscriber.TAG,
        `创建识别线程失败(检查 build-profile 的 sourceOption.workers):${(e as Error).message}`);
      return null;
    }
  }

  private dropWorker(): void {
    const w = this.wk;
    this.wk = null;
    if (w === null) return;
    try {
      w.terminate();
    } catch (e) {
      // 忽略
    }
  }

  /**
   * 转写前把整集音频拉下来。这是本端**第三条**大流量路径,必须过同一道蜂窝闸门
   * (见 REVIEW-2026-10-25 中-3 与 `util/CellularGate.ets`)。拦下来时返回空串并把
   * `audioBlocked` 置真,调用方据此报 `NeedUnmetered` 而不是"失败"。
   */
  private async downloadToCache(episode: Episode): Promise<string> {
    if (episode.audioUrl.length === 0) return '';
    this.audioBlocked = false;
    if (await blockedByCellular(this.settings, SenseVoiceTranscriber.TAG)) {
      Log.w(SenseVoiceTranscriber.TAG, '蜂窝闸门拦下待转写音频的下载(整集几十 MB),本次转换不启动');
      this.audioBlocked = true;
      return '';
    }
    // 临时件名带本次调用号:这个文件转完就删、没有调用点按 id 反推路径,
    // 唯一的号还能顺带挡住"同一集并发两次"写同一个文件(与 SpeechTranscriber 同一条)
    SenseVoiceTranscriber.seq += 1;
    const dest = `${this.ctx.cacheDir}/asr-${SenseVoiceTranscriber.hash(episode.id)}-${SenseVoiceTranscriber.seq}.audio`;
    const part = `${dest}.part`;
    const req = http.createHttp();
    this.req = req;
    let file: fs.File | null = null;
    try {
      // **必须走 requestInStream**:`.request()` 的参数只有响应体在内存里这一种形态,
      // 而鸿蒙的 http 栈给内存响应体设了上限 —— 实测一集 70 MB 的音频在 21:53:06 报
      // "response data exceeds the maximum limit"(libcurl CURLcode 23),
      // 整集转写直接夭折。分片写盘是 DownloadManager / AudioCacheManager 早就在用的路,
      // 这里原先抄了最简单的那个写法,踩的正是它们注释里已经写过的坑(H264)。
      file = await fs.open(part, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      const fd = file.fd;
      // 分片写要**串行**:`dataReceive` 的到达可能快过写盘,并发写同一个 fd 会错序。
      // 顺序一乱,音频就再也解不出正确的时间轴(与另外两个下载器同一条)。
      let chain: Promise<void> = Promise.resolve();
      let written = 0;
      let writeFailed = '';
      req.on('dataReceive', (chunk: ArrayBuffer) => {
        chain = chain.then((): Promise<void> => {
          if (writeFailed.length > 0) return Promise.resolve();
          return fs.write(fd, chunk).then((n: number) => { written += n; })
            .catch((err: Error) => { writeFailed = err.message; });
        });
      });
      const code = await req.requestInStream(episode.audioUrl, {
        method: http.RequestMethod.GET,
        header: { 'User-Agent': 'Reverb/1.0 (HarmonyOS podcast client)' },
        connectTimeout: 15000,
        readTimeout: 180000
      });
      await chain;
      await fs.close(file);
      file = null;
      if (code !== 200 || writeFailed.length > 0 || written === 0) {
        Log.w(SenseVoiceTranscriber.TAG, `音频下载失败 http=${code} 写入=${written}B ${writeFailed}`);
        SenseVoiceTranscriber.cleanup(part);
        return '';
      }
      // 先 rename 再交出去:中途被杀只会留下 `.part`,不会被下一次当成完整音频去解
      SenseVoiceTranscriber.cleanup(dest);
      await fs.rename(part, dest);
      Log.i(SenseVoiceTranscriber.TAG, `待转写音频就绪 ${Math.round(written / 1024 / 1024)} MB`);
      return dest;
    } catch (e) {
      Log.e(SenseVoiceTranscriber.TAG, `音频下载失败:${(e as Error).message}`);
      if (file !== null) {
        try {
          await fs.close(file);
        } catch (e2) {
          // 忽略
        }
      }
      SenseVoiceTranscriber.cleanup(part);
      return '';
    } finally {
      if (this.req === req) this.req = null;
      try {
        req.off('dataReceive');
        req.destroy();
      } catch (e) {
        // 忽略
      }
    }
  }

  private static exists(p: string): boolean {
    try {
      return fs.accessSync(p);
    } catch (e) {
      return false;
    }
  }

  private static cleanup(p: string): void {
    if (p.length === 0) return;
    try {
      fs.unlinkSync(p);
    } catch (e) {
      // 忽略
    }
  }

  /// id → int32 短键。**不是唯一键**,临时件名另外带了序号(见 `downloadToCache`)
  private static hash(s: string): number {
    let h = s.length;
    for (let i = 0; i < s.length; i++) {
      h = (h * 31 + s.charCodeAt(i)) | 0;
    }
    return Math.abs(h);
  }
}
