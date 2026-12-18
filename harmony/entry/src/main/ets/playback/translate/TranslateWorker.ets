import worker from '@ohos.worker';
import type { ThreadWorkerGlobalScope, MessageEvents } from '@ohos.worker';
import native from 'libreverb_translate.so';
import { Log } from '../../util/Logger';

/**
 * **Worker 子线程**里的端侧翻译循环。
 *
 * 为什么必须是子线程:`reverb_translator_translate` 是同步阻塞的 native 调用
 * (一次 5~15 词的句子在真机上几十到几百毫秒),放在 UI 线程上每句都会掉帧;
 * 整集上千句更是不可能在 UI 线程跑。ArkTS 没有协程,`await` 只让出等待、不让出 CPU,
 * 所以与 `asr/AsrWorker` 同一手法:常驻 Worker + 一条长驻线程。
 *
 * 与宿主的消息协议(见 `playback/translate/OpusMtEngine`):
 *   宿主 → 此: { cmd:'translate', jobId, encoder, decoder, tokenizer, prefix, text, maxTokens }
 *   此 → 宿主: { cmd:'result', jobId, ok, text, message }
 *
 * 同一时刻只常驻一个方向的模型句柄(每方向 int8 权重约 246 MB);宿主切方向时把新的
 * 路径发过来,这里先 `close` 旧的再 `open` 新的。参数里只放路径与字符串,不放对象。
 */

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

const port: ThreadWorkerGlobalScope = worker.workerPort;
const TAG: string = 'Translate';

let handle: number = 0;
/// 当前已加载模型的路径组合(用于判断能否复用句柄)
let loadedKey: string = '';

function closeHandle(): void {
  if (handle !== 0) {
    try {
      native.close(handle);
    } catch (e) {
      Log.w(TAG, `关闭翻译句柄失败:${(e as Error).message}`);
    }
    handle = 0;
    loadedKey = '';
  }
}

function ensureHandle(cmd: TranslateCommand): boolean {
  const key = `${cmd.encoder}|${cmd.decoder}|${cmd.tokenizer}|${cmd.prefix}`;
  if (handle !== 0 && loadedKey === key) return true;
  closeHandle();
  try {
    handle = native.open(cmd.encoder, cmd.decoder, cmd.tokenizer, cmd.prefix, 4);
  } catch (e) {
    Log.e(TAG, `加载翻译模型失败:${(e as Error).message}`);
    handle = 0;
  }
  if (handle === 0) {
    let why = '';
    try {
      why = native.lastError();
    } catch (e) {
      why = (e as Error).message;
    }
    Log.e(TAG, `翻译模型加载失败:${why}`);
    return false;
  }
  loadedKey = key;
  Log.i(TAG, `翻译模型已加载 prefix=${cmd.prefix}`);
  return true;
}

function reply(jobId: number, ok: boolean, text: string, message: string): void {
  port.postMessage({
    cmd: 'result', jobId: jobId, ok: ok, text: text, message: message
  } as TranslateReply);
}

port.onmessage = (e: MessageEvents): void => {
  const msg = e.data as TranslateCommand;
  if (msg.cmd !== 'translate') return;
  const t0 = Date.now();
  if (!ensureHandle(msg)) {
    let why = '';
    try {
      why = native.lastError();
    } catch (err) {
      why = (err as Error).message;
    }
    reply(msg.jobId, false, '', why.length > 0 ? why : '模型加载失败');
    return;
  }
  try {
    const out: string | null = native.translate(handle, msg.text, msg.maxTokens) as string | null;
    if (out === null || out.length === 0) {
      let why = '';
      try {
        why = native.lastError();
      } catch (err) {
        why = (err as Error).message;
      }
      reply(msg.jobId, false, '', why.length > 0 ? why : '翻译失败');
      return;
    }
    const ms = Date.now() - t0;
    if (ms > 500) Log.i(TAG, `单句翻译耗时 ${ms}ms 长度=${msg.text.length}`);
    reply(msg.jobId, true, out.trim(), '');
  } catch (err) {
    reply(msg.jobId, false, '', (err as Error).message);
  }
};
