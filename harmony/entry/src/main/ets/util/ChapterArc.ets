export class ChapterProgress {
  index: number;
  fraction: number;
  remaining: number;
  constructor(index: number, fraction: number, remaining: number) {
    this.index = index;
    this.fraction = fraction;
    this.remaining = remaining;
  }

  static at(ms: number, duration: number, starts: number[]): ChapterProgress | null {
    if (!Number.isFinite(ms) || ms < 0 || !starts.length) return null;
    let index = -1;
    for (let i = 0; i < starts.length; i++) {
      const n = starts[i];
      if (!Number.isFinite(n) || n < 0 || (i > 0 && n <= starts[i-1]) || (duration > 0 && n >= duration)) return null;
      if (n <= ms) index = i;
    }
    if (index < 0) return null;
    const end = index + 1 < starts.length ? starts[index + 1] : duration;
    if (!Number.isFinite(end) || end <= ms) return null;
    return new ChapterProgress(index, (ms - starts[index]) / (end - starts[index]), end - ms);
  }
}
