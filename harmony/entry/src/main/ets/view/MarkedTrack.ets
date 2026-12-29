import { AudioMark, groupMarks, hitMark } from '../playback/AudioMarks';
import { Scheme, withAlpha } from '../theme/Theme';
import { L } from '../util/L';
import { formatTime } from './Components';

@Component
export struct MarkedTrack {
  @Prop scheme: Scheme;
  @Prop marks: AudioMark[];
  @Prop durationMs: number;
  @Prop positionMs: number;
  @Prop @Watch('reset') episodeId: string;
  onSeek: (ms: number) => void = () => {};
  @State trackWidth: number = 0;
  @State choices: AudioMark[] = [];
  @State showList: boolean = false;
  @State preview: number = -1;
  @State center: number = -1;
  private originX: number = 0;
  private originY: number = 0;
  private timer: number = -1;
  private moved: boolean = false;

  private reset(): void {
    this.cancelDrag();
    this.showList = false;
    this.choices = [];
  }

  aboutToDisappear(): void { this.reset(); }

  private cancelDrag(): void {
    clearTimeout(this.timer);
    this.center = -1;
    this.preview = -1;
    this.moved = false;
  }

  private hit(): AudioMark[] {
    const span = this.center < 0 ? this.durationMs : 60000;
    const w = this.center < 0 ? this.trackWidth : this.trackWidth * 2;
    return hitMark(groupMarks(this.marks, span, w), this.preview, span, w);
  }

  private touch(event: TouchEvent): void {
    if (this.trackWidth <= 0 || event.type === TouchType.Cancel || event.changedTouches.length === 0 ||
      event.touches.length > 1) {
      this.cancelDrag();
      return;
    }
    const point = event.changedTouches[0];
    if (event.type === TouchType.Down) {
      this.cancelDrag();
      this.originX = point.x;
      this.originY = point.y;
      this.preview = Math.max(0, Math.min(this.durationMs, Math.round(point.x * this.durationMs / this.trackWidth)));
      const near = this.hit();
      const anchor = near.length > 0 ? near[0].ms : this.preview;
      this.timer = setTimeout(() => {
        this.center = anchor;
        this.preview = anchor;
      }, 380);
      return;
    }
    if (this.preview < 0) return;
    if (point.y - this.originY > 42) {
      this.cancelDrag();
      return;
    }
    const dx = point.x - this.originX;
    if (Math.abs(dx) > 6) {
      clearTimeout(this.timer);
      this.moved = true;
    }
    const value = this.center < 0 ? point.x * this.durationMs / this.trackWidth : this.center + dx * 60000 / this.trackWidth;
    this.preview = Math.round(Math.max(0, Math.min(this.durationMs, value)));
    if (event.type !== TouchType.Up) return;
    const targets = this.hit();
    if (this.center < 0 && this.moved) this.onSeek(this.preview);
    else if (targets.length > 1) this.open(targets);
    else this.onSeek(targets.length > 0 ? targets[0].ms : this.preview);
    this.cancelDrag();
  }

  private open(items: AudioMark[]): void {
    this.choices = items;
    this.showList = true;
  }

  private hint(): string {
    const hit = this.hit();
    return hit.length > 0 ? formatTime(hit[0].ms) + '  ' + hit[0].title : formatTime(this.preview);
  }

  @Builder
  listSheet() {
    Column() {
      Text(L.s('mark_list')).fontSize(18).fontColor(this.scheme.onSurface).margin(14)
      List() {
        ForEach(this.choices, (item: AudioMark) => {
          ListItem() {
            Row({ space: 10 }) {
              Text(item.note ? '◆' : '┃').fontColor(this.scheme.primary)
                .accessibilityText(L.s(item.note ? 'mark_note' : 'mark_chapter'))
              Text(formatTime(item.ms)).fontColor(this.scheme.onSurface)
              Text(item.title).fontColor(this.scheme.onSurface).layoutWeight(1)
            }.width('100%').constraintSize({ minHeight: 48 }).padding(12)
            .onClick(() => { this.showList = false; this.onSeek(item.ms); })
          }
        }, (item: AudioMark, i: number) => i + ':' + item.ms + ':' + item.title)
      }.scrollBar(BarState.Off).layoutWeight(1)
    }.width('100%').height('100%')
  }

  @Builder
  line(low: number, high: number, width: number, value: number, fine: boolean) {
    Stack({ alignContent: Alignment.Start }) {
      Row().height(4).width('100%').backgroundColor(withAlpha(this.scheme.primary, 0.20))
      if (!fine) {
        Row().height(4).width(Math.max(0, Math.min(width, width * value / Math.max(1, high))))
          .backgroundColor(this.scheme.primary)
      }
      ForEach(groupMarks(this.marks.filter((item: AudioMark) => item.ms >= low && item.ms <= high),
        high - low, fine ? width * 2 : width), (group: AudioMark[]) => {
        Text(group.some((item: AudioMark) => item.note) ? (group.length > 1 ? '◇' : '◆') : '┃')
          .fontSize(13).fontColor(this.scheme.onSurface)
          .offset({ x: (group[0].ms - low) / Math.max(1, high - low) * Math.max(0, width - 12) })
      }, (group: AudioMark[]) => group[0].ms + ':' + group.length + ':' + low + ':' + high + ':' + width)
      Row().width(fine ? 2 : 14).height(fine ? 18 : 14).borderRadius(8)
        .offset({ x: Math.max(0, Math.min(1, (value - low) / Math.max(1, high - low))) * Math.max(0, width - (fine ? 2 : 14)) })
        .backgroundColor(this.scheme.primary)
    }.width('100%').height(fine ? 20 : 44)
  }

  build() {
    Row() {
      Stack() {
        this.line(0, this.durationMs, this.trackWidth, this.positionMs, false)
        if (this.preview >= 0) {
          Column({ space: 4 }) {
            Text(this.hint()).fontSize(14).fontColor(this.scheme.onSurface).maxLines(2)
            if (this.center >= 0) {
              this.line(Math.max(0, this.center - 30000), Math.min(this.durationMs, this.center + 30000),
                this.trackWidth - 20, this.preview, true)
              Row() {
                Text(formatTime(Math.max(0, this.center - 30000))).fontColor(this.scheme.onSurface).fontSize(12)
                Blank()
                Text(formatTime(Math.min(this.durationMs, this.center + 30000))).fontColor(this.scheme.onSurface).fontSize(12)
              }.width('100%')
              Text(L.s('mark_hint')).fontColor(this.scheme.onSurfaceVariant).fontSize(12)
            }
          }.padding(10).width('100%').backgroundColor(this.scheme.surfaceVariant).borderRadius(12)
          .position({ x: 0, y: this.center >= 0 ? -140 : -64 }).hitTestBehavior(HitTestMode.None)
        }
      }.layoutWeight(1).height(44).onAreaChange((_old: Area, area: Area) => { this.trackWidth = Number(area.width); })
      .onTouch((event: TouchEvent) => this.touch(event))
      .accessibilityText(formatTime(this.positionMs) + ' / ' + formatTime(this.durationMs))
      Button('☷').fontSize(20).fontColor(this.scheme.onSurface).width(44).height(44)
        .backgroundColor(Color.Transparent).accessibilityText(L.s('mark_list')).onClick(() => this.open(this.marks))
    }.width('100%')
    .bindSheet($$this.showList, this.listSheet(), { height: 420, backgroundColor: this.scheme.surface })
  }
}
