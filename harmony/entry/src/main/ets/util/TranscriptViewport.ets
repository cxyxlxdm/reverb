/// 专注模式只改变阅读区高度。展开时列表接近末尾可能被系统上移，未手动翻页时要保留原位置。
export class TranscriptViewport {
  private original: number = -1;
  private pending: number = -1;

  resize(focused: boolean, offset: number): void {
    const y = Math.max(0, offset);
    if (focused) this.original = y;
    this.pending = !focused && this.original >= 0 ? this.original : y;
    if (!focused) this.original = -1;
  }

  moved(): void {
    this.original = -1;
    this.pending = -1;
  }

  consume(): number {
    const y = this.pending;
    this.pending = -1;
    return y;
  }
}
