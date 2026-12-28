export class ReplayWindow {
  start: number = 0;
  end: number = 0;
}

export function replayWindow(ms: number, seconds: number): ReplayWindow | null {
  const duration = seconds > 0 ? seconds * 1000 : Number.MAX_SAFE_INTEGER;
  if (!Number.isFinite(ms) || ms < 0 || ms > duration || ms > Number.MAX_SAFE_INTEGER - 20000) return null;
  const window = new ReplayWindow();
  window.start = Math.max(0, ms - 10000);
  window.end = Math.min(duration, ms + 20000);
  return window;
}

export function toggleReplay(ids: string[], id: string): string[] {
  return ids.includes(id) ? ids.filter((other: string) => other !== id) : ids.concat([id]);
}
