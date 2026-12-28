import { Episode } from '../model/Models';
import { EpisodeNote } from '../store/NoteStore';
import { StampMonth } from '../util/StampMonth';
import { Scheme, TypeScale, Metrics, withAlpha } from '../theme/Theme';
import { L } from '../util/L';
import { appVersionName } from '../util/AppInfo';
import { Stamp, StampStore } from '../store/StampStore';
import { AppContainer } from '../AppContainer';
import { TopBar, EmptyHint, Glyph, GlyphImage, Sym } from './Widgets';
import { builderToPng, saveToGallery } from './MomentCard';
import { Files } from '../util/Files';
import { Log } from '../util/Logger';
import type common from '@ohos.app.ability.common';

/// 听觉足迹:把所有听觉印记以水墨印章网格呈现。
/// 对应 Android `StampsScreen.kt` / macOS `FootprintView.swift`。
@Component
export struct FootprintPage {
  @Prop scheme: Scheme;
  @Prop fontScale: number;
  /// 印记会在播放页被增删,须被观察(同 H27)
  @ObjectLink stamps: StampStore;
  onBack: () => void = () => {};

  @State hint: string = '';
  private app: AppContainer = AppContainer.get();

  @State monthly: boolean = false;
  @State month: string = '';
  @State selected: number = 0;
  private book: StampMonth = new StampMonth([]);

  private selectMonth(key: string): void {
    this.month = key;
    this.selected = this.book.lastDay(key);
    this.hint = '';
  }

  private known(id: string): Episode | null {
    const current = this.app.player.current;
    if (current && current.id === id) return current;
    for (const n of this.app.notes.notes) if (n.episode.id === id) return n.episode;
    for (const h of this.app.history.history) if (h.episode.id === id) return h.episode;
    for (const e of this.app.favorites.favorites) if (e.id === id) return e;
    for (const d of this.app.downloads.downloads) if (d.episode.id === id) return d.episode;
    for (const e of this.app.inbox.episodes) if (e.id === id) return e;
    return null;
  }

  @Builder
  monthGrid(exporting: boolean) {
    Column({ space: 8 }) {
      Text(this.month).fontWeight(FontWeight.Medium).fontSize(20).fontColor(this.scheme.onBackground)
      Row() {
        ForEach(L.s('stamp_days').split(''), (label: string) => {
          Text(label).layoutWeight(1).textAlign(TextAlign.Center).fontColor(this.scheme.onSurfaceVariant)
        }, (label: string, i: number) => i.toString())
      }.width('100%')
      Grid() {
        ForEach(this.book.days(this.month), (n: number) => {
          GridItem() {
            Column({ space: 3 }) {
              Text(n === 0 ? '' : n.toString()).fontSize(12).fontColor(this.scheme.onSurfaceVariant)
              Text(this.book.marker(this.month, n)).fontSize(15).fontColor(this.scheme.primary)
            }.width('100%').height(50).borderRadius(9)
            .backgroundColor(!exporting && n === this.selected ? withAlpha(this.scheme.primary, 0.13) : Color.Transparent)
            .onClick(() => {
              if (!exporting && n > 0 && this.book.items(this.month, n).length > 0) this.selected = n;
            })
          }
        }, (n: number, i: number) => this.month + '/' + i.toString())
      }.columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr')
      .height(Math.ceil(this.book.days(this.month).length / 7) * 50).width('100%')
    }.width('100%')
  }

  @Builder
  monthPage() {
    Scroll() {
      Column({ space: 12 }) {
        Scroll() {
          Row({ space: 8 }) {
            ForEach(this.book.months, (k: string) => {
              Button(k.length > 0 ? k : L.s('stamp_unknown'))
                .backgroundColor(k === this.month ? this.scheme.primary : this.scheme.surface)
                .fontColor(k === this.month ? this.scheme.onPrimary : this.scheme.onSurfaceVariant)
                .onClick(() => this.selectMonth(k))
            }, (k: string) => k)
          }
        }.scrollable(ScrollDirection.Horizontal).width('100%')
        if (this.month.length > 0) { this.monthGrid(false) }
        ForEach(this.book.items(this.month, this.selected), (s: Stamp) => {
          Column({ space: 8 }) {
            Divider()
            Text(s.seal + '  ' + s.title).fontColor(this.scheme.onBackground).fontWeight(FontWeight.Medium)
            Text(s.podcastTitle).fontColor(this.scheme.onSurfaceVariant)
            ForEach(this.app.notes.notes.filter((n: EpisodeNote) => n.episode.id === s.episodeId), (note: EpisodeNote) => {
              Text(note.text).fontColor(this.scheme.onBackground)
            }, (note: EpisodeNote) => note.noteId)
            if (this.known(s.episodeId) !== null) {
              Button(L.s('stamp_play')).onClick(() => {
                const ep = this.known(s.episodeId);
                if (ep && (this.app.player.current?.id !== s.episodeId || !this.app.player.isPlaying)) {
                  this.app.player.playOrToggle(ep, [ep]);
                }
              })
            } else {
              Text(L.s('stamp_local_missing')).fontColor(this.scheme.onSurfaceVariant).fontSize(12)
            }
          }.width('100%').alignItems(HorizontalAlign.Start)
        }, (s: Stamp) => s.episodeId)
      }.width('100%').padding(Metrics.pagePadding)
    }.width('100%').layoutWeight(1).align(Alignment.Top)
  }

  @Builder
  monthPoster() {
    Column() {
      this.monthGrid(true)
    }.width(380).padding(16).backgroundColor(this.scheme.background)
  }

  build() {
    Column() {
      // 页头右侧两个动作,与 Android StampsScreen 一致:保存到相册(Download)、分享(Share)。
      // 仅有印记时才出现。原先鸿蒙这页没有任何导出入口 —— 海报功能等于没有出口。
      Row() {
        TopBar({
          scheme: this.scheme, fontScale: this.fontScale,
          title: L.s('footprint_title'), onBack: () => this.onBack()
        })
          .layoutWeight(1)
        if (this.stamps.stamps.length > 0 && (!this.monthly || this.month.length > 0)) {
          Row() {
            Glyph({ symbol: Sym.download, dim: 21, color: this.scheme.onSurfaceVariant })
          }
          .width(40).height(40).justifyContent(FlexAlign.Center)
          .accessibilityText(L.s(this.monthly ? 'stamp_month_export' : 'footprint_save'))
          .onClick(() => { this.savePoster(); })
          Row() {
            Glyph({ symbol: Sym.share, dim: 21, color: this.scheme.primary })
          }
          .width(40).height(40).justifyContent(FlexAlign.Center)
          .accessibilityText(L.s('footprint_share'))
          .onClick(() => { this.sharePoster(); })
        }
      }
      .width('100%')
      .padding({ right: 8 })
      .alignItems(VerticalAlign.Center)

      if (this.hint.length > 0) {
        Text(this.hint)
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.scheme.primary)
          .padding({ left: Metrics.pagePadding, bottom: 6 })
      }
      if (this.stamps.stamps.length > 0) {
        Button(L.s(this.monthly ? 'stamp_grid' : 'stamp_month')).onClick(() => {
          this.book = new StampMonth(this.stamps.stamps);
          this.selectMonth(this.book.months[0] ?? '');
          this.monthly = !this.monthly;
        })
      }
      if (this.stamps.stamps.length === 0) {
        EmptyHint({
          scheme: this.scheme, fontScale: this.fontScale,
          text: L.s('footprint_empty')
        })
          .layoutWeight(1)
      } else if (this.monthly) {
        this.monthPage()
      } else {
        Scroll() {
          Grid() {
            ForEach(this.stamps.stamps, (s: Stamp) => {
              GridItem() {
                this.chip(s)
              }
            }, (s: Stamp) => s.episodeId)
          }
          .columnsTemplate('1fr 1fr 1fr')
          .columnsGap(12)
          .rowsGap(12)
          .padding(Metrics.pagePadding)
          .height(Math.ceil(this.stamps.stamps.length / 3) * 180 + 20)
        }
        .scrollBar(BarState.Off)
        .layoutWeight(1)
        .align(Alignment.Top)
      }
    }
    .width('100%')
    .height('100%')
  }

  /// 海报:标题 + 全部印章三列网格。**离屏**渲染成整张图(网格可滚动,按 id 截屏只能拿到一屏)。
  @Builder
  poster() {
    Column({ space: 14 }) {
      Text(L.s('footprint_title'))
        .fontSize(TypeScale.titleLarge)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme.onBackground)
      Grid() {
        ForEach(this.stamps.stamps, (s: Stamp) => {
          GridItem() {
            this.chip(s)
          }
        }, (s: Stamp) => s.episodeId)
      }
      .columnsTemplate('1fr 1fr 1fr')
      .columnsGap(12)
      .rowsGap(12)
      .width(340)
      .height(Math.ceil(this.stamps.stamps.length / 3) * 150)
      Text(L.f('about_line', appVersionName()))
        .fontSize(TypeScale.caption)
        .fontColor(this.scheme.onSurfaceVariant)
    }
    .padding(20)
    .width(380)
    .backgroundColor(this.scheme.background)
    .alignItems(HorizontalAlign.Center)
  }

  private async makePoster(): Promise<string | null> {
    const ui = this.getUIContext();
    const ctx = ui.getHostContext() as common.UIAbilityContext;
    if (this.monthly) return await builderToPng(ui, ctx, () => { this.monthPoster() }, 'reverb-month.png');
    return await builderToPng(ui, ctx, () => { this.poster() }, 'reverb-footprint.png');
  }

  private async savePoster(): Promise<void> {
    const png = await this.makePoster();
    if (png === null) {
      this.hint = L.s('moment_failed');
      return;
    }
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const ok = await saveToGallery(ctx, png);
    this.hint = ok ? L.s('moment_saved') : L.s('moment_saved_partial');
    Log.i('Footprint', this.hint);
  }

  private async sharePoster(): Promise<void> {
    const png = await this.makePoster();
    if (png === null) {
      this.hint = L.s('moment_failed');
      return;
    }
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    await Files.shareImage(ctx, L.s('footprint_share'), png);
  }

  @Builder
  chip(s: Stamp) {
    Column({ space: 6 }) {
      // 水墨印章:圆角方块 + 大号印字
      Stack() {
        Row()
          .width('100%').aspectRatio(1)
          .backgroundColor(withAlpha(this.scheme.primary, 0.14))
          .borderRadius(14)
        Text(s.seal)
          .fontSize(TypeScale.displaySmall * this.fontScale)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme.primary)
      }
      .width('100%').aspectRatio(1)

      Text(s.title)
        .fontSize(TypeScale.caption * this.fontScale)
        .fontColor(this.scheme.onBackground)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .textAlign(TextAlign.Center)
        .width('100%')
    }
    .width('100%')
  }
}
