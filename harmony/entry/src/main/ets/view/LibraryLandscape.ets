import { withAlpha } from '../theme/Theme';

/// 与 Android LibrarySummary 的 184 × 54 坐标共用造型。只在尺寸或明暗变化时重绘。
@Component
export struct LibraryLandscape {
  @Prop water: boolean = true;
  @Prop @Watch('draw') dark: boolean = false;
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));

  build() {
    Canvas(this.ctx).width('100%').height(48)
      .onReady(() => this.draw())
      .onAreaChange(() => this.draw())
      .hitTestBehavior(HitTestMode.None)
  }

  private draw(): void {
    const c = this.ctx;
    const w = c.width;
    const h = c.height;
    if (!w || !h) return;
    c.clearRect(0, 0, w, h);
    c.save();
    if (!this.water) {
      c.fillStyle = '#D69457';
      c.beginPath();
      c.arc(w * 0.77, h * 0.30, h * 0.155, 0, 2 * Math.PI);
      c.fill();
    }
    c.scale(w / 184, h / 54);
    if (this.water) {
      c.lineWidth = 0.9;
      for (let n = 0; n < 12; n++) {
        c.strokeStyle = withAlpha(this.dark ? '#89D4C5' : '#398E80', 0.45 - n * 0.019);
        c.beginPath();
        c.moveTo(-5, 32 + n * 2.6);
        c.quadraticCurveTo(28, 9 + n * 3.6, 66, 30 + n * 2.4);
        c.quadraticCurveTo(104, 51 + n * 1.2, 133, 26 + n * 2.6);
        c.quadraticCurveTo(162, 1 + n * 4, 195, 19 + n * 3.8);
        c.stroke();
      }
    } else {
      this.ridge(29, '#80CEB589', [24, 7, 51, 24, 78, 41, 91, 30, 116, 10, 132, 23, 152, 35, 184, 17]);
      this.ridge(22, '#8CB49C72', [22, 27, 44, 37, 66, 47, 99, 35, 119, 23, 143, 29, 167, 35, 184, 16]);
      this.ridge(36, '#73917751', [35, 22, 73, 41, 111, 60, 135, 40, 168, 26, 184, 31]);
    }
    c.restore();
  }

  private ridge(y: number, color: string, points: number[]): void {
    const c = this.ctx;
    c.beginPath();
    c.moveTo(0, y);
    for (let i = 0; i < points.length; i += 4) {
      c.quadraticCurveTo(points[i], points[i + 1], points[i + 2], points[i + 3]);
    }
    c.lineTo(184, 54);
    c.lineTo(0, 54);
    c.closePath();
    c.fillStyle = color;
    c.fill();
  }
}
