/** 比较真实剩余秒数，显示时再向上取整。0 表示不应入选。 */
export function minutesNeeded(durationMs: number, positionMs: number, rate: number, budget: number): number {
  if (rate <= 0 || !Number.isFinite(rate)) return 0;
  const seconds = Math.ceil((durationMs - Math.max(0, positionMs)) / (1000 * rate));
  return seconds > 0 && seconds <= budget * 60 ? Math.ceil(seconds / 60) : 0;
}
