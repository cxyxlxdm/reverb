import webview from '@ohos.web.webview';
import { L } from '../util/L';
import { Log } from '../util/Logger';
import { AppContainer } from '../AppContainer';
import {
  BilibiliSource, BiliUser, BiliFollowingList, FollowingFeedPage, QrLogin, QrPoll, QrPollState,
  SmsCaptcha, SmsSendState, SmsLoginState
} from '../net/BilibiliSource';
import { BilibiliAuthStore, BiliAuth } from '../store/BilibiliAuthStore';
import { PlayerController } from '../playback/PlayerController';
import { Scheme, TypeScale, Metrics } from '../theme/Theme';
import { Episode } from '../model/Models';
import { QrCanvas } from './QrCanvas';
import { Glyph, Sym, TopBar } from './Widgets';

/** 极验页面通过 JS 桥把 validate / seccode 回传给原生。 */
class GeetestBridge {
  private done: (v: string, s: string) => void;
  private failed: () => void;

  constructor(done: (v: string, s: string) => void, failed: () => void) {
    this.done = done;
    this.failed = failed;
  }

  geetest(validate: string, seccode: string): void {
    this.done(validate, seccode);
  }

  fail(): void {
    this.failed();
  }
}

// 主导航和音阁子页各持有一个实例，避免后台面板拦截当前页面的系统返回。
export class BiliBackHandler {
  handle: () => boolean = () => false;
}

/**
 * B 站面板主体。两处挂载共用:
 * - 音阁第七段直接内嵌(showClose=false);
 * - 设置里的账号关联弹层包一层 CustomDialog(showClose=true)。
 *
 * 未关联账号也有内容:公开热门榜 + 站内搜索,两者匿名可取;登录只解锁关注动态与关注列表。
 */
@Component
export struct BilibiliPanel {
  @Prop scheme: Scheme;
  @Prop fontScale: number = 1;
  @Prop showClose: boolean = false;
  /// 作为音阁子页内嵌时置 true:顶栏由面板自己画 ——
  /// 普通页「返回 + 哔哩哔哩 + 登录/退出」、UP 主页「返回 + UP 名」、
  /// 搜索页「返回 + 输入框」共用同一只 TopBar,不会出现两条标题栏。
  @Prop embedded: boolean = false;
  @Prop root: boolean = false;
  @Prop shortcut: boolean = false;
  backHandler: BiliBackHandler = new BiliBackHandler();
  private upRequest: number = 0;
  @State upLoading: boolean = false;

  private backInside = (): boolean => {
    if (this.showLogin) this.showLogin = false;
    else if (this.searchOpen) this.searchOpen = false;
    else if (this.selectedUp !== null) this.closeUp();
    else return false;
    return true;
  }

  private closeUp(): void {
    this.upRequest++;
    this.selectedUp = null;
    this.upVideos = [];
    this.upLoading = false;
    this.upLoadingMore = false;
  }

  /// 底部悬浮迷你播放条占的高度,由外层子页传入;列表要给最后几行让位,
  /// 否则公开热门滚到底时末几条被播放条盖住(与 LibraryPage 其它分段同口径)。
  @Prop bottomPad: number = 0;
  /// 内嵌子页左上角返回:回到音阁菜单。
  onBack: () => void = () => {};
  /// 登录态变化回传给外层(保留给设置里的账号弹层)。
  onAuthChanged: (auth: BiliAuth | null) => void = () => {};
  onDismiss: () => void = () => {};

  @State auth: BiliAuth | null = null;
  @State pane: number = 0;
  /// 登录不再占节目分段的一格,改由右上角入口弹这个对话框。
  @State showLogin: boolean = false;
  @State loginTab: number = 1; // 手机端默认短信:扫码需要第二台设备
  @State qr: QrLogin | null = null;
  @State qrState: QrPollState = QrPollState.WAITING;
  @State qrFailed: boolean = false;
  @State feed: Episode[] = [];
  @State following: BiliFollowingList = new BiliFollowingList();
  @State followQuery: string = '';
  private followTimer: number = -1;
  private followGeneration: number = 0;
  private followScroll: Scroller = new Scroller();
  @State upVideos: Episode[] = [];
  @State selectedUp: BiliUser | null = null;
  @State loading: boolean = false;
  // 1.1.9:动态流与关注列表按页续拉,直到接口说没有更多(或关注列表拉满 total)。
  @State feedOffset: string = '';
  @State feedHasMore: boolean = false;
  @State feedLoadingMore: boolean = false;
  @State feedMoreFailed: boolean = false;
  @State followingLoadingMore: boolean = false;
  @State followingMoreFailed: boolean = false;
  @State upPage: number = 1;
  @State upHasMore: boolean = false;
  @State upLoadingMore: boolean = false;
  @State upMoreFailed: boolean = false;
  @State upLoadFailed: boolean = false;

  @State hot: Episode[] = [];
  @State hotLoading: boolean = false;
  @State query: string = '';
  /// 1.1.7:搜索改成独立页(点搜索入口进来,输入框在顶栏、结果占满整页),
  /// 不再把结果挤在分段条下面盖住主页面。
  @State searchOpen: boolean = false;
  @State results: Episode[] = [];
  @State searching: boolean = false;
  @State searched: boolean = false;
  @State page: number = 1;

  // 短信登录:0 手机号 → 1 极验滑块 → 2 验证码
  @State smsStep: number = 0;
  @State tel: string = '';
  @State code: string = '';
  @State smsMsg: string = '';
  @State captcha: SmsCaptcha | null = null;
  @State captchaKey: string = '';
  private webController: webview.WebviewController = new webview.WebviewController();
  private bridge: GeetestBridge | null = null;
  private alive: boolean = true;

  private source(): BilibiliSource {
    return AppContainer.get().repository.bilibili;
  }

  aboutToAppear(): void {
    this.alive = true;
    if (this.embedded) this.backHandler.handle = this.backInside;
    this.auth = BilibiliAuthStore.get().current();
    this.bridge = new GeetestBridge((v: string, s: string) => {
      const c = this.captcha;
      if (c !== null) {
        c.validate = v;
        c.seccode = s;
      }
      this.sendSms();
    }, () => {
      this.smsMsg = L.s('bili_sms_verify_fail');
    });
    this.reload();
    if (this.auth === null) this.loadHot();
    this.pollLoop();
  }

  aboutToDisappear(): void {
    this.alive = false;
    if (this.backHandler.handle === this.backInside) this.backHandler.handle = () => false;
    this.upRequest++;
    this.followGeneration++;
    clearTimeout(this.followTimer);
  }

  private async reload(): Promise<void> {
    this.loading = true;
    this.feedOffset = '';
    this.feedHasMore = false;
    this.feedMoreFailed = false;
    clearTimeout(this.followTimer);
    const generation = ++this.followGeneration;
    this.following = new BiliFollowingList();
    this.followQuery = '';
    this.followingLoadingMore = false;
    this.followingMoreFailed = false;
    this.upPage = 1;
    this.upHasMore = false;
    this.upMoreFailed = false;
    if (this.auth === null) {
      this.feed = [];
      this.loading = false;
      return;
    }
    try {
      const first: FollowingFeedPage | null = await this.source().fetchFollowingFeedPage();
      if (generation !== this.followGeneration) return;
      this.feed = first === null ? [] : first.items;
      this.feedOffset = first === null ? '' : first.offset;
      this.feedHasMore = first === null ? false : first.hasMore;
    } catch (e) {
      Log.w('Bilibili', `reload failed ${(e as Error).message}`);
    }
    this.loading = false;
  }

  private async loadMoreFeed(force: boolean = false): Promise<void> {
    if (this.feedLoadingMore || !this.feedHasMore) return;
    if (this.feedMoreFailed && !force) return;
    this.feedLoadingMore = true;
    try {
      const page: FollowingFeedPage | null = await this.source().fetchFollowingFeedPage(this.feedOffset);
      if (page !== null) {
        this.feed = BilibiliSource.appendUniqueEpisodes(this.feed, page.items);
        this.feedOffset = page.offset;
        this.feedHasMore = page.hasMore && page.items.length > 0;
        this.feedMoreFailed = false;
      } else {
        this.feedMoreFailed = true;
      }
    } catch (e) {
      this.feedMoreFailed = true;
    }
    this.feedLoadingMore = false;
  }

  private canLoadFollowing(): boolean {
    return this.alive && this.auth !== null && this.pane === 1 && this.selectedUp === null &&
      !this.followingLoadingMore && this.following.hasMore;
  }

  private scheduleFollowing(): void {
    clearTimeout(this.followTimer);
    if (!this.canLoadFollowing() || this.followingMoreFailed) return;
    if (this.following.page === 0) {
      this.loadMoreFollowing();
    } else if (this.followQuery.trim()) {
      this.followTimer = setTimeout(() => { this.loadMoreFollowing(); }, 300);
    }
  }

  private async loadMoreFollowing(force: boolean = false): Promise<void> {
    if (!this.canLoadFollowing() || (this.followingMoreFailed && !force)) return;
    const generation = this.followGeneration;
    this.followingLoadingMore = true;
    this.followingMoreFailed = false;
    let updated: BiliFollowingList | null = null;
    try {
      const page = await this.source().fetchFollowings(this.following.page + 1, 50);
      if (page !== null) updated = this.following.appending(page);
    } catch (e) {
      updated = null;
    }
    if (generation !== this.followGeneration || !this.alive) return;
    if (updated !== null) this.following = updated;
    this.followingMoreFailed = updated === null;
    this.followingLoadingMore = false;
    this.scheduleFollowing();
  }

  private async loadMoreUp(force: boolean = false): Promise<void> {
    const up = this.selectedUp;
    if (up === null || this.upLoadingMore || !this.upHasMore) return;
    if (this.upMoreFailed && !force) return;
    this.upLoadingMore = true;
    const request = this.upRequest;
    try {
      const next = this.upPage + 1;
      const got = await this.source().fetchUpVideos(up.mid, next);
      if (request !== this.upRequest) return;
      if (got !== null) {
        if (got.length > 0) {
          this.upVideos = BilibiliSource.appendUniqueEpisodes(this.upVideos, got);
          this.upPage = next;
          this.upHasMore = got.length >= 30;
        } else {
          this.upHasMore = false;
        }
        this.upMoreFailed = false;
      } else {
        this.upMoreFailed = true;
      }
    } catch (e) {
      if (request !== this.upRequest) return;
      this.upMoreFailed = true;
    }
    this.upLoadingMore = false;
  }

  private async loadHot(): Promise<void> {
    if (this.hot.length > 0 || this.hotLoading) return;
    this.hotLoading = true;
    try {
      this.hot = await this.source().fetchPopular(20);
    } catch (e) {
      Log.w('Bilibili', `popular failed ${(e as Error).message}`);
    }
    this.hotLoading = false;
  }

  private async pollLoop(): Promise<void> {
    while (this.alive) {
      await new Promise<void>((resolve: () => void) => setTimeout(resolve, 2000));
      if (!this.alive) return;
      const key = this.qr === null ? '' : this.qr.qrcodeKey;
      if (key.length === 0 || this.auth !== null) continue;
      try {
        const r: QrPoll = await this.source().qrcodePoll(key);
        this.qrState = r.state;
        if (r.state === QrPollState.SUCCESS) {
          this.qr = null;
          this.auth = BilibiliAuthStore.get().current();
          this.showLogin = false;
          this.pane = 0;
          this.searchOpen = false;
          this.onAuthChanged(this.auth);
          this.reload();
          break;
        }
        if (r.state === QrPollState.EXPIRED || r.state === QrPollState.ERROR) break;
      } catch (e) {
        Log.w('Bilibili', `qr poll failed ${(e as Error).message}`);
        break;
      }
    }
  }

  private async startScan(): Promise<void> {
    this.qrFailed = false;
    this.qr = null;
    this.qrState = QrPollState.WAITING;
    try {
      const q = await this.source().qrcodeGenerate();
      if (q === null) this.qrFailed = true;
      else this.qr = q;
    } catch (e) {
      this.qrFailed = true;
    }
  }

  private async openUp(up: BiliUser): Promise<void> {
    this.getUIContext().getFocusController().clearFocus();
    const request = ++this.upRequest;
    this.upLoading = true;
    this.upLoadingMore = false;
    this.upVideos = [];
    this.selectedUp = up;
    this.upPage = 1;
    this.upHasMore = false;
    this.upMoreFailed = false;
    this.upLoadFailed = false;
    try {
      const first = await this.source().fetchUpVideos(up.mid, 1);
      if (request !== this.upRequest) return;
      this.upVideos = first ?? [];
      this.upLoadFailed = first === null;
      this.upHasMore = this.upVideos.length >= 30;
    } catch (e) {
      if (request !== this.upRequest) return;
      this.upLoadFailed = true;
    }
    this.upLoading = false;
  }

  private logout(): void {
    BilibiliAuthStore.get().clear();
    this.auth = null;
    this.onAuthChanged(null);
    this.closeUp();
    this.pane = 0;
    this.searchOpen = false;
    this.reload();
    this.loadHot();
  }

  private play(ep: Episode, list: Episode[]): void {
    PlayerController.get().playOrToggle(ep, list);
  }

  private async doSearch(nextPage: number): Promise<void> {
    const q = this.query.trim();
    if (q.length === 0 || this.searching) return;
    this.searching = true;
    try {
      const got: Episode[] = nextPage === 1
        ? await this.source().searchEpisodes(q, 1)
        : await AppContainer.get().repository.searchMoreEpisodes(q, nextPage);
      if (nextPage === 1) {
        this.results = got;
        this.page = 1;
      } else if (got.length > 0) {
        this.results = this.results.concat(got);
        this.page = nextPage;
      }
      this.searched = true;
    } catch (e) {
      Log.w('Bilibili', `search failed ${(e as Error).message}`);
    }
    this.searching = false;
  }

  private async startSms(): Promise<void> {
    this.smsMsg = '';
    try {
      const c = await this.source().smsCaptcha();
      if (c === null) {
        this.smsMsg = L.s('bili_sms_get_fail');
        return;
      }
      this.captcha = c;
      this.smsStep = 1;
    } catch (e) {
      this.smsMsg = L.s('bili_sms_get_fail');
    }
  }

  // WebView onPageEnd 里调用:把 gt / challenge 交给极验官方脚本。
  private startGeetest(): void {
    const c = this.captcha;
    if (c === null) return;
    this.webController.runJavaScript(
      `window.startCaptcha(${JSON.stringify(c.gt)}, ${JSON.stringify(c.challenge)});`);
  }

  private async sendSms(): Promise<void> {
    const c = this.captcha;
    if (c === null || this.tel.trim().length === 0) return;
    try {
      const r = await this.source().smsSend(this.tel.trim(), c);
      if (r.state === SmsSendState.SENT) {
        this.captchaKey = r.captchaKey;
        this.smsMsg = L.s('bili_sms_sent');
        this.smsStep = 2;
      } else if (r.state === SmsSendState.TOO_FREQUENT) {
        this.smsMsg = L.s('bili_sms_freq');
      } else if (r.state === SmsSendState.CAPTCHA_FAILED) {
        this.smsMsg = L.s('bili_sms_verify_fail');
        this.startSms();
      } else {
        this.smsMsg = r.reason.length > 0 ? r.reason : L.s('bili_sms_send_fail');
      }
    } catch (e) {
      this.smsMsg = L.s('bili_sms_send_fail');
    }
  }

  private async loginSms(): Promise<void> {
    if (this.code.trim().length === 0) return;
    try {
      const r = await this.source().smsLogin(this.tel.trim(), this.code.trim(), this.captchaKey);
      if (r.state === SmsLoginState.SUCCESS) {
        this.auth = BilibiliAuthStore.get().current();
        this.showLogin = false;
        this.onAuthChanged(this.auth);
        this.smsStep = 0;
        this.loginTab = 0;
        this.pane = 0;
        this.reload();
      } else if (r.state === SmsLoginState.WRONG_CODE) {
        this.smsMsg = L.s('bili_sms_wrong_code');
      } else {
        this.smsMsg = r.reason.length > 0 ? r.reason : L.s('bili_sms_login_fail');
      }
    } catch (e) {
      this.smsMsg = L.s('bili_sms_login_fail');
    }
  }

  /// `footer`: 0 无翻页 / 1 动态流 / 2 UP 投稿。滚到底自动续页,底部也给一颗「加载更多」与失败重试。
  @Builder
  episodeList(list: Episode[], footer: number) {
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
            }.width('100%')
          }
          .alignItems(HorizontalAlign.Start)
          .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 10, bottom: 10 })
          .width('100%')
          .onClick(() => this.play(ep, list))
        }
      }, (ep: Episode) => ep.id)
      if (footer === 1 && (this.feedLoadingMore || this.feedMoreFailed || this.feedHasMore)) {
        ListItem() {
          Column() {
            if (this.feedLoadingMore) {
              LoadingProgress().width(22).height(22).color(this.scheme.primary)
            } else if (this.feedMoreFailed) {
              Text(L.s('action_retry'))
                .fontSize(TypeScale.label * this.fontScale)
                .fontColor(this.scheme.primary)
                .onClick(() => this.loadMoreFeed(true))
            } else {
              Text(L.s('bili_more'))
                .fontSize(TypeScale.label * this.fontScale)
                .fontColor(this.scheme.primary)
                .onClick(() => this.loadMoreFeed(true))
            }
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
        }
      }
      if (footer === 2 && (this.upLoadingMore || this.upMoreFailed || this.upHasMore)) {
        ListItem() {
          Column() {
            if (this.upLoadingMore) {
              LoadingProgress().width(22).height(22).color(this.scheme.primary)
            } else if (this.upMoreFailed) {
              Text(L.s('action_retry'))
                .fontSize(TypeScale.label * this.fontScale)
                .fontColor(this.scheme.primary)
                .onClick(() => this.loadMoreUp(true))
            } else {
              Text(L.s('bili_more'))
                .fontSize(TypeScale.label * this.fontScale)
                .fontColor(this.scheme.primary)
                .onClick(() => this.loadMoreUp(true))
            }
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
        }
      }
    }
    .scrollBar(BarState.Off)
    // 末几行要让出底部迷你播放条那一条带;不写的话滚到底正好被它盖住。
    .contentEndOffset(this.bottomPad)
    .onReachEnd(() => {
      if (footer === 1) this.loadMoreFeed();
      else if (footer === 2) this.loadMoreUp();
    })
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  labelRow(labels: string[]) {
    Row({ space: 16 }) {
      ForEach(labels, (label: string, i: number) => {
        Text(label)
          .fontSize(TypeScale.label * this.fontScale)
          .fontColor(this.pane === i ? this.scheme.primary : this.scheme.onSurfaceVariant)
          .onClick(() => {
            this.pane = i;
            this.scheduleFollowing();
            if (i === 0) this.loadHot();
          })
      }, (label: string) => label)
    }
    .width('100%')
    .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 16, bottom: 8 })
  }

  @Builder
  searchResults() {
    Column() {
      if (this.searching && this.results.length === 0) {
        LoadingProgress().width(28).height(28).color(this.scheme.primary)
      } else if (this.searched && this.results.length === 0) {
        Text(L.s('bili_search_empty'))
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
      } else if (this.results.length > 0) {
        this.episodeList(this.results, 0)
        Text(L.s('bili_more'))
          .fontSize(TypeScale.label * this.fontScale)
          .fontColor(this.scheme.primary)
          .padding(8)
          .onClick(() => this.doSearch(this.page + 1))
      }
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder
  searchPane() {
    Column() {
      // 与首页同形:放大镜在输入框内,搜索键收在尾端,回车即搜,不再并排放一颗大按钮。
      Stack({ alignContent: Alignment.End }) {
        TextInput({ placeholder: L.s('bili_search_hint') })
          .fontSize(TypeScale.body * this.fontScale)
          .width('100%')
          .padding({ right: 48 })
          .onChange((v: string) => { this.query = v; })
          .onSubmit(() => this.doSearch(1))
        Button() {
          Glyph({ symbol: Sym.search, dim: 20, color: this.scheme.primary })
        }
        .type(ButtonType.Circle)
        .backgroundColor(Color.Transparent)
        .width(36)
        .height(36)
        .margin({ right: 4 })
        .enabled(this.query.trim().length > 0 && !this.searching)
        .accessibilityText(L.s('bili_search_action'))
        .onClick(() => this.doSearch(1))
      }
      .width('100%')
      .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, bottom: 8 })

      this.searchResults()
    }
    .width('100%')
    .layoutWeight(1)
  }

  /// 搜索节目分段里的入口:整条可点,点开进独立搜索页。
  @Builder
  searchEntry() {
    // ArkUI 的坑(与 DiscoverPage.searchBar 同款):`width('100%')` 再写左右 margin,
    // 右边距会被百分比宽度吃掉,框就贴到右边缘。留白放在外层 Column 的 padding 上。
    Column() {
      Row() {
        Text(L.s('bili_search_hint'))
          .fontSize(TypeScale.body * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Glyph({ symbol: Sym.search, dim: 20, color: this.scheme.primary })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 12, bottom: 12 })
      .borderRadius(12)
      .border({ width: 1, color: this.scheme.outline })
      .onClick(() => {
        this.searchOpen = true;
        if (this.query.trim().length > 0 && this.results.length === 0 && !this.searching) {
          this.doSearch(1);
        }
      })
    }
    .width('100%')
    .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 16 })
  }

  /// 独立搜索页顶栏:返回键 + 输入框 + 尾端搜索键,高度与 TopBar 同档。
  @Builder
  searchTopBar() {
    Row({ space: 4 }) {
      Button() {
        Image($r('sys.media.ohos_ic_back'))
          .width(22).height(22)
          .fillColor(this.scheme.onBackground)
      }
      .type(ButtonType.Circle)
      .backgroundColor(Color.Transparent)
      .width(40).height(40)
      .accessibilityText(L.s('action_back'))
      .onClick(() => { this.searchOpen = false; })

      Stack({ alignContent: Alignment.End }) {
        TextInput({ placeholder: L.s('bili_search_hint'), text: this.query })
          .fontSize(TypeScale.body * this.fontScale)
          .fontColor(this.scheme.onBackground)
          .width('100%')
          .padding({ right: 44 })
          .onChange((v: string) => { this.query = v; })
          .onSubmit(() => this.doSearch(1))
        Button() {
          Glyph({ symbol: Sym.search, dim: 20, color: this.scheme.primary })
        }
        .type(ButtonType.Circle)
        .backgroundColor(Color.Transparent)
        .width(36).height(36)
        .margin({ right: 4 })
        .enabled(this.query.trim().length > 0 && !this.searching)
        .accessibilityText(L.s('bili_search_action'))
        .onClick(() => this.doSearch(1))
      }
      .layoutWeight(1)
    }
    .width('100%')
    // 输入框尾端留出与页面一致的边距,不要贴着屏幕右缘。
    .constraintSize({ minHeight: Metrics.backBarHeight }).padding({ left: 4, right: Metrics.headerEnd, top: Metrics.topPadding, bottom: Metrics.headerBottom })
    .alignItems(VerticalAlign.Center)
  }

  /// 内嵌子页右上角的登录 / 退出入口。
  @Builder
  biliTopAction() {
    Text(this.auth === null ? L.s('bili_login_title') : L.s('bili_logout'))
      .fontSize(TypeScale.labelLarge * this.fontScale)
      .fontColor(this.scheme.primary)
      .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      .constraintSize({ maxWidth: '52%', minHeight: 44 })
      .padding({ left: 8, right: 8 }).textAlign(TextAlign.End)
      .onClick(() => {
        if (this.auth !== null) {
          this.logout();
        } else {
          this.showLogin = true;
        }
      })
  }

  @Builder
  qrPane() {
    Column({ space: 10 }) {
      Text(L.s('bili_login_desc'))
        .fontSize(TypeScale.caption * this.fontScale)
        .fontColor(this.scheme.onSurfaceVariant)
        .textAlign(TextAlign.Center)
      if (this.qr !== null) {
        QrCanvas({ url: this.qr.url, dim: 180 })
        Text(this.qrState === QrPollState.SCANNED ? L.s('bili_login_scanned')
          : this.qrState === QrPollState.EXPIRED ? L.s('bili_login_expired')
            : this.qrState === QrPollState.ERROR ? L.s('bili_login_failed')
              : L.s('bili_login_waiting'))
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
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

  @Builder
  smsPane() {
    Column({ space: 10 }) {
      if (this.smsStep === 0) {
        TextInput({ placeholder: L.s('bili_sms_phone') })
          .fontSize(TypeScale.body * this.fontScale)
          .width('100%')
          .onChange((v: string) => { this.tel = v; })
        Button(L.s('bili_sms_next'))
          .fontSize(TypeScale.label * this.fontScale)
          .enabled(this.tel.trim().length > 0)
          .onClick(() => this.startSms())
      } else if (this.smsStep === 1 && this.captcha !== null) {
        // 极验官方 H5;滑块由人完成,JS 桥回传 validate / seccode,不接三方 SDK。
        Web({ src: $rawfile('geetest.html'), controller: this.webController })
          .width('100%')
          .layoutWeight(1)
          .javaScriptProxy({
            object: this.bridge!,
            name: 'reverbBridge',
            methodList: ['geetest', 'fail'],
            controller: this.webController
          })
          .onPageEnd(() => this.startGeetest())
          .domStorageAccess(true)
          .mixedMode(MixedMode.All)
      } else {
        Text(L.s('bili_sms_sent'))
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
        TextInput({ placeholder: L.s('bili_sms_code') })
          .fontSize(TypeScale.body * this.fontScale)
          .width('100%')
          .onChange((v: string) => { this.code = v; })
        Button(L.s('bili_sms_login'))
          .fontSize(TypeScale.label * this.fontScale)
          .enabled(this.code.trim().length > 0)
          .onClick(() => this.loginSms())
        Text(L.s('bili_sms_resend'))
          .fontSize(TypeScale.label * this.fontScale)
          .fontColor(this.scheme.primary)
          .onClick(() => this.startSms())
      }
      if (this.smsMsg.length > 0) {
        Text(this.smsMsg)
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.scheme.error)
          .textAlign(TextAlign.Center)
      }
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 8 })
  }

  @Builder
  loginPane() {
    Column() {
      Row({ space: 16 }) {
        Text(L.s('bili_login_scan_tab'))
          .fontSize(TypeScale.label * this.fontScale)
          .fontColor(this.loginTab === 0 ? this.scheme.primary : this.scheme.onSurfaceVariant)
          .onClick(() => { this.loginTab = 0; })
        Text(L.s('bili_login_sms_tab'))
          .fontSize(TypeScale.label * this.fontScale)
          .fontColor(this.loginTab === 1 ? this.scheme.primary : this.scheme.onSurfaceVariant)
          .onClick(() => { this.loginTab = 1; })
      }
      .padding({ bottom: 8 })
      if (this.loginTab === 0) this.qrPane()
      else this.smsPane()
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder
  followingPane() {
    Search({ value: this.followQuery, placeholder: L.s('bili_follow_hint') })
      .width('100%').height(44).fontColor(this.scheme.onBackground)
      .placeholderColor(this.scheme.onSurfaceVariant)
      .margin({ top: 8, bottom: 8 })
      .onChange((text: string) => {
        this.followQuery = text;
        this.followScroll.scrollEdge(Edge.Top);
        this.scheduleFollowing();
      })
      .onSubmit(() => { this.getUIContext().getFocusController().clearFocus(); })
      .onAppear(() => { this.scheduleFollowing(); })
    if (this.following.matching(this.followQuery).length === 0 && !this.following.hasMore) {
      Text(L.s(this.followQuery.trim() ? 'bili_follow_none' : 'bili_following_empty'))
        .fontSize(TypeScale.caption * this.fontScale)
        .fontColor(this.scheme.onSurfaceVariant)
    } else {
      List({ space: 0, scroller: this.followScroll }) {
        ForEach(this.following.matching(this.followQuery), (u: BiliUser) => {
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
        if (this.following.hasMore) {
          ListItem() {
            Column() {
              if (this.followingLoadingMore || (this.followQuery.trim().length > 0 && !this.followingMoreFailed)) {
                LoadingProgress().width(22).height(22).color(this.scheme.primary)
              } else if (this.followingMoreFailed) {
                Text(L.s('action_retry'))
                  .fontSize(TypeScale.label * this.fontScale)
                  .fontColor(this.scheme.primary)
                  .onClick(() => this.loadMoreFollowing(true))
              } else {
                Text(L.s('bili_more'))
                  .fontSize(TypeScale.label * this.fontScale)
                  .fontColor(this.scheme.primary)
                  .onClick(() => this.loadMoreFollowing(true))
              }
            }
            .width('100%')
            .padding({ top: 12, bottom: 12 })
          }
        }
      }
      .scrollBar(BarState.Off)
      .contentEndOffset(this.bottomPad)
      .onReachEnd(() => {
        if (!this.followQuery.trim()) this.loadMoreFollowing();
      })
      .layoutWeight(1)
      .width('100%')
    }
  }

  /// 右上角「关联 B 站账号」弹出的登录对话框:扫码 / 短信两个 tab,
  /// 复用面板里已有的 qrPane / smsPane 状态,不另起一套登录逻辑。
  @Builder
  loginDialog() {
    Column() {
      Column() {
        Row() {
          Text(L.s('bili_login_title'))
            .fontSize(TypeScale.titleMedium * this.fontScale)
            .fontColor(this.scheme.onBackground)
            .layoutWeight(1)
          Text('✕')
            .fontSize(18)
            .fontColor(this.scheme.onSurfaceVariant)
            .onClick(() => { this.showLogin = false; })
        }
        .width('100%')
        .padding({ bottom: 12 })

        Row({ space: 16 }) {
          Text(L.s('bili_login_scan_tab'))
            .fontSize(TypeScale.label * this.fontScale)
            .fontColor(this.loginTab === 0 ? this.scheme.primary : this.scheme.onSurfaceVariant)
            .onClick(() => { this.loginTab = 0; })
          Text(L.s('bili_login_sms_tab'))
            .fontSize(TypeScale.label * this.fontScale)
            .fontColor(this.loginTab === 1 ? this.scheme.primary : this.scheme.onSurfaceVariant)
            .onClick(() => { this.loginTab = 1; })
        }
        .width('100%')
        .padding({ bottom: 8 })

        if (this.loginTab === 0) this.qrPane()
        else this.smsPane()
      }
      .width('88%')
      .height('72%')
      .padding(16)
      .backgroundColor(this.scheme.surface)
      .borderRadius(16)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#66000000')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  /// 三个标签页(未登录两格)的横滑容器:标签点击与左右滑动双向联动。
  @Builder
  tabPanes(labels: string[]) {
    Swiper() {
      ForEach(labels, (_label: string, i: number) => {
        Column() {
          if (this.auth === null) {
            if (i === 0) {
              if (this.hotLoading) {
                LoadingProgress().width(28).height(28).color(this.scheme.primary)
              } else if (this.hot.length === 0) {
                Text(L.s('bili_hot_empty'))
                  .fontSize(TypeScale.caption * this.fontScale)
                  .fontColor(this.scheme.onSurfaceVariant)
              } else {
                this.episodeList(this.hot, 0)
              }
            } else {
              if (this.embedded) this.searchEntry()
              else this.searchPane()
            }
          } else {
            if (i === 2) {
              if (this.embedded) this.searchEntry()
              else this.searchPane()
            } else if (i === 1) {
              this.followingPane()
            } else if (this.loading) {
              LoadingProgress().width(28).height(28).color(this.scheme.primary)
            } else if (this.feed.length === 0) {
              Text(L.s('bili_feed_empty'))
                .fontSize(TypeScale.caption * this.fontScale)
                .fontColor(this.scheme.onSurfaceVariant)
            } else {
              this.episodeList(this.feed, 1)
            }
          }
        }
        .width('100%')
        .height('100%')
      }, (label: string, i: number) => `${i}_${label}`)
    }
    .index(this.pane)
    .loop(false)
    .indicator(false)
    .cachedCount(1)
    .onChange((i: number) => {
      this.pane = i;
      this.scheduleFollowing();
      if (i === 0) this.loadHot();
    })
    .width('100%')
    .layoutWeight(1)
  }

  build() {
    Stack() {
      Column() {
        // 1.1.7:内嵌子页时顶栏由面板自己按状态画(与 Android 同形):
        // 搜索页 / UP 主页 / 普通页共用同一只 TopBar,进 UP 主页不会多出一条标题栏。
        if (this.embedded) {
          if (this.searchOpen) {
            this.searchTopBar()
          } else if (this.selectedUp !== null) {
            TopBar({
              scheme: this.scheme,
              fontScale: this.fontScale,
              title: this.selectedUp.uname,
              onBack: () => { this.closeUp(); }
            })
          } else {
            TopBar({
              scheme: this.scheme,
              fontScale: this.fontScale,
              title: L.s('lib_bilibili'), root: this.root, shortcut: this.shortcut,
              onBack: () => this.onBack(),
              action: () => { this.biliTopAction() }
            })
          }
        } else {
          // 设置里的账号弹层仍画完整标题行(带返回 / 登录 / 关闭)。
          Row() {
            if (this.selectedUp !== null) {
              Text('‹')
                .fontSize(26)
                .fontColor(this.scheme.onSurfaceVariant)
                .onClick(() => { this.closeUp(); })
            }
            Text(this.selectedUp === null ? L.s('bili_follow_title') : this.selectedUp.uname)
              .fontSize(TypeScale.titleMedium * this.fontScale)
              .fontColor(this.scheme.onBackground)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.auth === null && this.selectedUp === null) {
              Text(L.s('bili_tab_login'))
                .fontSize(TypeScale.label * this.fontScale)
                .fontColor(this.scheme.primary)
                .onClick(() => { this.showLogin = true; })
            }
            if (this.auth !== null && this.selectedUp === null) {
              Text(L.s('bili_logout'))
                .fontSize(TypeScale.label * this.fontScale)
                .fontColor(this.scheme.primary)
                .onClick(() => this.logout())
            }
            if (this.showClose) {
              Text('✕')
                .fontSize(18)
                .fontColor(this.scheme.onSurfaceVariant)
                .onClick(() => this.onDismiss())
            }
          }
          .width('100%')
          .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 10, bottom: 10 })
        }

        if (this.selectedUp !== null) {
          if (this.upLoading) {
            LoadingProgress().width(28).height(28).color(this.scheme.primary)
          } else if (this.upVideos.length === 0) {
            if (this.upLoadFailed) {
              Text(L.s('action_retry'))
                .fontSize(TypeScale.label * this.fontScale)
                .fontColor(this.scheme.primary)
                .onClick(() => {
                  const up = this.selectedUp;
                  if (up !== null) this.openUp(up);
                })
            } else {
              Text(L.s('bili_up_empty'))
                .fontSize(TypeScale.caption * this.fontScale)
                .fontColor(this.scheme.onSurfaceVariant)
            }
          } else {
            this.episodeList(this.upVideos, 2)
          }
        } else if (this.embedded && this.searchOpen) {
          this.searchResults()
        } else if (this.auth === null) {
          // 登录不再占一格:右上角「关联 B 站账号」弹对话框。
          this.labelRow([L.s('bili_tab_hot'), L.s('bili_tab_search')])
          this.tabPanes([L.s('bili_tab_hot'), L.s('bili_tab_search')])
        } else {
          this.labelRow([L.s('bili_tab_feed'), L.s('bili_tab_following'), L.s('bili_tab_search')])
          this.tabPanes([L.s('bili_tab_feed'), L.s('bili_tab_following'), L.s('bili_tab_search')])
        }
      }
      .width('100%')
      .height('100%')
      // 与音阁/主页同用 background(宣纸 / 水墨),不用近白的 surface。
      .backgroundColor(this.scheme.background)

      if (this.showLogin && this.auth === null) {
        this.loginDialog()
      }
    }
    .width('100%')
    .height('100%')
  }
}
/** 设置里「关联 B 站账号」点出来的面板:复用主体,加一层半透明遮罩与关闭按钮。 */
@Component
export struct BilibiliAccountSheet {
  @Prop scheme: Scheme;
  @Prop fontScale: number = 1;
  onDismiss: () => void = () => {};

  build() {
    Column() {
      Row().layoutWeight(1).width('100%').onClick(() => this.onDismiss())
      Column() {
        BilibiliPanel({
          scheme: this.scheme,
          fontScale: this.fontScale,
          showClose: true,
          onDismiss: () => this.onDismiss()
        })
      }
      .width('100%')
      .height('82%')
      .backgroundColor(this.scheme.surface)
      .borderRadius({ topLeft: 20, topRight: 20 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#66000000')
  }
}
