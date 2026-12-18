import http from '@ohos.net.http';
import fs from '@ohos.file.fs';
import cryptoFramework from '@ohos.security.cryptoFramework';
import type common from '@ohos.app.ability.common';
import { AssetFile, ModelCatalog, ModelSpec } from './ModelCatalog';
import { SettingsStore } from '../store/SettingsStore';
import { blockedByCellular } from '../util/CellularGate';
import { Log } from '../util/Logger';

/** `ensure()` 的三种结局。识别器据此决定报哪个 `TranscriptState`,不在这里编 UI 文案。 */
export enum ModelEnsure {
  Ready = 0,
  /// 要下模型,但被计费链路拦下了。**不是失败**,是"改个开关就能用"
  NeedUnmetered = 1,
  Failed = 2
}

/**
 * 按需资源(目前只有语音模型)的**下载、校验、删除**。1.1.2 新建,设计口径见
 * `docs/ON-DEMAND-ASSETS.md`。与 Android `data/assets/ModelStore.kt` **行为逐条对齐**。
 *
 * 为什么要有这么一层:模型不再随包之后,"把它弄到本地"就成了一条真正的网络路径,
 * 要有续传、校验、重试、闸门、进度。这些东西每一端都要有,写在引擎里会与
 * `downloadToCache` 那种"顺手 curl 一下"混在一起,而它们的失败语义完全不同
 * (前者决定"这个功能能不能用",后者只是"这一次转不了")。
 *
 * 三条容易写错、这里刻意固定的口径:
 * - **落点是 `filesDir/sensevoice/`,与 1.1.1 从 rawfile 拷贝的目标路径完全一致。**
 *   老用户升级后文件已经在那儿,判定顺序是"先认文件、再补 sha",零下载。
 * - **`.part` 保留**:下载中杀进程/断网,下次接着下(228 MB 重下是分钟级)。
 * - **校验失败就删掉重来**,不在坏数据上续传 —— 半截文件续上去只会得到一个 sha 永远不对的死循环。
 *
 * 不做两件事:不自动重下(3 次之后如实报错)、不在启动时预下载(用到才下)。
 */
export class ModelStore {
  private static readonly TAG: string = 'ModelStore';
  private static readonly PART_SUFFIX: string = '.part';
  private static readonly MARKER: string = '.verified.txt';
  private static readonly UA: string = 'Reverb/1.1 (HarmonyOS podcast client)';
  /// 3 次尝试、两次退避(文档写的是 1s / 3s / 8s;8s 那次之后不再等)
  private static readonly MAX_ATTEMPTS: number = 3;
  private static readonly BACKOFF: number[] = [1000, 3000];
  private static readonly PROGRESS_MS: number = 200;
  private static readonly PROGRESS_BYTES: number = 4 * 1024 * 1024;

  private ctx: common.UIAbilityContext;
  private settings: SettingsStore | null;
  private model: ModelSpec;
  private dir: string;

  /**
   * 全局互斥。**同一时刻只下一个文件、只下一个模型** —— 转写与语音搜索可能同时触发下载,
   * 不加锁就是两路各拉 228 MB。
   */
  private busy: boolean = false;
  private waiters: (() => void)[] = [];

  /// 在途请求。取消时直接 destroy —— 否则切集之后那 228 MB 还会继续下完才停
  private req: http.HttpRequest | null = null;
  private cancelled: boolean = false;

  constructor(ctx: common.UIAbilityContext, settings: SettingsStore | null, model: ModelSpec) {
    this.ctx = ctx;
    this.settings = settings;
    this.model = model;
    this.dir = `${ctx.filesDir}/${model.dir}`;
  }

  // ── 对外 ──

  pathOf(name: string): string {
    return `${this.dir}/${name}`;
  }

  modelPath(): string {
    return this.pathOf(ModelCatalog.ASR_MODEL.name);
  }

  tokensPath(): string {
    return this.pathOf(ModelCatalog.ASR_TOKENS.name);
  }

  totalBytes(): number {
    return this.model.totalBytes();
  }

  /**
   * 文件是否**看起来**齐(只看大小,不读盘算 sha)。设置页打开时用它出数 ——
   * 那里要的是"已下载 / 未下载",不是"校验通过";真正的校验在 `ensure()` 里做。
   */
  sizesMatch(): boolean {
    const files = this.model.files;
    for (let i = 0; i < files.length; i++) {
      const f = files[i];
      try {
        if (fs.statSync(this.pathOf(f.name)).size !== f.bytes) return false;
      } catch (e) {
        return false;
      }
    }
    return true;
  }

  /// 已占用字节(设置页那一行显示用)
  usageBytes(): number {
    let sum = 0;
    const files = this.model.files;
    for (let i = 0; i < files.length; i++) {
      try {
        sum += fs.statSync(this.pathOf(files[i].name)).size;
      } catch (e) {
        // 不在就不算
      }
      try {
        sum += fs.statSync(this.pathOf(`${files[i].name}${ModelStore.PART_SUFFIX}`)).size;
      } catch (e) {
        // 没有 .part
      }
    }
    return sum;
  }

  /**
   * 删掉模型。**只删模型文件,不动已生成的逐字稿缓存** —— 稿子是用户等了几分钟的结果,
   * 而模型下次转写再下就行。
   */
  deleteAll(): void {
    const files = this.model.files;
    for (let i = 0; i < files.length; i++) {
      ModelStore.unlink(this.pathOf(files[i].name));
      ModelStore.unlink(this.pathOf(`${files[i].name}${ModelStore.PART_SUFFIX}`));
    }
    ModelStore.unlink(this.pathOf(ModelStore.MARKER));
    Log.i(ModelStore.TAG, '模型已删除');
  }

  /// 取消在途下载。`.part` 保留,下次接着下。
  cancel(): void {
    this.cancelled = true;
    const r = this.req;
    if (r !== null) {
      try {
        r.destroy();
      } catch (e) {
        // 忽略:下载线程已经结束
      }
    }
  }

  /**
   * 保证模型就绪。**挂起直到做完或被取消**。
   *
   * @param onProgress `(已下载, 总字节)`。每 200 ms 或每 4 MB 一次,不逐块刷 UI。
   */
  async ensure(onProgress: (done: number, total: number) => void): Promise<ModelEnsure> {
    await this.acquire();
    try {
      this.cancelled = false;
      // 1) 快路径:标记与文件都对得上 → 零读盘
      if (await this.verified(false)) return ModelEnsure.Ready;
      // 2) 文件在、大小对,但没验过(老用户升级后的第一次)→ 补一次 sha,不下载
      if (await this.verified(true)) return ModelEnsure.Ready;
      // 3) 真要下:先过计费闸门。被拦就如实说,不静默降级
      if (await blockedByCellular(this.settings, ModelStore.TAG)) {
        Log.w(ModelStore.TAG, '模型下载被计费链路拦下');
        return ModelEnsure.NeedUnmetered;
      }
      return await this.downloadAll(onProgress);
    } finally {
      this.release();
    }
  }

  // ── 互斥 ──

  private acquire(): Promise<void> {
    if (!this.busy) {
      this.busy = true;
      return Promise.resolve();
    }
    return new Promise<void>((resolve: () => void) => {
      this.waiters.push(resolve);
    });
  }

  private release(): void {
    const next = this.waiters.shift();
    if (next !== undefined) {
      next();
      return;
    }
    this.busy = false;
  }

  // ── 校验 ──

  /**
   * 全部文件就绪?
   *
   * @param allowHash 允许算 sha。`false` 时只认**标记文件里记着的那一份**(大小 + mtime + sha 都对上),
   *   一次读盘都不用;`true` 才真的算一遍(228 MB 约 1~2 s,分块 await,不冻 UI)。
   */
  private async verified(allowHash: boolean): Promise<boolean> {
    const known = this.readMarker();
    let needWrite = known === null;
    const files = this.model.files;
    for (let i = 0; i < files.length; i++) {
      const f = files[i];
      const path = this.pathOf(f.name);
      let size = -1;
      let mtime = -1;
      try {
        const st = fs.statSync(path);
        size = st.size;
        mtime = st.mtime;
      } catch (e) {
        return false;
      }
      if (size !== f.bytes) return false;
      const rec = known === null ? null : known[f.name];
      if (rec !== undefined && rec === `${f.bytes}|${mtime}|${f.sha256}`) continue;
      if (!allowHash) return false;
      const actual = await ModelStore.sha256File(path);
      if (actual !== f.sha256) {
        Log.w(ModelStore.TAG, `${f.name} 的 sha256 不符,删掉重下`);
        ModelStore.unlink(path);
        return false;
      }
      needWrite = true;
    }
    if (needWrite) this.writeMarker();
    return true;
  }

  /**
   * 标记文件(`.verified.txt`)。**它是"这份文件已经按 sha 验过"的凭据,不是模型的一部分** ——
   * 有它就能跳过每次 1~2 s 的整份读盘,没了也只是重算一次。
   *
   * 格式一行一个文件:`名字|字节数|mtime|sha256`。不用 JSON:这里只有三个字段,
   * 而 ArkTS 侧解析 `JSON.parse` 出来的 `Object` 要逐个断言类型,得不偿失。
   */
  private readMarker(): Record<string, string> | null {
    try {
      const text = fs.readTextSync(this.pathOf(ModelStore.MARKER));
      const out: Record<string, string> = {};
      const lines = text.split('\n');
      for (let i = 0; i < lines.length; i++) {
        const parts = lines[i].split('|');
        if (parts.length === 4) out[parts[0]] = `${parts[1]}|${parts[2]}|${parts[3]}`;
      }
      return out;
    } catch (e) {
      return null;
    }
  }

  private writeMarker(): void {
    try {
      const files = this.model.files;
      let text = '';
      for (let i = 0; i < files.length; i++) {
        const f = files[i];
        const st = fs.statSync(this.pathOf(f.name));
        text += `${f.name}|${f.bytes}|${st.mtime}|${f.sha256}\n`;
      }
      const out = fs.openSync(this.pathOf(ModelStore.MARKER),
        fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(out.fd, text);
      } finally {
        fs.closeSync(out);
      }
    } catch (e) {
      Log.w(ModelStore.TAG, `标记写失败(只影响下次要重算 sha):${(e as Error).message}`);
    }
  }

  // ── 下载 ──

  private async downloadAll(onProgress: (done: number, total: number) => void): Promise<ModelEnsure> {
    // 落点目录不存在时先建:语音模型那一份之所以一直没事,是 1.1.1 从 rawfile 拷贝时
    // 顺手建过 `sensevoice/`;翻译模型是 1.1.7 全新目录,首次下载会卡在 `.part` 的
    // `openSync` 上(No such file or directory)。与 Android 侧 `parentFile?.mkdirs()`
    // 同一个位置、同一条口径。
    if (!fs.accessSync(this.dir)) fs.mkdirSync(this.dir);
    const total = this.model.totalBytes();
    onProgress(0, total);
    let base = 0;
    const files = this.model.files;
    for (let i = 0; i < files.length; i++) {
      const f = files[i];
      const dest = this.pathOf(f.name);
      // 已经对的那一份不重下(多文件时只补缺的那个)
      if (await this.fileOk(f, dest)) {
        base += f.bytes;
        onProgress(base, total);
        continue;
      }
      const ok = await this.fetchWithRetry(f, dest, (got: number) => onProgress(base + got, total));
      if (!ok) return ModelEnsure.Failed;
      base += f.bytes;
      onProgress(base, total);
    }
    this.writeMarker();
    Log.i(ModelStore.TAG, `模型就绪 ${Math.round(total / 1024 / 1024)} MB`);
    return ModelEnsure.Ready;
  }

  private async fileOk(f: AssetFile, dest: string): Promise<boolean> {
    try {
      if (fs.statSync(dest).size !== f.bytes) return false;
    } catch (e) {
      return false;
    }
    return (await ModelStore.sha256File(dest)) === f.sha256;
  }

  /**
   * 一个文件,最多 3 次;每次失败后 1s / 3s 再试,**换下一个源也算一次尝试**
   * (主路镜像挂了就自动落到 GitHub)。
   */
  private async fetchWithRetry(f: AssetFile, dest: string,
    onProgress: (got: number) => void): Promise<boolean> {
    const part = `${dest}${ModelStore.PART_SUFFIX}`;
    for (let attempt = 0; attempt < ModelStore.MAX_ATTEMPTS; attempt++) {
      if (this.cancelled) return false;
      const url = this.model.url(attempt, f.name);
      try {
        const done = await this.fetchOnce(url, f, part, onProgress);
        if (done > 0) {
          // 大小 + sha 全对才转正
          if (await ModelStore.sha256File(part) === f.sha256) {
            ModelStore.unlink(dest);
            await fs.rename(part, dest);
            return true;
          }
          Log.w(ModelStore.TAG, `${f.name} 校验未过(第 ${attempt + 1} 次)url=${url}`);
        } else {
          Log.w(ModelStore.TAG, `${f.name} 下载未完成(第 ${attempt + 1} 次)url=${url}`);
        }
      } catch (e) {
        if (this.cancelled) {
          // 用户取消/切集:`.part` 留着,下次接着下
          return false;
        }
        Log.w(ModelStore.TAG, `${f.name} 第 ${attempt + 1} 次异常:${(e as Error).message}`);
      }
      // 校验失败说明这份 .part 不可信 —— 删掉重来,不在坏数据上续传
      ModelStore.unlink(part);
      if (attempt < ModelStore.MAX_ATTEMPTS - 1) {
        await ModelStore.sleep(ModelStore.BACKOFF[attempt]);
      }
    }
    return false;
  }

  /**
   * 单次 HTTP。支持 `Range` 续传:
   * - 回 **206** → 从 `.part` 末尾接着写;
   * - 回 **200**(服务端不支持 Range)→ 删掉 `.part` 重来一次;
   * - 回 **416**(`.part` 比远端还长)→ 删掉,下次从 0 开始。
   *
   * @returns 落地字节数(0 = 没成)
   */
  private async fetchOnce(url: string, f: AssetFile, part: string,
    onProgress: (got: number) => void): Promise<number> {
    let have = 0;
    try {
      have = fs.statSync(part).size;
    } catch (e) {
      have = 0;
    }
    if (have > f.bytes) {
      ModelStore.unlink(part);
      have = 0;
    }

    const req = http.createHttp();
    this.req = req;
    let file: fs.File | null = null;
    let written = have;
    let writeFailed = '';
    try {
      // 先建/打开 `.part`。**不带 TRUNC**:续传时要从末尾接着写
      file = fs.openSync(part, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE);
      const fd = file.fd;
      const startAt = have;
      // 分片写要**串行**:`dataReceive` 的到达可能快过写盘,并发写同一个 fd 会错序
      let chain: Promise<void> = Promise.resolve();
      let lastEmit = 0;
      let lastMark = startAt;
      const header: Record<string, string> = { 'User-Agent': ModelStore.UA };
      if (startAt > 0) header['Range'] = `bytes=${startAt}-`;

      req.on('dataReceive', (chunk: ArrayBuffer) => {
        chain = chain.then((): Promise<void> => {
          if (writeFailed.length > 0) return Promise.resolve();
          const at = written;
          return fs.write(fd, chunk, { offset: at, length: chunk.byteLength })
            .then((n: number) => {
              written += n;
              const now = Date.now();
              // 每 200 ms 或每 4 MB 一次 —— 逐块回调会让界面每秒重组几十次
              if (now - lastEmit >= ModelStore.PROGRESS_MS
                || written - lastMark >= ModelStore.PROGRESS_BYTES) {
                lastEmit = now;
                lastMark = written;
                onProgress(written);
              }
            })
            .catch((err: Error) => {
              writeFailed = err.message;
            });
        });
      });

      const code = await req.requestInStream(url, {
        method: http.RequestMethod.GET,
        header: header,
        connectTimeout: 15000,
        readTimeout: 120000
      });
      await chain;
      fs.closeSync(file);
      file = null;

      if (code === 416) {
        Log.w(ModelStore.TAG, `${f.name} 服务端拒绝续传(416),删掉 .part 重来`);
        ModelStore.unlink(part);
        return 0;
      }
      if (code === 200 && startAt > 0) {
        // 服务端忽略了 Range:这份 .part 的前半段不可信,删掉从头下(只重试这一次)
        Log.i(ModelStore.TAG, `${f.name} 服务端不支持续传,从头下载`);
        ModelStore.unlink(part);
        return await this.fetchOnce(url, f, part, onProgress);
      }
      if (code !== 200 && code !== 206) {
        Log.w(ModelStore.TAG, `${f.name} HTTP ${code}`);
        return 0;
      }
      if (writeFailed.length > 0 || written === 0) {
        Log.w(ModelStore.TAG, `${f.name} 写入失败 ${writeFailed} 落地=${written}B`);
        return 0;
      }
      // 服务端返回 200 时我们是从 0 开始写的,但文件里可能还留着上一次更长的尾巴 ——
      // 截到实际写入长度,否则大小对不上(sha 也就永远不对)
      try {
        fs.truncateSync(part, written);
      } catch (e) {
        Log.w(ModelStore.TAG, `截断 .part 失败:${(e as Error).message}`);
      }
      onProgress(written);
      return written;
    } catch (e) {
      if (file !== null) {
        try {
          fs.closeSync(file);
        } catch (e2) {
          // 忽略
        }
      }
      throw e as Error;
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

  // ── 工具 ──

  /**
   * 文件的 sha256。**分块 await**,不一次读进内存 —— 228 MB 的 ArrayBuffer 在手机上
   * 就是一次 OOM 边缘的分配,而同步算一遍会把 UI 线程冻上一两秒。
   */
  static async sha256File(path: string): Promise<string> {
    const md = cryptoFramework.createMd('SHA256');
    const f = fs.openSync(path, fs.OpenMode.READ_ONLY);
    try {
      const size = fs.statSync(path).size;
      const buf = new ArrayBuffer(1 << 20);
      let pos = 0;
      while (pos < size) {
        const len = Math.min(buf.byteLength, size - pos);
        const n = fs.readSync(f.fd, buf, { offset: pos, length: len });
        if (n <= 0) break;
        await md.update({ data: new Uint8Array(buf.slice(0, n)) } as cryptoFramework.DataBlob);
        pos += n;
      }
    } finally {
      fs.closeSync(f);
    }
    const digest = await md.digest();
    return ModelStore.hex(digest.data);
  }

  private static hex(bytes: Uint8Array): string {
    let out = '';
    for (let i = 0; i < bytes.length; i++) {
      const b = bytes[i].toString(16);
      out += b.length === 1 ? `0${b}` : b;
    }
    return out;
  }

  private static unlink(path: string): void {
    try {
      fs.unlinkSync(path);
    } catch (e) {
      // 不在就算了
    }
  }

  private static sleep(ms: number): Promise<void> {
    return new Promise<void>((resolve: () => void) => {
      setTimeout(() => resolve(), ms);
    });
  }
}
