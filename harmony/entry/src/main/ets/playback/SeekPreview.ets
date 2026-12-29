/** 预览框与进度条使用同一坐标系。靠边后时间仍完整可见。 */
export function seekPreviewX(width: number, bubbleWidth: number, position: number, duration: number): number {
  const range = Math.max(0, width - bubbleWidth);
  const fraction = duration > 0 ? Math.max(0, Math.min(1, position / duration)) : 0;
  return Math.min(range, Math.max(0, width * fraction - bubbleWidth / 2));
}

// 仅用于加载期显示，正式播放进度和历史仍以 AVPlayer 为准。临近片尾的普通续播从头开始。
export function pendingPreviewMs(start: number, duration: number, explicit: boolean): number {
  if (start <= 0) return -1;
  if (explicit) return duration <= 0 || start < duration - 2000 ? start : -1;
  return start > 3000 && (duration <= 0 || start < duration - 10000) ? start : -1;
}
