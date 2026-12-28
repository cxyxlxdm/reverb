/** 悬浮栏和播放条共用外距，窄屏优先保留 304vp 可用宽度。 */
export function navMargin(width: number): number {
  if (width <= 0) return 12;
  return Math.max(0, Math.min(12, Math.floor((width - 304) / 2)));
}

/** 给 24vp 图标、2vp 间隔及上下留白预留空间。 */
export function navHeight(textHeight: number): number {
  return Math.max(56, Math.ceil(textHeight) + 38);
}
