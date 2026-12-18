/**
 * native 翻译模块的类型声明。实现见 `../../reverb_translate.cpp`,
 * 推理核心在仓库根 `shared/native/translate/translate_engine.cpp`。
 */

/**
 * 打开一个方向的翻译模型(encoder + decoder + tokenizer)。
 * @param prefix 目标语言前缀(en→zh 用 `>>cmn_Hans<<`,zh→en 传空串)
 * @returns 句柄;**0 表示失败**(用 `lastError()` 取原因)
 */
export const open: (encoder: string, decoder: string, tokenizer: string, prefix: string, threads: number) => number;

/**
 * 翻译一句。**同步阻塞**(调用方放在 Worker 线程里)。
 * @returns 译文;失败返回 null
 */
export const translate: (handle: number, text: string, maxTokens: number) => string | null;

export const close: (handle: number) => void;

export const lastError: () => string;
