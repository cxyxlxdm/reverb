import { QrCode, QrMatrix } from '../util/QrCode';
import { Log } from '../util/Logger';

/**
 * 把扫码登录 URL 画成二维码(纯 Canvas,不接三方 SDK)。
 *
 * 静区留 4 格 —— 少了静区扫码器认不出。`@Prop url` 变化会重算矩阵并重画;
 * 用 `onAreaChange` 拿真实边长(首帧拿不到,构造时给的 0 会画出空图)。
 */
@Component
export struct QrCanvas {
  @Prop url: string = '';
  @Prop dim: number = 220;
  @State side: number = 0;
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  aboutToAppear(): void {
    this.redraw();
  }

  private redraw(): void {
    const n = Number(this.side);
    if (n <= 0 || this.url.length === 0) return;
    let m: QrMatrix | null = null;
    try {
      m = QrCode.encode(this.url);
    } catch (e) {
      Log.w('QrCanvas', 'QR encode failed');
      return;
    }
    if (m === null) return;
    const quiet = 4;
    const total = m.size + quiet * 2;
    const cell = n / total;
    const ctx = this.ctx;
    ctx.clearRect(0, 0, n, n);
    ctx.fillStyle = '#FFFFFF';
    ctx.fillRect(0, 0, n, n);
    ctx.fillStyle = '#000000';
    // 逐格填方块而不是画点:缩放到 220vp 时一格约 5vp,没有锯齿问题。
    for (let y = 0; y < m.size; y++) {
      for (let x = 0; x < m.size; x++) {
        if (m.at(x, y)) {
          ctx.fillRect((x + quiet) * cell, (y + quiet) * cell, cell + 0.5, cell + 0.5);
        }
      }
    }
  }

  build() {
    Canvas(this.ctx)
      .width(this.dim)
      .height(this.dim)
      .backgroundColor(Color.White)
      .onAreaChange((_o: Area, n: Area) => {
        const next = Number(n.width);
        if (next > 0 && Math.abs(next - this.side) > 0.5) {
          this.side = next;
          this.redraw();
        }
      })
  }
}
