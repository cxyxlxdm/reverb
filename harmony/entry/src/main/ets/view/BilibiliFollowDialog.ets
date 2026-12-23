import { L } from '../util/L';
import { Log } from '../util/Logger';
import { AppContainer } from '../AppContainer';
import { BilibiliSource, BiliUser, QrLogin, QrPoll, QrPollState } from '../net/BilibiliSource';
import { BilibiliAuthStore, BiliAuth } from '../store/BilibiliAuthStore';
import { PlayerController } from '../playback/PlayerController';
import { Scheme, TypeScale, Metrics, withAlpha } from '../theme/Theme';
import { Episode } from '../model/Models';
import { QrCanvas } from './QrCanvas';

/**
 * 「B 站关注」弹层(1.1.4):扫码登录 → 关注动态 / 关注列表 → 点 UP 看投稿。
 * 与 Android `BilibiliFollowScreen.kt` 同一口径:凭证只存本机、投稿靠 WBI 签名匿名可取。
 */
@CustomDialog
export struct BilibiliFollowDialog {
  controller: CustomDialogController;
  onDismiss: () => void = () => {};
  @Prop scheme: Scheme;
  @Prop fontScale: number = 1;

  @State auth: BiliAuth | null = null;
  @State qr: QrLogin | null = null;
  @State qrState: QrPollState = QrPollState.WAITING;
  @State qrFailed: boolean = false;
  @State feed: Episode[] = [];
  @State following: BiliUser[] = [];
  @State upVideos: Episode[] = [];
  @State selectedUp: BiliUser | null = null;
  @State tab: number = 0;
  @State loading: boolean = false;
  private alive: boolean = true;

  aboutToAppear(): void {
    this.alive = true;
    this.auth = BilibiliAuthStore.get().current();
    this.reload();
    this.pollLoop();
  }

  aboutToDisappear(): void {
    this.alive = false;
  }

  private close(): void {
    this.alive = false;
    this.controller.close();
    this.onDismiss();
  }

  private async reload(): Promise<void> {
    const src = AppContainer.get().repository.bilibili;
    this.loading = true;
    if (this.auth === null) {
      this.feed = [];
      this.following = [];
    } else {
      this.feed = await src.fetchFollowingFeed();
      const page = await src.fetchFollowings(1, 50);
      this.following = page === null ? [] : page.users;
    }
    this.loading = false;
  }

  private async pollLoop(): Promise<void> {
    while (this.alive) {
      await BilibiliFollowDialog.sleep(2000);
      if (!this.alive) return;
      const current = this.qr;
      if (current === null) continue;
      if (this.auth !== null) {
        this.qr = null;
        return;
      }
      const r: QrPoll = await AppContainer.get().repository.bilibili.qrcodePoll(current.qrcodeKey);
      if (!this.alive) return;
      this.qrState = r.state;
      if (r.state === QrPollState.SUCCESS) {
        this.qr = null;
        this.auth = BilibiliAuthStore.get().current();
        await this.reload();
        return;
      }
      if (r.state === QrPollState.EXPIRED || r.state === QrPollState.ERROR) return;
    }
  }

  private static sleep(ms: number): Promise<void> {
    return new Promise<void>((resolve: () => void) => { setTimeout(() => { resolve(); }, ms); });
  }

  private async startScan(): Promise<void> {
    this.qrFailed = false;
    this.qr = null;
    const q = await AppContainer.get().repository.bilibili.qrcodeGenerate();
    if (!this.alive) return;
    if (q === null) {
      this.qrFailed = true;
    } else {
      this.qr = q;
      this.qrState = QrPollState.WAITING;
      this.pollLoop();
    }
  }

  private async openUp(up: BiliUser): Promise<void> {
    this.selectedUp = up;
    this.upVideos = (await AppContainer.get().repository.bilibili.fetchUpVideos(up.mid, 1)) ?? [];
  }

  private logout(): void {
    BilibiliAuthStore.get().clear();
    this.auth = null;
    this.selectedUp = null;
    this.qr = null;
    this.reload();
  }

  private play(ep: Episode, list: Episode[]): void {
    PlayerController.get().playOrToggle(ep, list);
  }

  @Builder
  episodeList(list: Episode[]) {
    List({ space: 0 }) {
      ForEach(list, (ep: Episode) => {
        ListItem() {
          Column({ space: 2 }) {
            Text(ep.title)
              .fontSize(TypeScale.body * this.fontScale)
              .fontColor(this.scheme.onBackground)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
            Row({ space: 8 }) {
              if (ep.podcastTitle.length > 0) {
                Text(ep.podcastTitle)
                  .fontSize(TypeScale.caption * this.fontScale)
                  .fontColor(this.scheme.onSurfaceVariant)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              if (ep.pubDate.length > 0) {
                Text(ep.pubDate)
                  .fontSize(TypeScale.caption * this.fontScale)
                  .fontColor(this.scheme.onSurfaceVariant)
              }
            }
            .width('100%')
          }
          .alignItems(HorizontalAlign.Start)
          .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 10, bottom: 10 })
          .onClick(() => this.play(ep, list))
        }
      }, (ep: Episode) => ep.id)
    }
    .scrollBar(BarState.Off)
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  loginPane() {
    Column({ space: 10 }) {
      Text(L.s('bili_login_title'))
        .fontSize(TypeScale.titleMedium * this.fontScale)
        .fontColor(this.scheme.onBackground)
      Text(L.s('bili_login_desc'))
        .fontSize(TypeScale.caption * this.fontScale)
        .fontColor(this.scheme.onSurfaceVariant)
        .textAlign(TextAlign.Center)
        .lineHeight(TypeScale.caption * this.fontScale * 1.6)
      if (this.qr !== null) {
        QrCanvas({ url: this.qr.url, dim: 200 })
        Text(this.qrState === QrPollState.SCANNED ? L.s('bili_login_scanned')
          : this.qrState === QrPollState.EXPIRED ? L.s('bili_login_expired')
            : this.qrState === QrPollState.ERROR ? L.s('bili_login_failed')
              : L.s('bili_login_waiting'))
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
          .textAlign(TextAlign.Center)
        Text(L.s('bili_login_refresh'))
          .fontSize(TypeScale.label * this.fontScale)
          .fontColor(this.scheme.primary)
          .onClick(() => this.startScan())
      } else {
        Button(L.s('bili_login_scan'))
          .fontSize(TypeScale.label * this.fontScale)
          .onClick(() => this.startScan())
        if (this.qrFailed) {
          Text(L.s('bili_login_failed'))
            .fontSize(TypeScale.caption * this.fontScale)
            .fontColor(this.scheme.error)
        }
      }
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding })
  }

  build() {
    Column() {
      Row() {
        if (this.selectedUp !== null) {
          Text('‹')
            .fontSize(26)
            .fontColor(this.scheme.onSurfaceVariant)
            .onClick(() => { this.selectedUp = null; this.upVideos = []; })
        }
        Text(this.selectedUp === null ? L.s('bili_follow_title') : this.selectedUp.uname)
          .fontSize(TypeScale.titleMedium * this.fontScale)
          .fontColor(this.scheme.onBackground)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text('✕')
          .fontSize(18)
          .fontColor(this.scheme.onSurfaceVariant)
          .onClick(() => this.close())
      }
      .width('100%')
      .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 10, bottom: 10 })

      if (this.auth === null) {
        this.loginPane()
      } else if (this.selectedUp !== null) {
        if (this.loading) {
          LoadingProgress().width(28).height(28).color(this.scheme.primary)
        } else if (this.upVideos.length === 0) {
          Text(L.s('bili_up_empty'))
            .fontSize(TypeScale.caption * this.fontScale)
            .fontColor(this.scheme.onSurfaceVariant)
        } else {
          this.episodeList(this.upVideos)
        }
      } else {
        Row() {
          Text(this.auth.uname.length > 0 ? this.auth.uname : this.auth.mid)
            .fontSize(TypeScale.body * this.fontScale)
            .fontColor(this.scheme.onBackground)
            .layoutWeight(1)
          Text(L.s('bili_logout'))
            .fontSize(TypeScale.label * this.fontScale)
            .fontColor(this.scheme.primary)
            .onClick(() => this.logout())
        }
        .width('100%')
        .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, bottom: 8 })

        Row({ space: 16 }) {
          Text(L.s('bili_tab_feed'))
            .fontSize(TypeScale.label * this.fontScale)
            .fontColor(this.tab === 0 ? this.scheme.primary : this.scheme.onSurfaceVariant)
            .onClick(() => { this.tab = 0; })
          Text(L.s('bili_tab_following'))
            .fontSize(TypeScale.label * this.fontScale)
            .fontColor(this.tab === 1 ? this.scheme.primary : this.scheme.onSurfaceVariant)
            .onClick(() => { this.tab = 1; })
        }
        .width('100%')
        .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, bottom: 8 })

        if (this.loading) {
          LoadingProgress().width(28).height(28).color(this.scheme.primary)
        } else if (this.tab === 0) {
          if (this.feed.length === 0) {
            Text(L.s('bili_feed_empty'))
              .fontSize(TypeScale.caption * this.fontScale)
              .fontColor(this.scheme.onSurfaceVariant)
          } else {
            this.episodeList(this.feed)
          }
        } else if (this.following.length === 0) {
          Text(L.s('bili_following_empty'))
            .fontSize(TypeScale.caption * this.fontScale)
            .fontColor(this.scheme.onSurfaceVariant)
        } else {
          List({ space: 0 }) {
            ForEach(this.following, (u: BiliUser) => {
              ListItem() {
                Column({ space: 2 }) {
                  Text(u.uname)
                    .fontSize(TypeScale.body * this.fontScale)
                    .fontColor(this.scheme.onBackground)
                  if (u.sign.length > 0) {
                    Text(u.sign)
                      .fontSize(TypeScale.caption * this.fontScale)
                      .fontColor(this.scheme.onSurfaceVariant)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 10, bottom: 10 })
                .width('100%')
                .onClick(() => this.openUp(u))
              }
            }, (u: BiliUser) => u.mid)
          }
          .scrollBar(BarState.Off)
          .layoutWeight(1)
          .width('100%')
        }
      }
    }
    .width('100%')
    .height('80%')
    .padding({ bottom: 12 })
    .backgroundColor(this.scheme.surface)
    .borderRadius({ topLeft: 20, topRight: 20 })
  }
}
