/** 预览框与进度条使用同一坐标系。靠边后时间仍完整可见。 */
export function seekPreviewX(width: number, bubbleWidth: number, position: number, duration: number): number {
  const range = Math.max(0, width - bubbleWidth);
  const fraction = duration > 0 ? Math.max(0, Math.min(1, position / duration)) : 0;
  return Math.min(range, Math.max(0, width * fraction - bubbleWidth / 2));
}
