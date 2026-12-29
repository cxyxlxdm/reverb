import { isMusic } from '../net/Audius';
import { Scheme, TypeScale, Metrics, withAlpha } from '../theme/Theme';
import { L } from '../util/L';
import { Episode } from '../model/Models';
import { PlayerController } from '../playback/PlayerController';
import { TopBar, Artwork, Glyph, Sym } from './Widgets';
import { formatDurationSec, CHIPS_RESERVE_H, ConfirmDialog, ConfirmSpec } from './Components';

/// 待播(up next):点击单集直接跳播(摘出立即播),上移 / 下移 / 移除 / 清空。
/// 对应 Android `QueueScreen.kt`。队列语义由 PlayerController 持有(优先于上下文队列)。
///
/// 标题栏里那颗「清空」**只在独立页出现**:音阁里它是内嵌的一个分段,那颗动作由
/// 分段条右端去摆(`LibraryPage.barActions()`),与「历史」段同一个走法。
@Component
export struct QueuePage {
  @Prop scheme: Scheme;
  @Prop fontScale: number;
  @ObjectLink player: PlayerController;
  onBack: () => void = () => {};
  /// 封面点进去的频道页(与 `FeedPage` / `LibraryPage` 同一颗动作,由外壳 `Index.ets` 注入)。
  /// 待播这一列**只有跳转、没有多选** —— 队列本身就是一个待播集合,长按菜单里没有可批量收进去的目标。
  onOpenChannel: (feedUrl: string) => void = () => {};
  /// 待确认的「清空队列」(null = 没在确认)。那颗按钮只写这个数,动作在确认框里跑。
  @State pendingClear: ConfirmSpec | null = null;

  build() {
    // 确认框要连标题栏一起遮住,所以根是 Stack 而不是 Column(与 `LibraryPage` 同一形状)。
    Stack() {
      Column() {
        Row() {
          TopBar({
            scheme: this.scheme, fontScale: this.fontScale,
            title: L.s(isMusic(this.player.current) ? 'music_queue' : 'queue_title'), onBack: () => this.onBack()
          })
            .layoutWeight(1)
          if (!isMusic(this.player.current) && this.player.userQueue.length > 0) {
            Text(L.s('action_clear'))
              .fontSize(TypeScale.label * this.fontScale)
              .fontColor(this.scheme.primary)
              .padding({ right: Metrics.pagePadding })
              .onClick(() => {
                this.pendingClear = new ConfirmSpec(L.s('queue_title'), L.s('confirm_clear_queue'),
                  L.s('action_clear_confirm'), () => this.player.clearQueue());
              })
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        // 列表本体与音阁那个分段**共用一个组件**(下面是空态,也是一个组件里的两分支),
        // 免得两处各写一遍行的操作与 key 规则 —— 那两条坑(H145 的 idx-in-key)会各修一半。
        if (isMusic(this.player.current)) {
          List() {
            ForEach(this.player.musicQueue(), (song: Episode) => {
              ListItem() {
                Column({ space: 4 }) {
                  Text(song.title).maxLines(1)
                    .fontColor(this.player.current?.id === song.id ? this.scheme.primary : this.scheme.onBackground)
                  Text(song.podcastTitle).fontColor(this.scheme.onSurfaceVariant).fontSize(13).maxLines(1)
                }.alignItems(HorizontalAlign.Start).width('100%').padding(14)
                  .onClick(() => { this.player.playOrToggle(song, this.player.musicQueue(), 'music'); })
              }
            }, (song: Episode) => song.id)
          }.scrollBar(BarState.Off).width('100%').layoutWeight(1)
        } else {
          QueueBody({
            scheme: this.scheme, fontScale: this.fontScale, player: this.player,
            bottomPad: 0, chipReserve: false,
            showChannelJump: true, onOpenChannel: this.onOpenChannel
          })
            .layoutWeight(1)
        }
      }
      .width('100%')
      .height('100%')

      if (this.pendingClear !== null) {
        ConfirmDialog({
          scheme: this.scheme,
          fontScale: this.fontScale,
          spec: this.pendingClear,
          onDismiss: () => { this.pendingClear = null; }
        })
      }
    }
    .width('100%')
    .height('100%')
  }
}

/**
 * 待播列表主体(不含标题栏与那颗「清空」),供音阁「待播」段内嵌复用 ——
 * 与 Android 的 `QueueBody` 同一个形状。
 *
 * @param chipReserve 内嵌在玻璃分段条下面时要顶出一行占位(独立页不需要)。
 *   与音阁其余分段同一走法:那几段用 `List` 的首个占位 `ListItem`,因为分段条是悬浮的。
 */
@Component
export struct QueueBody {
  @Prop scheme: Scheme;
  @Prop fontScale: number;
  @Prop bottomPad: number = 0;
  @Prop chipReserve: boolean = false;
  /**
   * 封面是否单独可点进频道页。默认关,与 `EpisodeListItem.showChannelJump` 同一条口径
   * (漏传退回"整行只跳播",而不是画出一颗看着能点的假封面)。
   */
  @Prop showChannelJump: boolean = false;
  /// 动作走闭包、不走值:V1 里无装饰器的成员变量只在建组件时赋值一次(见 H29/H145)。
  onOpenChannel: (feedUrl: string) => void = () => {};
  @ObjectLink player: PlayerController;
  /// 双击底部「音阁」时外壳递增这个数。内嵌在音阁时由 `LibraryPage` 透传过来;
  /// 独立页(`QueuePage`)不传,默认 0,@Watch 不会触发。
  @Prop @Watch('onScrollTopToken') scrollTopToken: number = 0;
  private scroller: Scroller = new Scroller();

  /// 回顶。⚠️ 只回顶部、不碰选中/确认框状态:双击 tab 是"我滑远了"的诉求,
  /// 不是"我要清空队列"的前奏。
  onScrollTopToken(): void {
    this.scroller.scrollEdge(Edge.Top);
  }

  @Builder
  heading(label: string) {
    Text(label).fontSize(14 * this.fontScale).fontColor(this.scheme.primary)
      .fontWeight(FontWeight.Medium).width('100%')
      .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 20, bottom: 8 })
  }

  @Builder
  title(label: string) {
    Text(label).fontSize(16 * this.fontScale).fontColor(this.scheme.onBackground)
      .width('100%').padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, bottom: 8 })
  }

  build() {
    List({ scroller: this.scroller }) {
      if (this.chipReserve) {
        ListItem() { Row().width('100%').height(CHIPS_RESERVE_H) }
      }
      if (this.player.current !== null) {
        ListItem() {
          Column() {
            this.heading(L.s('queue_now'))
            this.title(this.player.current?.title ?? '')
            if (this.player.canPreviewContinuation()) {
              Row() {
                Text(L.s('queue_stop_end')).fontSize(15 * this.fontScale)
                  .fontColor(this.scheme.onBackground).layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: this.player.sleepEndOfEpisode })
                  .selectedColor(this.scheme.primary).accessibilityText(L.s('queue_stop_end'))
                  .onChange((on: boolean) => {
                    if (on) this.player.setSleepEndOfEpisode();
                    else this.player.cancelSleep();
                  })
              }.padding({ left: Metrics.pagePadding, right: Metrics.pagePadding })
            }
          }
        }
      }
      ListItem() {
        Column() {
          this.heading(L.s('queue_manual') + ' · ' + this.player.userQueue.length)
          if (this.player.userQueue.length === 0) {
            this.title(L.s('queue_no_manual'))
          }
        }
      }
      ForEach(this.player.userQueue, (e: Episode, idx: number) => {
        ListItem() { this.row(e, idx) }
      }, (e: Episode, idx: number) => `${idx}-${e.id}`)
      if (this.player.canPreviewContinuation() && !this.player.sleepEndOfEpisode) {
        ListItem() {
          Column() {
            this.heading(L.s('queue_after'))
            this.title(this.player.continuationLabel())
          }
        }
      }
    }
    .scrollBar(BarState.Off)
    .contentEndOffset(this.bottomPad + 20)
    .width('100%')
    .height('100%')
  }

  @Builder
  row(e: Episode, idx: number) {
    Row({ space: 10 }) {
      // 点击区 = 封面 + 文案;操作图标与它平级而非嵌套,避免 ArkUI 嵌套 onClick 的手势歧义。
      Row({ space: 10 }) {
        // 封面上叠一层「只吃这一块」的透明盖(与播放条 `MiniPlayerBar`、列表行同一形状)。
        // ⚠️ `onTouch` 里那条 `stopPropagation` **不能省**:本端子组件 onClick 处理完照样
        // 冒泡给父 onClick(见 H185 同族实测),不拦的话点封面 = 进频道 + 立刻跳播这一集。
        Stack() {
          Artwork({ scheme: this.scheme, url: e.artworkUrl, dim: 46, corner: 8 })
          if (this.showChannelJump && e.feedUrl.length > 0) {
            Column().width(46).height(46).borderRadius(8)
              .backgroundColor(Color.Transparent)
              .onClick(() => this.onOpenChannel(e.feedUrl))
              .onTouch((event: TouchEvent) => event.stopPropagation())
              .accessibilityText(L.s('a11y_open_channel'))
          }
        }
        Column({ space: 3 }) {
          Text(e.title)
            .fontSize(TypeScale.titleSmall * this.fontScale)
            .fontColor(this.scheme.onBackground)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(`${e.podcastTitle}${formatDurationSec(e.durationSec).length > 0 ? '  ·  ' + formatDurationSec(e.durationSec) : ''}`)
            .fontSize(TypeScale.caption * this.fontScale)
            .fontColor(this.scheme.onSurfaceVariant)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .alignItems(VerticalAlign.Center)
      .layoutWeight(1)
      .onClick(() => this.player.playFromQueue(e.id))

      // 上移 / 下移 / 移除。图标与 Android QueueScreen 对齐:
      // KeyboardArrowUp / KeyboardArrowDown(折角,非实心箭头)/ Close。
      // 原先借「上一集/下一集」图标旋转 90° 充当上下移,形状是横向三角+竖线,语义不对。
      this.iconBtn(Sym.up, () => idx > 0, L.s('a11y_queue_up'), () => {
        this.player.moveInQueue(idx, idx - 1);
      })
      this.iconBtn(Sym.down, () => idx < this.player.userQueue.length - 1, L.s('a11y_queue_down'), () => {
        this.player.moveInQueue(idx, idx + 1);
      })
      Glyph({ symbol: Sym.close, dim: 18, color: this.scheme.onSurfaceVariant })
        .accessibilityText(L.s('a11y_queue_remove'))
        .onClick(() => this.player.removeFromQueue(e.id))
    }
    .width('100%')
    .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 10, bottom: 10 })
    .alignItems(VerticalAlign.Center)
  }

  /// 上移 / 下移的图标。**`enabledOf` 必须是闭包**:`@Builder` 的值参数只求值一次(见 H29/H145),
  /// 传布尔进来的结果是「首条的上移永远是亮的、末条的下移永远按不动」,而列表变化之后亮暗也不会跟着改。
  @Builder
  iconBtn(icon: Resource, enabledOf: () => boolean, label: string, action: () => void) {
    Glyph({
      symbol: icon, dim: 20,
      color: enabledOf() ? this.scheme.onBackground : withAlpha(this.scheme.onSurfaceVariant, 0.3)
    })
      .accessibilityText(label)
      .onClick(() => { if (enabledOf()) action(); })
  }
}
