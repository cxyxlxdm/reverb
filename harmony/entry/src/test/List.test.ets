import settingSearchTest from "./SettingSearch.test";
import postcardTest from './Postcard.test';
import navigationLayoutTest from './NavigationLayout.test';
import replayPlanTest from "./ReplayPlan.test";
import timeBudgetTest from "./TimeBudget.test";
import noteDraftsTest from './NoteDrafts.test';
import navGeometryTest from './NavGeometry.test';
import themeContrastTest from './ThemeContrast.test';
import queueContextTest from './QueueContext.test';
import audiusTest from './Audius.test';
import dateParseTest from './DateParse.test';
import htmlTextTest from './HtmlText.test';
import feedGuardTest from './FeedGuard.test';
import liveStreamTest from './LiveStream.test';
import feedAliasResolverTest from './FeedAliasResolver.test';
import transcriptViewportTest from './TranscriptViewport.test';
import transcriptLinesTest from './TranscriptLines.test';
import chaptersTest from './Chapters.test';
import transcriptSearchExportTest from './TranscriptSearchExport.test';
import senseVoiceTextTest from './SenseVoiceText.test';
import lanSyncLiveTest from './LanSyncLive.test';
import radioStationsTest from './RadioStations.test';
import catalogRegionTest from './CatalogRegion.test';
import contentGateTest from './ContentGate.test';
import bilibiliFollowingTest from './BilibiliFollowing.test';
import bilibiliWbiTest from './BilibiliWbi.test';
import localMusicTest from './LocalMusic.test';
import translationTest from './Translation.test';

/**
 * 本地单测入口。`hvigorw test` 会生成 `.test/testability/pages/Index.ets`,
 * 它 import 的就是这个默认导出。
 *
 * 只测**纯逻辑**(不碰 UI、不发网络请求):时间解析、HTML 清洗、逐字稿时间轴不变式。
 * 界面与播放链路要真机跑,不在这里假装覆盖。
 */
export default function testsuite(): void {
  settingSearchTest();
  dateParseTest();
  htmlTextTest();
  feedGuardTest();
  liveStreamTest();
  feedAliasResolverTest();
  transcriptViewportTest();
  transcriptLinesTest();
  chaptersTest();
  noteDraftsTest();
  replayPlanTest();
  timeBudgetTest();
  transcriptSearchExportTest();
  senseVoiceTextTest();
  lanSyncLiveTest();
  radioStationsTest();
  catalogRegionTest();
  contentGateTest();
  bilibiliFollowingTest();
  bilibiliWbiTest();
  localMusicTest();
  audiusTest();
  translationTest();
  postcardTest();
  navigationLayoutTest(); navGeometryTest();
  themeContrastTest();
  queueContextTest();
}
