import { ChapterArc } from './ChapterArc';
import { JsonFile } from '../store/JsonFile';
import { MusicShare, channelArtwork, postcardLink, postcardText } from '../util/Postcard';
import { EpisodeNote, NoteStore } from '../store/NoteStore';
import { timelineMarks } from '../playback/AudioMarks';
import { ResumeContext } from '../util/ResumeContext';
import { Audius, isMusic, musicKey } from '../net/Audius';
import { PlayModeButton } from './Components';
import { MusicRecord, MusicLyrics } from './MusicLibrary';
import { Theme, Scheme, TypeScale, Metrics, withAlpha } from '../theme/Theme';
import { L } from '../util/L';
import { PlayerController } from '../playback/PlayerController';
import { AppContainer } from '../AppContainer';
import { Artwork, Glyph, GlyphImage, Sym } from './Widgets';
import { InkWave } from './InkWave';
import { Files } from '../util/Files';
import { FavoriteStore } from '../store/Stores';
import { StampStore } from '../store/StampStore';
import { SettingsStore } from '../store/SettingsStore';
import { formatTime } from './Components';
import { formatDecimal } from '../util/NumberFmt';
import { htmlToText } from '../util/HtmlText';
import { sealOptions, SealOption } from '../store/StampStore';
import { ShareActions, SharePreview } from './SharePreview';
import { MusicShareCard, MomentCard, snapshotToPng, saveToGallery } from './MomentCard';
import { SeekBar } from './SeekBar';
import { SleepCountdownText } from './SleepCountdownText';
import { TranscriptPane } from './TranscriptPane';
import { TransState } from '../store/TranslationStore';
import { ChapterEntry, ChapterSheetView } from './ChapterPanel';
import { ChapterStore } from '../store/ChapterStore';
import { Features } from '../Features';
import { BilibiliSource } from '../net/BilibiliSource';
import { Episode } from '../model/Models';
import { GuideEpisode } from '../store/GuideEpisode';
import type common from '@ohos.app.ability.common';
import AVCastPicker from '@ohos.multimedia.avCastPicker';

/// 全屏播放页:两页轮播(封面+水墨 / shownotes)+ 进度 + 主控制 + 倍速/睡眠/收藏。
/// 对应 Android `PlayerScreen.kt`(首版不含印记/剪藏/队列页)。
@Component
export struct PlayerPage {
  @Prop scheme: Scheme;
  @Prop fontScale: number;
  @ObjectLink player: PlayerController;
  /// 收藏心形、印记选中态、快退快进秒数都依赖这些 store,必须被观察(同 H27)。
  /// 原先读 `this.app.favorites` 等裸对象 —— 点收藏心形不会变色。
  @ObjectLink favorites: FavoriteStore;
  @ObjectLink stamps: StampStore;
  @ObjectLink notes: NoteStore;
  @ObjectLink settings: SettingsStore;
  /// 章节表的状态机(见 `store/ChapterStore`)。只在发布方给了章表时出现入口。
  @ObjectLink chapters: ChapterStore;
  onBack: () => void = () => {};
  onClose: () => void = () => {};
  onOpenQueue: () => void = () => {};
  /**
   * 频道名点击 → 跳该频道主页。
   *
   * **这个入口不是锦上添花:它是播放中单集能到达频道页的唯一路径。**
   * 从「最新」聚合或电台播出来的单集,那个频道很可能还没订阅,音阁的订阅列表里
   * 自然也找不到 —— 于是没有任何地方能订阅它。漏了这个回调,鸿蒙端就等于
   * 「听到喜欢的节目但订阅不了」(见 H69)。
   */
  onOpenPodcast: (feedUrl: string) => void = () => {};

  @State page: number = 0;
  @State focusEpisodeId: string = '';

  private focused(): boolean {
    return this.page === 2 && this.focusEpisodeId.length > 0 && this.player.current !== null &&
      this.player.current.id === this.focusEpisodeId && this.showTranscript();
  }
  @State private sharedSong: MusicShare = new MusicShare(null);
  @State private showMusicShare: boolean = false;
  @State private musicBranded: boolean = true;
  @State showMoment: boolean = false;
  @State exportingMoment: boolean = false;
  // 预览时冻结单集、印记和进度，切集后仍导出点按那一刻的卡片。
  private momentEpisode: Episode | null = null;
  private momentPosMs: number = 0;
  @State editingPost: boolean = false;
  @State postBranded: boolean = true;
  @State postLink: boolean = false;
  @State postDraft: string = '';
  private publicLink: string = '';
  @State showSeals: boolean = false;
  /**
   * 批注弹层的显位,与 `showSeals` 同一手法(半模态,见 `episodeActions` 的注释)。
   *
   * ⚠️ **`.bindSheet` 只能挂在另一个节点上,不能和盖章那个共用同一节点**:
   * 一个节点只有一个 bindSheet 属性,后写的会把先写的顶掉,表现是"点了写批注什么也没弹"。
   * 现在它挂在本页根 Column 上。
   */
  @State showNote: boolean = false;
  /**
   * 章节弹层的显位。`.bindSheet` 挂在「章节入口 + 进度条」那个 Column 上
   * (根 Column 已被批注占了、动作排那行被盖章占了;一个节点只有一个 bindSheet)。
   * 入口的 onClick 与 sheet 不在同一节点,不会出现 $$ 与 onClick 互相置位的抖动
   * (那个坑的说明见 `episodeActions` 的长注释)。
   */
  @State showChapters: boolean = false;
  @State arcEnabled: boolean = JsonFile.readText('chapter-arc.txt') !== 'off';
  /**
   * 批注要记的那一秒 —— **按下「写批注」那一刻的快照,不是跟随播放器的实时值**。
   *
   * 与剪藏卡的 `momentPosMs` 同因:进度已经不再驱动本页重渲(见 `SeekBar` / `PlaybackClock`),
   * 所以这里必须显式取一次;而就算能跟随,写一句话要十几秒,期间时间会一路往后走 ——
   * 保存下来的秒与看到的那一秒不是同一秒,而"记下这一秒"正是这个功能唯一的意义(硬规矩 6)。
   */
  @State notePosMs: number = 0;
  /// 批注弹层里的正文草稿。**不叫 `noteText`**:本页已有一个 `noteText()` 方法
  /// (节目笔记那一页的正文),同名会撞成一个标识符 —— 编译器报 duplicate identifier。
  @State noteDraft: string = '';
  @State pageHeight: number = 640;
  /**
   * 按下那一刻的**集**,与 `notePosMs` 一起冻结。
   *
   * 普通成员而不是 `@State`:这个值不参与渲染(弹层只显示时间不显示标题),
   * 挂成 `@State` 等于白白让本页多一次重渲的触发源(硬规矩 7 那条观察粒度的账)。
   *
   * 只冻结时间不冻结集,会在"弹层开着的时候恰好播完接下一集"时把批注挂到**下一集**上 ——
   * 表现是"我明明写的是上一集那一句",而界面里显示的时间戳看着还是合理的(见 A2-3#11)。
   */
  private noteEpisode: Episode | null = null;
  @State momentHint: string = '';

  private app: AppContainer = AppContainer.get();
  @State night: boolean = false;
  private sleepMinutes: number[] = [15, 30, 45, 60];

  /**
   * 有没有第三页(逐字稿)。与 Android 用**同一个表达式**:
   * `(有本机识别 && 设置开着) || 这一集有官方稿`。
   *
   * 本端 `Features.LOCAL_ASR` 目前是 false(系统识别质量不够用,见那里的注释),
   * 于是这个式子退化成"**只有发布方给了逐字稿的那些集才有第三页**" ——
   * 与 Android 大陆商店渠道同一行为:没稿就别出一个空页。
   */
  private showTranscript(): boolean {
    const e = this.player.current;
    if (e === null) return false;
    // 直播流不给第三页:逐字稿要么下载整段、要么转写整段,而直播没有"整段"这个边界 ——
    // 挂上去就是一个永远转不完、也永远不落盘的任务(与 Android / macOS 同一条)。
    if (e.isLive === true || isMusic(e)) return false;
    // B 站视频没有可转写的音轨(播放靠解析出来的视频流),不给第三页:
    // 摆一个永远转不出东西的空页只会让人以为卡住了(与 Android / macOS 同一条)。
    if (BilibiliSource.isPseudo(e.feedUrl) || BilibiliSource.isPseudo(e.audioUrl)) return false;
    return (Features.LOCAL_ASR && this.settings.transcriptionEnabled) || e.transcriptUrl.length > 0;
  }

  /**
   * 直播流没有时间轴:进度条与两端时间换成一句 LIVE。
   *
   * 判据是 `isLive && duration <= 0` 而不是只看 isLive —— 用户粘进来的也可能是一个**有限**的
   * 音频文件,播放器一旦报出时长,进度条与快进快退就重新有意义,那时不该再装作是直播。
   */
  private liveNoTimeline(): boolean {
    const e = this.player.current;
    return e !== null && e.isLive === true && this.player.durationMs <= 0;
  }

  /**
   * 这一集有没有发布方给的章表。没有就**不出现入口** —— 摆一个点进去空着的按钮,
   * 比不摆更让人怀疑是 bug(与 Android 同一条)。
   * 直播流没有时间轴,`liveNoTimeline` 那条分支已经把整块(jump/进度)藏掉了。
   */
  private previewChapter(ms: number): string {
    if (this.player.current === null || this.chapters.episodeId !== this.player.current.id) return '';
    const index = this.chapters.indexAt(ms);
    return index >= 0 && index < this.chapters.chapterList.length ? this.chapters.chapterList[index].title : '';
  }

  private hasChapters(): boolean {
    const e = this.player.current;
    return e !== null && !isMusic(e) && e.chaptersUrl.length > 0;
  }

  private pageDots(): number[] {
    return this.showTranscript() ? [0, 1, 2] : [0, 1];
  }

  /// 点「生成逐字稿」:已下载的单集直接用本地文件(纯离线),否则让识别侧自己去下
  private startTranscript(): void {
    const e = this.player.current;
    if (e === null) return;
    // 引导音频是随包 rawfile 拷到 filesDir 的,不在下载目录里 —— 只看 downloads.pathOf
    // 会把它当成"要先下音频",而它的 audioUrl 又是空的,于是静默失败成「转写失败」。
    const local = this.app.downloads.pathOf(e.id) ?? GuideEpisode.pathFor(e.id);
    this.app.transcripts.start(e, this.settings.language, local === null ? '' : local);
  }

  /**
   * 翻译条被点按:与 Apple 端 `TranslateButton.tap()` 同语义 ——
   * 正在显示就收起;译完了就展开;其余情况(空闲/失败/被闸门拦下)开始或重试。
   */
  private startTranslate(): void {
    const e = this.player.current;
    if (e === null) return;
    const tr = this.app.translations;
    if (tr.showsTranslation) { tr.toggleVisible(); return; }
    if (tr.state === TransState.Done) { tr.toggleVisible(); return; }
    if (tr.isBusy() || tr.state === TransState.Unsupported) return;
    const segs = this.app.transcripts.segments;
    tr.sync(e.id, segs);
    tr.begin(e, segs, this.app.translationEngine);
  }

  build() {
    Column() {
      if (this.focused()) {
        Row({ space: 10 }) {
          Text(this.player.current === null ? '' : this.player.current.podcastTitle || this.player.current.title)
            .fontSize(TypeScale.body * this.fontScale)
            .fontColor(this.scheme.onBackground)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
          Text(L.s('transcript_focus_exit')).height(44)
            .fontColor(this.scheme.primary).fontSize(TypeScale.caption * this.fontScale)
            .onClick(() => { this.focusEpisodeId = ''; })
        }.width('100%')
      } else {
        Row() {
          // 收起播放页:与 Android 一致用「下折角」(KeyboardArrowDown),不是返回箭头 ——
          // 这是"把全屏播放页收下去"的语义,和二级页返回不同。
          this.iconAction(() => Sym.down, () => this.scheme.onBackground,
            L.s('a11y_collapse_player'), 0, 0, () => this.onBack())
          Blank()
          // 间距统一由这里决定(各元素的视觉盒都贴紧内容,见 iconAction 注释)
          Row({ space: 14 }) {
            // 投播:系统自带的接收端选择器。不引三方 SDK、不自己扫网 —— 列表与动作
            // 由系统 AVSession 提供,本页已有的会话就是它的输入(见 AvSessionBridge)。
            // 着色跟主题走:未投放时与其它图标同色,投放中变主色(与 Android 那枚
            // CastConnected 的判据一致)。
            if (this.settings.castEnabled && !isMusic(this.player.current)) {
              AVCastPicker({
                normalColor: this.scheme.onSurfaceVariant,
                activeColor: this.scheme.primary
              })
                .width(24)
                .height(24)
                .margin({ left: -4, right: -3 })
                .responseRegion({ x: -6, y: -10, width: 38, height: 42 })
                .accessibilityText(L.s('a11y_cast'))
            }
            Column({ space: 3 }) {
              ForEach([0, 1, 2], (index: number) => {
                Circle().width(4).height(4).fill(this.scheme.onBackground)
              }, (index: number) => index.toString())
            }
            .width(44).height(44).justifyContent(FlexAlign.Center)
            .accessibilityGroup(true).accessibilityText(L.s('more'))
            .bindMenu(this.shortcutMenu())
          }
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 10, bottom: 6 })
        .alignItems(VerticalAlign.Center)
        .bindSheet($$this.showMoment, this.momentPreview(), { showClose: false,
          height: SheetSize.LARGE, backgroundColor: this.scheme.surface
        })
      }

      // 轮播:封面(带水墨)/ shownotes /(逐字稿)
      Swiper() {
        this.coverPage()
        if (isMusic(this.player.current)) {
          MusicLyrics({ fontScale: this.fontScale, player: this.player, scheme: this.scheme, clock: this.player.clock,
            songId: this.player.current?.id ?? '', active: this.page === 1,
            onShare: (lines: string[]) => {
              this.sharedSong = new MusicShare(this.player.current, lines);
              this.showMusicShare = true;
            } })
        } else {
          this.shownotePage()
        }
        if (this.showTranscript()) {
          TranscriptPane({
            scheme: this.scheme,
            fontScale: this.fontScale,
            store: this.app.transcripts,
            player: this.player,
            translation: this.app.translations,
            active: this.page === 2,
            focused: this.focused(),
            onEnterReadingMode: () => {
              if (this.player.current !== null) this.focusEpisodeId = this.player.current.id;
            },
            playing: this.player.isPlaying,
            wordHighlight: this.settings.wordHighlight,
            episodeId: this.player.current === null ? '' : this.player.current.id,
            uiLanguage: this.settings.language,
            onStart: () => { this.startTranscript(); },
            onTranslate: () => { this.startTranslate(); }
          })
        }
      }
      .index(this.page === 2 && !this.showTranscript() ? 0 : this.page)
      .loop(false)
      .indicator(false)
      .disableSwipe(this.focused())
      .onChange((i: number) => {
        this.page = i;
        if (i !== 2) this.focusEpisodeId = '';
      })
      .layoutWeight(1)

      // 页码点
      if (this.focused()) {
        Row({ space: 12 }) {
          Button({ type: ButtonType.Circle }) {
            Image(this.player.isPlaying ? $r('sys.media.ohos_ic_public_pause') : $r('sys.media.ohos_ic_public_play'))
              .width(20).height(20).fillColor(this.scheme.onPrimary)
          }
          .width(44).height(44).backgroundColor(this.scheme.primaryContainer)
          .accessibilityText(L.s(this.player.isPlaying ? 'a11y_pause' : 'a11y_play'))
          .onClick(() => this.player.togglePlayPause())
          Column() {
            SeekBar({
              episodeId: this.player.current?.id ?? '',
              marks: timelineMarks(this.player.current, this.notes.notes,
                this.chapters.episodeId === this.player.current?.id ? this.chapters.chapterList : [], this.player.durationMs),
              chapterAt: (ms: number) => this.previewChapter(ms),
              scheme: this.scheme, fontScale: this.fontScale, durationMs: this.player.displayDurationMs,
              pendingMs: this.player.pendingDisplayMs,
              playing: this.player.isPlaying, clock: this.player.clock,
              onSeek: (ms: number) => { this.player.seekTo(ms); }
            })
          }.layoutWeight(1)
          Stack() {
            Glyph({ symbol: Sym.up, dim: 20, color: this.scheme.primary })
          }.width(44).height(44)
          .accessibilityText(L.s('transcript_focus_exit'))
          .onClick(() => { this.focusEpisodeId = ''; })
        }.width('100%').margin({ top: 8 })
      } else {
        Row({ space: 7 }) {
          ForEach(this.pageDots(), (i: number) => {
            if (isMusic(this.player.current)) {
              Text(L.s(i === 0 ? 'music_cover' : 'music_lyrics'))
                .fontColor(this.page === i ? this.scheme.primary : this.scheme.onSurfaceVariant)
                .fontWeight(this.page === i ? FontWeight.Bold : FontWeight.Normal)
                .fontSize(14).height(40).padding({ left: 12, right: 12 })
                .onClick(() => { this.page = i; })
            } else {
              Circle()
              .width(this.page === i ? 8 : 6)
              .height(this.page === i ? 8 : 6)
              .fill(this.page === i ? this.scheme.primary : withAlpha(this.scheme.onSurfaceVariant, 0.45))
            }
          }, (i: number) => `${i}`)
        }
        .justifyContent(FlexAlign.Center)
        .width('100%')
        .margin({ bottom: 10 })

        this.titleBlock()
        Row() {
          if (isMusic(this.player.current)) {
            PlayModeButton({ scheme: this.scheme, player: this.player, tag: 'music' })
          } else if (!this.liveNoTimeline()) this.speedChip()
          this.sleepChip()
          if (isMusic(this.player.current)) {
            SymbolGlyph((this.player.musicTags[musicKey(this.player.current)] ?? []).includes('*')
              ? Sym.favorite : Sym.favoriteOff).fontColor([this.scheme.primary]).padding(10)
              .accessibilityText(L.s((this.player.musicTags[musicKey(this.player.current)] ?? []).includes('*')
                ? 'music_unlike' : 'music_favorites'))
              .onClick(() => {
                if (this.player.current !== null) this.player.toggleMusicTag(this.player.current, '*');
              })
          } else {
            this.favoriteChip()
          }
        }
        .width('100%')
        .height(48)
        .justifyContent(FlexAlign.SpaceAround)
        if (this.liveNoTimeline()) {
          this.liveRow()
        } else {
          Column() {
            // 章节入口:显示**当前章标题**而不是"章节"两个字 —— 它本身就是有用的信息,
            // 也让"点这里能跳章"看得出来(与 Android 播放页同形)。
            if (this.hasChapters()) {
              ChapterEntry({
                scheme: this.scheme,
                fontScale: this.fontScale,
                store: this.chapters,
                episodeId: this.player.current === null ? '' : this.player.current.id,
                clock: this.player.clock,
                onOpen: () => { this.showChapters = true; }
              })
            }
            // 进度条是独立组件:它自己轮询播放位置,于是进度更新不再重渲整个播放页(H64)
            SeekBar({
              episodeId: this.player.current?.id ?? '',
              marks: timelineMarks(this.player.current, this.notes.notes,
                this.chapters.episodeId === this.player.current?.id ? this.chapters.chapterList : [], this.player.durationMs),
              chapterAt: (ms: number) => this.previewChapter(ms),
              scheme: this.scheme,
              fontScale: this.fontScale,
              durationMs: this.player.displayDurationMs,
              pendingMs: this.player.pendingDisplayMs,
              playing: this.player.isPlaying,
              clock: this.player.clock,
              onSeek: (ms: number) => { this.player.seekTo(ms); }
            })
          }
          .width('100%')
          // 章节弹层挂在这个 Column 上(见 showChapters 的注释)。高度按「标题 + 约五行 + 边距」给,
          // 章多的集在列表内部滚动。
          .bindSheet($$this.showChapters, this.chapterSheet(), {
            height: 420, backgroundColor: this.scheme.surface
          })
        }
        this.controls()
        if (isMusic(this.player.current)) {
          this.musicActions()
        } else {
          this.episodeActions()
        }
        if (this.momentHint.length > 0) {
          Text(this.momentHint)
            .fontSize(TypeScale.caption * this.fontScale)
            .fontColor(this.scheme.onSurfaceVariant)
            .margin({ top: 6 })
        }
      }
    }
    .width('100%')
    .height('100%')
    // 左右 24 与 Android 的 `padding(horizontal = 24.dp)` 对齐 —— 原先 20,标题看着贴边
    .padding({ left: 24, right: 24, bottom: 16 })
    .onAreaChange((_old: Area, area: Area) => { this.pageHeight = Number(area.height); })
    .bindSheet($$this.showNote, this.noteSheet(), {
      height: SheetSize.FIT_CONTENT, backgroundColor: this.scheme.surface
    })
  }

  /**
   * 章节弹层内容。`episodeId` / `chaptersUrl` 由组件自己带 —— 弹层开着时自动续播换集,
   * `@Watch` 会重新取这一集的章表;点一章就跳过去并收起弹层(与 Android 同行为)。
   */
  @Builder
  chapterSheet() {
    ChapterSheetView({
      arcEnabled: $arcEnabled,
      scheme: this.scheme,
      fontScale: this.fontScale,
      store: this.chapters,
      episodeId: this.player.current === null ? '' : this.player.current.id,
      audioVersion: this.player.current === null ? '' : ResumeContext.version(this.player.current),
      chaptersUrl: this.player.current === null ? '' : this.player.current.chaptersUrl,
      clock: this.player.clock,
      onSeek: (ms: number) => {
        this.player.seekTo(ms);
        this.showChapters = false;
      }
    })
  }

  @Builder
  coverPage() {
    Stack() {
      // 水墨仅在"当前页可见且播放中"才流动
      InkWave({
        color: this.scheme.primary,
        animating: this.player.isPlaying && this.page === 0
      })
        .width('100%').height(300)
      if (isMusic(this.player.current)) {
        MusicRecord({ scheme: this.scheme }).scale({ x: 1.5, y: 1.5 })
      } else {
        Artwork({
        scheme: this.scheme,
        url: this.player.current === null ? '' : this.player.current.artworkUrl,
        channelUrl: this.player.current === null ? '' :
          channelArtwork(this.player.current.feedUrl, this.app.subscriptions.subscriptions),
        dim: 240, corner: 20
      })
      }
      if (!isMusic(this.player.current) && this.arcEnabled && this.page === 0 && this.player.current !== null &&
        !this.player.current.isLive && this.player.current.chaptersUrl &&
        this.chapters.alignedChapters(this.player.current).length > 0) {
        ChapterArc({ rows: this.chapters.alignedChapters(this.player.current), color: this.scheme.primary,
          duration: this.player.durationMs > 0 ? this.player.durationMs : this.player.current.durationSec * 1000,
          clock: this.player.clock })
      }
    }
    .width('100%').height('100%')
  }

  @Builder
  shownotePage() {
    Scroll() {
      Column({ space: 10 }) {
        Text(L.s('shownotes'))
          .fontSize(TypeScale.titleSmall * this.fontScale)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.scheme.onBackground)
        Text(this.noteText())
          .fontSize(TypeScale.body * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
          .lineHeight(22)
          .width('100%')
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding({ top: 6, bottom: 12 })
    }
    .scrollBar(BarState.Off)
    .width('100%').height('100%')
    .align(Alignment.Top)
  }

  /// 简介解析的记忆化缓存(**不能是 @State**:在 build 里赋值会触发再次重渲)。
  /// 只在换集时重解析。
  private noteId: string = '';
  private noteVal: string = '';

  /**
   * 节目简介纯文本。
   *
   * **必须缓存**:本页观察 player,而播放中 500ms 一次 tick 就会重渲一遍,
   * 原先每次重渲都把整段 HTML 重跑十道正则 —— 有些播客的 shownotes 有几十 KB,
   * 于是主线程每秒被占两次,轻则 CPU 长期高位(外部反馈的第 3 项),
   * 重则直接 THREAD_BLOCK_6S 卡死(第 1 项),连带点击与长按被丢弃(第 2 项)。
   * macOS 端早先已做过同样的「解析移出渲染路径」,鸿蒙这边漏了。
   */
  private noteText(): string {
    const e = this.player.current;
    if (e === null) return '';
    if (e.id !== this.noteId) {
      this.noteId = e.id;
      this.noteVal = htmlToText(e.description);
    }
    return this.noteVal.length > 0 ? this.noteVal : L.s('shownotes_empty');
  }

  /// 当前单集所属频道的 RSS 地址;没在播或该集没带 feedUrl 时是空串。
  /// 空串意味着到不了频道页(例如引导音频),此时频道名不可点。
  private currentFeedUrl(): string {
    if (isMusic(this.player.current)) return '';
    return this.player.current === null ? '' : this.player.current.feedUrl;
  }

  @Builder
  /**
   * 单集标题 + 频道名。**字体与间距对齐 Android 播放页**(`PlayerScreen.kt` 的同一块)。
   *
   * 逐项对齐过的差异,以及为什么:
   * - **字重用 Normal,不是 Medium。** Android 那边写的是 SemiBold,但 Android 的中文字体
   *   (Noto Sans CJK)在 600 这一档往往没有真字面、要合成或回落,**实际观感偏轻**;
   *   而 HarmonyOS Sans 有真的 Medium 字面,同样写 Medium 就明显比 Android 粗。
   *   要"看起来一样",这里就得比规格书上低一档 —— 照抄 SemiBold 只会更粗。
   * - **行高 28**:Material 3 的 titleLarge 是 22/28,鸿蒙这边原先没设行高,
   *   两行标题挤在一起,这是"更丑"的另一半原因。
   * - **频道名 14 而不是 12**:Android 用的是 bodyMedium(14sp),原先这里用 label(12)偏小。
   * - 间距:标题→频道名 6、频道名→进度条 20,都取 Android 的值。
   *
   * 页面左右内边距在 build() 里从 20 改成了 **24**(Android 是 `padding(horizontal = 24.dp)`)
   * —— 那是"贴边"的直接原因。
   */
  titleBlock() {
    Column({ space: 6 }) {
      Text(this.player.current === null ? '' : this.player.current.title)
        .fontSize(TypeScale.titleLarge * this.fontScale)
        .fontWeight(FontWeight.Normal)
        .lineHeight(28 * this.fontScale)
        .fontColor(this.scheme.onBackground)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .textAlign(TextAlign.Center)
        .width('100%')
      Text(this.player.current === null ? '' : this.player.current.podcastTitle +
        (Audius.valid(this.player.current.id) ? ' · Audius' : ''))
        .fontSize(TypeScale.body * this.fontScale)
        .fontColor(this.currentFeedUrl().length > 0 ? this.scheme.primary : this.scheme.onSurfaceVariant)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .textAlign(TextAlign.Center)
        .width('100%')
        .onClick(() => {
          const feed: string = this.currentFeedUrl();
          if (feed.length > 0) this.onOpenPodcast(feed);
        })
    }
    .width('100%')
    .margin({ bottom: 20 })
  }

  /**
   * 直播的「没有进度」一行:红点 + LIVE。高度与「进度条 + 两端时间」那一块相当,版面不跳
   * (与 Android `PlayerScreen.kt` 的 liveNoTimeline 分支同形)。
   */
  @Builder
  liveRow() {
    Row({ space: 8 }) {
      Circle().width(8).height(8).fill(this.scheme.error)
      Text(L.s('live_on_air'))
        .fontSize(TypeScale.labelLarge * this.fontScale)
        .fontColor(this.scheme.error)
    }
    .justifyContent(FlexAlign.Center)
    .width('100%')
    .height(48)
  }

  @Builder
  controls() {
    Column({ space: 10 }) {
      if (this.player.playbackError.length > 0) {
        Row({ space: 10 }) {
          Text(this.player.playbackError)
            .fontSize(TypeScale.label * this.fontScale)
            .fontColor(this.scheme.onSurfaceVariant)
          Button(L.s('action_retry'))
            .fontSize(TypeScale.caption * this.fontScale)
            .height(30)
            .backgroundColor(this.scheme.primaryContainer)
            .fontColor(this.scheme.onPrimary)
            .onClick(() => this.player.retry())
        }
        .justifyContent(FlexAlign.Center)
        .width('100%')
      }
      Row({ space: 22 }) {
        // 直播没有上一集/下一集,也没有可跳的时间轴:四颗键里只留主播放键
        this.iconBtn($r('sys.media.ohos_ic_public_play_last'), 22,
          () => !this.liveNoTimeline() && this.player.hasPrev,
          L.s(isMusic(this.player.current) ? 'music_prev_track' : 'a11y_prev'), () => this.player.previous())
        if (!this.liveNoTimeline() && !isMusic(this.player.current)) {
          this.skipBtn(false)
        }
        // 主播放键
        Stack() {
          Circle().width(72).height(72).fill(this.scheme.primaryContainer)
          if (this.player.loading || this.player.buffering) {
            LoadingProgress().width(30).height(30).color(this.scheme.onPrimary)
          } else {
            Image(this.player.isPlaying ? $r('sys.media.ohos_ic_public_pause') : $r('sys.media.ohos_ic_public_play'))
              .width(32).height(32).fillColor(this.scheme.onPrimary)
          }
        }
        .width(72).height(72)
        .accessibilityText(L.s(this.player.isPlaying ? 'a11y_pause' : 'a11y_play'))
        .onClick(() => this.player.togglePlayPause())
        if (!this.liveNoTimeline() && !isMusic(this.player.current)) {
          this.skipBtn(true)
        }
        this.iconBtn($r('sys.media.ohos_ic_public_play_next'), 22,
          () => !this.liveNoTimeline() && this.player.hasNext,
          L.s(isMusic(this.player.current) ? 'music_next_track' : 'a11y_next'), () => this.player.next())
      }
      .justifyContent(FlexAlign.Center)
      .width('100%')
    }
    .width('100%')
    .margin({ top: 10 })
  }

  /**
   * 上一集 / 下一集。**`enabledOf` 必须是闭包,不能是布尔值参数** —— 与 `iconAction`
   * 那处同一个坑(见 H29),但这里的症状更重,而且是真机量出来的(见 H145):
   * 值参数冻结在**首次渲染**那一刻,冷启动时队列里只有当前这一集、`hasPrev=false`,
   * 于是按了「下一集」换到第二集之后,「上一集」仍然是暗的、点下去 `if (enabled)` 直接吃掉,
   * 用户看到的就是「播到第二集了却按不动上一集」。
   * 闭包在 builder 体里被调用时才读 `this.player.hasPrev`,那次读会登记依赖,所以既亮得对、
   * 也按得动。标签 `label` 是静态的,继续按值传(动态标签要留在渲染处,见 `iconAction` 注释)。
   */
  @Builder
  iconBtn(icon: Resource, size: number, enabledOf: () => boolean, label: string, action: () => void) {
    Image(icon)
      .width(size).height(size)
      .fillColor(enabledOf() ? this.scheme.onBackground : withAlpha(this.scheme.onSurfaceVariant, 0.35))
      .accessibilityText(label)
      .onClick(() => { if (enabledOf()) action(); })
  }

  /// 快退/快进:秒数标在图标下方(与 Android 一致的信息密度)。
  @Builder
  skipBtn(forward: boolean) {
    Column({ space: 1 }) {
      Image(forward ? $r('sys.media.ohos_ic_public_play_next') : $r('sys.media.ohos_ic_public_play_last'))
        .width(19).height(19)
        .fillColor(this.scheme.onSurfaceVariant)
        // 标签带秒数,与 Android `SkipButton` 同一句文案;下方那枚秒数 Text 照旧由系统读。
        .accessibilityText(forward
          ? L.f('a11y_skip_fwd', this.settings.skipForwardSec)
          : L.f('a11y_skip_back', this.settings.skipBackSec))
      Text(`${forward ? this.settings.skipForwardSec : this.settings.skipBackSec}`)
        .fontSize(9 * this.fontScale)
        .fontColor(this.scheme.onSurfaceVariant)
    }
    .onClick(() => {
      if (forward) this.player.skipForward(); else this.player.skipBackward();
    })
  }

  @Builder
  speedChip() {
    // 与 Android SpeedChip 一致:倍速数字 + 下拉小三角,强调色
    // 数字走 `formatDecimal` 而不是模板串 —— 法/西语区小数该用逗号,与 Android 同口径(见 H160)
    Row({ space: 2 }) {
      Text(`${formatDecimal(this.player.speed)}×`)
        .fontSize(TypeScale.caption * this.fontScale)
        .fontColor(this.scheme.primary)
      Glyph({ symbol: Sym.down, dim: 14, color: this.scheme.primary })
    }
      .backgroundColor(withAlpha(this.scheme.onSurfaceVariant, 0.12))
      .padding({ left: 10, right: 8, top: 5, bottom: 5 })
      .borderRadius(12)
      .bindMenu(this.speedMenu())
  }

  @Builder
  speedMenu() {
    Menu() {
      ForEach(this.player.speedSteps, (s: number) => {
        MenuItem({ content: `${formatDecimal(s)}×` })
          .onClick(() => this.player.setSpeed(s))
      }, (s: number) => `${s}`)
    }
  }

  @Builder
  /// 睡眠定时。与 Android `SleepChip` 一致:**药丸形,图标 + 文字**
  /// (剩余时间 / 「本集」/ 「睡眠」),激活时整体转强调色。原先只有一枚裸月亮图标。
  sleepChip() {
    Row({ space: 4 }) {
      Glyph({ symbol: Sym.sleep, dim: 18, color: this.sleepTint() })
        .accessibilityText(L.s('sleep'))
      if (this.player.sleepTimed) {
        // 倒计时那一格是本页唯一每秒变的量,交给它自己按秒轮询 —— 
        // 数值在非观察的 clock 里,挂在本页会带着整棵播放页每秒重建(H64)
        SleepCountdownText({
          color: this.sleepTint(),
          fontSize: TypeScale.caption * this.fontScale,
          running: true,
          clock: this.player.clock,
        })
      } else {
        Text(this.player.sleepEndOfEpisode ? L.s('sleep_current') : L.s('sleep'))
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.sleepTint())
      }
    }
    .padding({ left: 10, right: 10, top: 5, bottom: 5 })
    .backgroundColor(withAlpha(this.scheme.onSurfaceVariant, 0.12))
    .borderRadius(20)
    .alignItems(VerticalAlign.Center)
    .bindMenu(this.sleepMenu())
    .bindContentCover($$this.night, this.nightPlayer(), { modalTransition: ModalTransition.NONE })
  }

  private sleepActive(): boolean {
    return this.player.sleepTimed || this.player.sleepEndOfEpisode;
  }

  private sleepTint(): string {
    return this.sleepActive() ? this.scheme.primary : this.scheme.onSurfaceVariant;
  }

  @Builder
  nightPlayer() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor('#0C0B0A')
        .onClick(() => { this.night = false; })
      Scroll() {
        Column({ space: 24 }) {
          if (this.player.sleepTimed) {
            SleepCountdownText({ color: '#EDC58C', fontSize: 58, running: true, clock: this.player.clock })
          } else {
            Text(L.s(this.player.sleepEndOfEpisode ? 'night_end' : 'night_stop'))
              .fontSize(24).fontColor('#EDC58C')
          }
          if (this.sleepActive()) {
            Button(L.s(this.player.isPlaying ? 'night_pause' : 'night_play'))
              .height(72).fontColor('#EDC58C').backgroundColor('#30281D')
              .onClick(() => this.player.togglePlayPause())
            Row({ space: 12 }) {
              if (this.player.current?.isLive !== true) {
                Button(L.s('night_back')).height(48).fontColor('#EDC58C').backgroundColor('#30281D')
                  .onClick(() => this.player.seekBy(-10000))
              }
              if (this.player.sleepTimed) {
                Button(L.s('night_add')).height(48).fontColor('#EDC58C').backgroundColor('#30281D')
                  .onClick(() => this.player.extendSleep())
              }
            }
          }
          Button(L.s('night_exit')).height(48).fontColor('#EDC58C').backgroundColor('#0C0B0A')
            .onClick(() => { this.night = false; })
        }.padding(18)
      }.scrollBar(BarState.Off).hitTestBehavior(HitTestMode.Transparent)
    }.width('100%').height('100%').backgroundColor('#0C0B0A')
  }

  @Builder
  sleepMenu() {
    Menu() {
      if (this.sleepActive()) {
        MenuItem({ content: L.s('night_open') })
          .contentFont(this.menuFont()).contentFontColor(this.scheme.primary)
          .onClick(() => { this.night = true; })
      }
      ForEach(this.sleepMinutes, (m: number) => {
        MenuItem({ content: L.f('dur_m', m) })
          .contentFont(this.menuFont()).contentFontColor(this.scheme.onSurface)
          .onClick(() => this.player.setSleepTimer(m))
      }, (m: number) => `${m}`)
      if (this.player.current?.isLive !== true && !isMusic(this.player.current)) {
        MenuItem({ content: L.s('sleep_end_of_episode') })
          .contentFont(this.menuFont()).contentFontColor(this.scheme.onSurface)
          .onClick(() => this.player.setSleepEndOfEpisode())
      }
      MenuItem({ content: L.s('sleep_off') })
        .contentFont(this.menuFont()).contentFontColor(this.scheme.onSurface)
        .onClick(() => this.player.cancelSleep())
    }
    .backgroundColor(this.scheme.surface)
    .radius(12)
  }

  /**
   * 一个图标动作。
   *
   * **视觉盒子必须贴紧图标本身,不能套透明的 40×40 盒**:顶栏里混了两种元素 ——
   * 纯图标(透明背景)和药丸(有背景色)。若给图标套 40 宽的透明盒,可见间距就变成三种:
   * 图标↔图标 = space + 两侧各约 9.5 的透明内缩、药丸↔药丸 = space、图标↔药丸 = 居中值,
   * 看起来就是"倍速和睡眠挨得近、别的散得开"。
   *
   * 所以布局尺寸就用图标尺寸,间距**统一交给 Row 的 space**;点击区域改用
   * `responseRegion` 单独外扩(它只影响命中测试、不参与布局),这样既整齐又好点。
   */
  /**
   * nudge:抵掉该字形墨迹相对字形盒的内缩量(见上方注释)。只对需要的一侧生效。
   *
   * **symbol / color 必须是闭包,不能是值参数**:`@Builder` 的值参数只求值一次,
   * 状态变化不会重新求值(踩过两次,见 H29)。此前收藏心形与队列图标就是把
   * `isFav() ? Sym.favorite : Sym.favoriteOff` 当值传进来 —— 点一下 store 确实变了、
   * 页面也重渲了,但图标被冻结在初始值,颜色永远不动,表现就是平台复核说的
   * 「收藏按钮点击无响应」。闭包必须一路传到渲染那一层才有效。
   *
   * 命中区宽度取 21 + 14 = 35(图标宽 + Row 的 space),即向两侧各外扩 7 —— **刚好填满
   * 半个间距、不与相邻图标重叠**。先前用 43 宽,相邻两个的命中区互相压 8vp,
   * 重叠处由后一个兄弟节点吃掉点击,小目标更难点中。
   *
   * `label` 是**值参数**(只求值一次,见上面 symbol/color 那条),所以只给**静态**标签用它 ——
   * 会随状态变的标签(收藏心、播放/暂停)一律留在各自的渲染处直接写,不进这个 builder。
   */
  @Builder
  iconAction(symbolOf: () => Resource, colorOf: () => ResourceColor, label: string,
             nudgeL: number, nudgeR: number, action: () => void) {
    Glyph({ symbol: symbolOf(), dim: 21, color: colorOf() })
      .margin({ left: nudgeL, right: nudgeR })
      .responseRegion({ x: -7, y: -11, width: 35, height: 43 })
      .accessibilityText(label)
      .onClick(action)
  }

  @Builder
  shortcutMenu() {
    Menu() {
      if (!isMusic(this.player.current)) {
        if (this.settings.stampShortcut) {
          MenuItem({ content: L.s('queue_title') }).onClick(() => this.onOpenQueue())
        } else {
          MenuItem({ content: this.currentSeal().length > 0 ? L.s('stamp_edit') : L.s('stamp_add') })
            .onClick(() => { this.showSeals = true; })
        }
        MenuItem({ content: this.settings.stampShortcut ? L.s('player_pin_queue') : L.s('player_pin_stamp') })
          .onClick(() => this.settings.setStampShortcut(!this.settings.stampShortcut))
      }
      MenuItem({ content: L.s('a11y_close_player') }).onClick(() => this.onClose())
    }
  }

  @Builder
  musicActions() {
    Row() {
      this.actionCol(Sym.share, L.s('music_share'), L.s('music_share'), () => {
        this.sharedSong = new MusicShare(this.player.current);
        this.showMusicShare = true;
      })
      this.actionCol(Sym.queue, L.s('music_queue'), L.s('music_queue'), () => this.onOpenQueue())
    }.width('100%').justifyContent(FlexAlign.SpaceEvenly).margin({ top: 10 })
      .bindSheet($$this.showMusicShare, this.musicPreview(), { showClose: false,
        height: SheetSize.LARGE, backgroundColor: this.scheme.surface
      })
  }

  @Builder
  musicPreview() {
    Stack() {
      MusicShareCard({ scheme: Theme.scheme(2, 0, true), song: this.sharedSong, branded: this.musicBranded })
        .id(this.musicBranded ? 'song-credit' : 'song-card').position({ x: -2000, y: 0 })
      SharePreview({ scheme: this.scheme, title: L.s(this.sharedSong.lyrics.length > 0 ? 'music_share_lyrics' : 'music_share'),
        caption: this.sharedSong.caption,
        render: (branded: boolean) => this.musicPNG(branded), close: () => { this.showMusicShare = false; } })
    }.width('100%').height('100%')
  }

  private async musicPNG(branded: boolean): Promise<string | null> {
    this.musicBranded = branded;
    await new Promise<void>((resolve: () => void) => setTimeout(resolve, 64));
    if (!this.showMusicShare) return null;
    const ui = this.getUIContext();
    const ctx = ui.getHostContext() as common.UIAbilityContext;
    return await snapshotToPng(ui, ctx, branded ? 'song-credit' : 'song-card',
      this.sharedSong.lyrics.length > 0 ? 'reverb-lyrics.png' : 'reverb-song.png');
  }

  @Builder
  episodeActions() {
    Row() {
      this.actionCol(Sym.share, L.s('clip_share'), L.s('clip_share'), () => {
        if (this.player.current === null || this.exportingMoment) return;
        this.momentEpisode = this.player.current;
        this.momentPosMs = this.player.positionMs;
        this.postLink = false;
        this.postBranded = true;
        this.editingPost = false;
        this.postDraft = '';
        this.publicLink = postcardLink(this.momentEpisode, this.app.subscriptions.subscriptions,
          (url: string) => this.app.repository.authStore.headerForUrl(url) !== null);
        this.momentHint = '';
        this.showMoment = true;
      })
      this.actionCol(Sym.note, L.s('action_note'), L.s('action_note'), () => {
        // 就在这一行取位置:下面两句都要跨一个异步渲染才落地,晚取就不是"这一秒"了
        const e = this.player.current;
        if (e === null) return;
        const draft = this.app.noteDrafts.open(e.id, this.player.positionMs);
        this.notePosMs = draft.positionMs;
        this.noteEpisode = e;
        this.noteDraft = draft.text;
        this.showNote = true;
      })
      if (!this.settings.stampShortcut) {
        this.actionCol(Sym.queue, L.s('queue_title'), L.s('queue_title'), () => this.onOpenQueue())
      } else {
        // 盖章的着色与无障碍文案都随"这一集有没有章"变,所以不能走 `actionCol`
        // —— `@Builder` 的值参数只求值一次,状态变了也不会重算(见 `iconAction` 的 H29 注)。
        Column({ space: 3 }) {
          // 图标必须走 `Glyph`(SymbolGlyph):`GlyphImage` 是给 `sys.media` 位图用的,
          // 拿它画 `sys.symbol.*` 不报错、也不出图 —— 第一版就这么写,真机上只剩四个字(见 H288)。
          Glyph({
            symbol: Sym.seal, dim: 22,
            color: this.currentSeal().length > 0 ? this.scheme.primary : this.scheme.onSurfaceVariant
          })
          Text(L.s('action_stamp'))
            .fontSize(TypeScale.caption * this.fontScale)
            .fontColor(this.currentSeal().length > 0 ? this.scheme.primary : this.scheme.onSurfaceVariant)
        }
        .padding({ left: 10, right: 10, top: 4, bottom: 4 })
        .borderRadius(12)
        .accessibilityText(this.currentSeal().length > 0 ? L.s('stamp_edit') : L.s('stamp_add'))
        .onClick(() => { this.showSeals = true; })
      }
    }
    .width('100%')
    .justifyContent(FlexAlign.SpaceEvenly)
    .margin({ top: 10 })
    .bindSheet($$this.showSeals, this.sealSheet(), { height: 330 })
  }

  /// 动作排里的一格(图标 + 短标签)。标签是静态的,按值传不会冻结出错(见 `episodeActions`)。
  @Builder
  actionCol(icon: Resource, label: string, a11y: string, action: () => void) {
    Column({ space: 3 }) {
      Glyph({ symbol: icon, dim: 22, color: this.scheme.onSurfaceVariant })
      Text(label)
        .fontSize(TypeScale.caption * this.fontScale)
        .fontColor(this.scheme.onSurfaceVariant)
    }
    .padding({ left: 10, right: 10, top: 4, bottom: 4 })
    .borderRadius(12)
    .accessibilityText(a11y)
    .onClick(action)
  }

  /**
   * 溢出菜单项的字体。
   *
   * ArkUI 的 `MenuItem` 默认字号偏大、字重偏粗,三项摆在一起明显比 Android 那个菜单笨重。
   * Material 的 `DropdownMenuItem` 取 **labelLarge(14) 常规体**,这里对齐它。
   * (字体**家族**仍是各自系统字体 —— 不打包字体的话改不了,那是平台差异。)
   */
  private menuFont(): Font {
    return { size: TypeScale.labelLarge * this.fontScale, weight: FontWeight.Normal };
  }

  private currentSeal(): string {
    const e = this.player.current;
    return e === null ? '' : this.stamps.sealFor(e.id);
  }

  @Builder
  sealSheet() {
    Column({ space: 14 }) {
      Text(L.s('seal_prompt'))
        .fontSize(TypeScale.titleSmall * this.fontScale)
        .fontColor(this.scheme.onBackground)
        .margin({ top: 16 })
      Grid() {
        ForEach(sealOptions(), (o: SealOption) => {
          GridItem() {
            Column({ space: 3 }) {
              Text(o.seal)
                .fontSize(24 * this.fontScale)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.currentSeal() === o.seal ? this.scheme.primary : this.scheme.onBackground)
              Text(o.label)
                .fontSize(TypeScale.caption * this.fontScale)
                .fontColor(this.scheme.onSurfaceVariant)
            }
            .width('100%').height(66)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(this.currentSeal() === o.seal
              ? withAlpha(this.scheme.primary, 0.18) : withAlpha(this.scheme.onSurfaceVariant, 0.10))
            .borderRadius(12)
            .onClick(() => {
              const e = this.player.current;
              if (e === null) return;
              if (this.currentSeal() === o.seal) this.stamps.remove(e.id);
              else this.stamps.set(e.id, o.seal, e.title, e.podcastTitle);
              this.showSeals = false;
            })
          }
        }, (o: SealOption) => o.seal)
      }.scrollBar(BarState.Off)
      .columnsTemplate('1fr 1fr 1fr')
      .columnsGap(10)
      .rowsGap(10)
      .height(226)
      .padding({ left: 20, right: 20 })
    }
    .width('100%')
    .backgroundColor(this.scheme.surface)
  }

  // 工具行固定；输入区按内容增高，达到上限后由 TextArea 内部滚动。
  @Builder
  noteSheet() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text(L.s('action_back'))
          .fontSize(TypeScale.labelLarge * this.fontScale).fontColor(this.scheme.onSurfaceVariant)
          .height(44).onClick(() => { this.showNote = false; })
        Text(formatTime(this.notePosMs)).layoutWeight(1).textAlign(TextAlign.Center)
          .fontSize(TypeScale.titleMedium * this.fontScale).fontFeature('"tnum" 1')
          .fontWeight(FontWeight.Medium).fontColor(this.scheme.primary)
        Button(L.s('action_save')).enabled(this.noteDraft.trim().length > 0)
          .fontSize(TypeScale.labelLarge * this.fontScale).fontColor(this.scheme.onPrimary)
          .backgroundColor(this.scheme.primary).onClick(() => this.saveNote())
      }.width('100%')
      TextArea({ placeholder: L.s('note_hint'), text: this.noteDraft })
        .accessibilityText(L.s('note_title'))
        .placeholderColor(this.scheme.onSurfaceVariant)
        .fontColor(this.scheme.onBackground)
        .fontSize(TypeScale.body * this.fontScale)
        .lineHeight(24 * this.fontScale).padding(12)
        .backgroundColor(withAlpha(this.scheme.onSurfaceVariant, 0.08))
        .borderRadius(10).width('100%')
        .constraintSize({ minHeight: Math.min(72 * this.fontScale + 24, this.pageHeight / 2),
          maxHeight: this.pageHeight / 2 })
        .onChange((v: string) => {
          this.noteDraft = v;
          if (this.noteEpisode !== null) this.app.updateDraft(this.noteEpisode.id, this.notePosMs, v);
        })
      Text(L.s('note_draft_local')).fontSize(TypeScale.caption * this.fontScale)
        .fontColor(this.scheme.onSurfaceVariant).width('100%')
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 8, bottom: 16 })
    .backgroundColor(this.scheme.surface)
  }

  private saveNote(): void {
    // 用**按下那一刻**冻住的集,而不是这里重新取 `player.current` —— 后者在弹层开着的时候
    // 可能已经接下一集了,那时批注会挂错集(见 noteEpisode 的注释)。
    const e = this.noteEpisode;
    if (e === null) {
      this.showNote = false;
      return;
    }
    // 夹时长、去空白、生成 id 都在 store 里(硬规矩 10);这里只管收摊。
    // **不给成功提示**:与 Android 同一判断 —— 结果就摆在音阁第 6 段的第一行,
    // 而播放页上那条 hint 是给"看不见结果"的动作(存图 / 分享)用的。
    if (this.app.notes.add(e, this.notePosMs, this.noteDraft, Date.now()).length === 0) return;
    this.app.updateDraft(e.id, this.notePosMs, '');
    this.noteEpisode = null;
    this.noteDraft = '';
    this.showNote = false;
  }

  @Builder
  momentPreview() {
    Scroll() {
      Column({ space: 16 }) {
        Button(L.s(this.editingPost ? 'post_front' : 'post_flip')).width('86%')
          .backgroundColor(this.scheme.surfaceVariant).fontColor(this.scheme.primary)
          .enabled(!this.exportingMoment && postcardText(this.postDraft).length <= 80)
          .onClick(() => { this.editingPost = !this.editingPost; })
        if (this.editingPost) {
          TextArea({ text: this.postDraft, placeholder: L.s('post_write') }).width('86%').height(112)
            .onChange((value: string) => { this.postDraft = value; })
          if (postcardText(this.postDraft).length > 80) {
            Text(L.s('post_excerpt')).fontColor(this.scheme.primary)
          }
          if (this.publicLink.length > 0) {
            Row({ space: 12 }) {
              Text(L.s('post_link')).fontColor(this.scheme.onBackground)
              Toggle({ type: ToggleType.Switch, isOn: this.postLink })
                .onChange((value: boolean) => { this.postLink = value; })
            }
            Text(this.publicLink).fontSize(12).fontColor(this.scheme.onSurfaceVariant)
          } else {
            Text(L.s('post_none')).fontColor(this.scheme.onSurfaceVariant)
          }
          if (this.postNotes().length > 0) {
            Text(L.s('post_note')).fontColor(this.scheme.primary)
            ForEach(this.postNotes(), (note: EpisodeNote) => {
              Text(note.text).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('86%').padding(12).fontColor(this.scheme.onBackground)
                .onClick(() => { this.postDraft = note.text; })
            }, (note: EpisodeNote) => note.noteId)
          }
        } else if (this.momentEpisode !== null) {
          MomentCard({
            scheme: this.scheme, fontScale: this.fontScale,
            channelUrl: channelArtwork(this.momentEpisode.feedUrl, this.app.subscriptions.subscriptions),
            episode: this.momentEpisode, positionMs: this.momentPosMs, words: postcardText(this.postDraft),
            branded: this.postBranded, link: this.postLink ? this.publicLink : ''
          }).id(this.postBranded ? 'reverb-moment-credit' : 'reverb-moment-card')
          ShareActions({ scheme: this.scheme, caption: this.postCaption(this.momentEpisode),
            busy: this.exportingMoment, branded: this.postBranded,
            onChange: (value: boolean) => { this.postBranded = value; },
            onImage: (save: boolean) => { this.exportMoment(save); } })
        }
        Button(L.s('action_cancel')).width('86%').backgroundColor(this.scheme.surfaceVariant).fontColor(this.scheme.primary).enabled(!this.exportingMoment)
          .onClick(() => { this.showMoment = false; })
      }.width('100%').padding({ top: 28, bottom: 28 })
    }.scrollBar(BarState.Off).width('100%')
  }

  private postCaption(ep: Episode): string {
    return [postcardText(this.postDraft), postcardText(ep.title), postcardText(ep.podcastTitle),
      formatTime(this.momentPosMs), this.postLink ? this.publicLink : '']
      .filter((s: string) => s.length > 0).join('\n');
  }

  private postNotes(): EpisodeNote[] {
    const ep = this.momentEpisode;
    if (!ep) return [];
    return this.notes.notes.filter((n: EpisodeNote) => n.episode.id === ep.id && n.episode.audioUrl === ep.audioUrl);
  }

  private async exportMoment(save: boolean): Promise<void> {
    if (this.exportingMoment || !this.showMoment || this.momentEpisode === null) return;
    this.exportingMoment = true;
    const ui = this.getUIContext();
    const ctx = ui.getHostContext() as common.UIAbilityContext;
    try {
      const png = await snapshotToPng(ui, ctx, this.postBranded ? 'reverb-moment-credit' : 'reverb-moment-card', 'reverb-moment.png',
        this.settings.thirdPartyContentEnabled);
      if (!this.showMoment) return;
      if (png === null) {
        this.momentHint = L.s('moment_failed');
      } else if (save) {
        const ok = await saveToGallery(ctx, png);
        this.momentHint = ok ? L.s('moment_saved') : L.s('moment_saved_partial');
      } else if (!await Files.shareImage(ctx, L.s('clip_share'), png)) {
        this.momentHint = L.s('moment_failed');
      }
    } catch {
      this.momentHint = L.s('moment_failed');
    } finally {
      this.showMoment = false;
      this.exportingMoment = false;
    }
  }

  @Builder
  favoriteChip() {
    // 心形衬一枚 surfaceVariant 圆底(36 见方、心 20),与 Android `FavoriteButton` 同一形态。
    Stack() {
      Circle()
        .width(36).height(36)
        .fill(this.scheme.surfaceVariant)
      Glyph({
        symbol: this.isFav() ? Sym.favorite : Sym.favoriteOff, dim: 20,
        color: this.isFav() ? this.scheme.primary : this.scheme.onSurfaceVariant
      })
    }
    .width(36).height(36)
    .accessibilityText(L.s(this.isFav() ? 'a11y_unfavorite' : 'a11y_favorite'))
    .onClick(() => {
      const e = this.player.current;
      if (e !== null) this.favorites.toggle(e);
    })
  }

  private isFav(): boolean {
    const e = this.player.current;
    return e === null ? false : this.favorites.isFavorite(e.id);
  }
}
