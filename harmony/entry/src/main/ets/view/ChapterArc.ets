import { Chapter } from '../model/Models';
import { ChapterProgress } from '../util/ChapterArc';
import { PlaybackClock } from '../playback/PlaybackClock';
import { formatTime } from './Components';
import { L } from '../util/L';

@Component
export struct ChapterArc {
  @Prop rows: Chapter[];
  @Prop duration: number;
  @Prop color: string;
  clock: PlaybackClock | null = null;
  @State badge: string = '';
  @State title: string = '';
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private timer: number = -1;
  private last: number = -1;
  private shownUntil: number = 0;

  aboutToDisappear(): void {
    if (this.timer >= 0) clearInterval(this.timer);
    this.timer = -1;
  }

  private refresh(): void {
    const progress = ChapterProgress.at(this.clock?.positionMs ?? 0, this.duration, this.rows.map((c: Chapter) => c.startMs));
    const ctx = this.ctx;
    ctx.clearRect(0, 0, 252, 252);
    if (!progress) {
      this.badge = '';
      this.last = -1;
      return;
    }
    if (this.last !== progress.index) {
      this.last = progress.index;
      this.shownUntil = Date.now() + 2400;
    }
    this.title = Date.now() < this.shownUntil ? this.rows[progress.index].title : '';
    this.badge = (progress.index+1).toString() + '/' + this.rows.length.toString() + '  ' +
      L.s('arc_left') + ' ' + formatTime(Math.ceil(progress.remaining / 1000) * 1000);
    const length = 4 * (248 - 48) + 48 * Math.PI;
    ctx.beginPath();
    ctx.moveTo(126, 2);
    ctx.arcTo(250, 2, 250, 250, 24);
    ctx.arcTo(250, 250, 2, 250, 24);
    ctx.arcTo(2, 250, 2, 2, 24);
    ctx.arcTo(2, 2, 250, 2, 24);
    ctx.lineTo(126, 2);
    ctx.strokeStyle = this.color;
    ctx.lineWidth = 3;
    ctx.globalAlpha = 0.22;
    ctx.setLineDash([]);
    ctx.stroke();
    ctx.globalAlpha = 1;
    ctx.setLineDash([length * progress.fraction, length]);
    ctx.stroke();
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Canvas(this.ctx).width(252).height(252).onReady(() => {
        this.refresh();
        if (this.timer < 0) this.timer = setInterval(() => this.refresh(), 500);
      })
      if (this.badge.length > 0) {
        Column({ space: 2 }) {
          if (this.title.length > 0) {
            Text(this.title).fontSize(13).maxLines(1).fontColor(Color.White)
          }
          Text(this.badge).fontSize(12).fontColor(Color.White)
        }.padding(8).constraintSize({ maxWidth: 212 }).backgroundColor('#C8000000').borderRadius(10).margin({ bottom: 16 })
      }
    }.width(252).height(252).hitTestBehavior(HitTestMode.None)
  }
}
