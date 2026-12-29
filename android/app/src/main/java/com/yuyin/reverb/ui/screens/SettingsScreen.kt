package com.yuyin.reverb.ui.screens

import android.app.Activity
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.draw.alpha
import com.yuyin.reverb.data.model.GuideEpisode
import com.yuyin.reverb.ui.screens.Preference.*
import android.widget.Toast
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.foundation.selection.toggleable
import androidx.compose.ui.semantics.Role
import androidx.compose.foundation.layout.heightIn
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.Manifest
import android.os.Build
import android.content.pm.PackageManager
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.core.content.ContextCompat
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material3.Icon
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.AppContainer
import com.yuyin.reverb.BuildConfig
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.assets.ModelCatalog
import com.yuyin.reverb.data.assets.ModelStore
import com.yuyin.reverb.playback.translate.TranslationDirection
import com.yuyin.reverb.data.local.BackupManager
import com.yuyin.reverb.data.local.SettingsStore
import com.yuyin.reverb.data.model.Podcast
import com.yuyin.reverb.data.remote.OpmlSupport
import com.yuyin.reverb.playback.DownloadManager
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.playback.RadioStation
import com.yuyin.reverb.widget.ReverbWidgetProvider
import com.yuyin.reverb.playback.asr.AsrFactory
import com.yuyin.reverb.ui.REGION_OPTIONS
import com.yuyin.reverb.update.UpdateSettingRow
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

private enum class Dlg { NONE, REGION, THEME, FONT, ACCENT, SPEED, SKIP_BACK, SKIP_FWD, LANGUAGE, SPEECH_LANGUAGE, RADIO }

// 字号的四档**倍率**不在这里了:它下移到了 `SettingsStore.FONT_SCALES`,因为备份读写
// 也要在同一份表上做「倍率 ↔ 下标」换算(那是数据口径,不该依赖本文件)。下面这张标签表
// 与那张倍率表**按下标对齐**,任一端加一档必须两边同改,并且鸿蒙那份也要跟上。
private val FONT_LABEL_RES = listOf(R.string.font_small, R.string.font_normal, R.string.font_large, R.string.font_xlarge)
private val THEME_LABEL_RES = listOf(R.string.theme_system, R.string.theme_light, R.string.theme_dark, R.string.theme_white)
private val ACCENT_LABEL_RES = listOf(R.string.accent_celadon, R.string.accent_blue, R.string.accent_red, R.string.accent_green)
internal val SPEED_VALUES = listOf(0.8f, 1.0f, 1.25f, 1.5f, 1.75f, 2.0f)
private val SKIP_BACK_OPTIONS = listOf(5, 10, 15, 30)
private val SKIP_FWD_OPTIONS = listOf(15, 30, 45, 60)
private val LANG_TAGS = listOf("", "zh-CN", "zh-TW", "en", "fr", "es")

@Composable
fun SettingsScreen(
    onBack: () -> Unit,
    onOpenAbout: () -> Unit,
    openDestination: (String) -> Unit,
    editNavigation: () -> Unit,
    onOpenLicenses: () -> Unit
) {
    val context = LocalContext.current
    val container = (context.applicationContext as ReverbApp).container
    val settings = container.settingsStore
    val regionStore = container.regionStore
    val scope = rememberCoroutineScope()

    val themeMode by settings.themeMode.collectAsStateWithLifecycle()
    val fontScale by settings.fontScale.collectAsStateWithLifecycle()
    val accentIndex by settings.accentIndex.collectAsStateWithLifecycle()
    val allowCellular by settings.allowCellularDownload.collectAsStateWithLifecycle()
    val updatesEnabled by settings.updatesEnabled.collectAsStateWithLifecycle()
    val defaultSpeed by settings.defaultSpeed.collectAsStateWithLifecycle()
    val skipBack by settings.skipBackSec.collectAsStateWithLifecycle()
    val skipFwd by settings.skipForwardSec.collectAsStateWithLifecycle()
    val language by settings.language.collectAsStateWithLifecycle()
    val speechLanguage by settings.transcriptLanguage.collectAsStateWithLifecycle()
    val transcriptionEnabled by settings.transcriptionEnabled.collectAsStateWithLifecycle()
    val castEnabled by settings.castEnabled.collectAsStateWithLifecycle()
    val lanSyncEnabled by settings.lanSyncEnabled.collectAsStateWithLifecycle()
    val thirdPartyContentEnabled by settings.thirdPartyContentEnabled.collectAsStateWithLifecycle()
    val wordHighlight by settings.wordHighlight.collectAsStateWithLifecycle()
    val contextualRadio by settings.contextualRadio.collectAsStateWithLifecycle()
    // 离线语音模型的状态(已下载 / 未下载 / 进度)。1.1.2 起模型按需下载,这一行只是管理入口。
    val modelStatus by container.modelStore.status.collectAsStateWithLifecycle()
    // 端侧翻译模型(1.1.7):两个方向各自一份，独立下载、独立删除。
    val enZhStore = container.translationEngine.store(TranslationDirection.EN_ZH)
    val zhEnStore = container.translationEngine.store(TranslationDirection.ZH_EN)
    val enZhStatus by enZhStore.status.collectAsStateWithLifecycle()
    val zhEnStatus by zhEnStore.status.collectAsStateWithLifecycle()
    val regionOverride by regionStore.override.collectAsStateWithLifecycle()
    // 2026-12-04:不再向商店提交包,「开启三方内容就屏蔽自动/港澳台」的合规妥协取消,
    // 地区选项始终完整、与其它三端一致。thirdPartyContentEnabled 仍用于封面等其它门控。
    val regionChoices = REGION_OPTIONS

    // 通知权限同理:**只在用户主动开启「订阅更新提醒」时**申请,授权成功才落地开关并排任务。
    // 原先是在 ReverbRoot 里启动即无条件弹,既与隐私政策的表述不符,也属于
    // "启动即申请非必要权限"。拒绝授权则开关保持关闭 —— 拿不到通知权限,这个功能没有意义。
    val notifyLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        settings.setUpdatesEnabled(granted)
        if (granted) ReverbApp.scheduleFeedUpdates(context) else ReverbApp.cancelFeedUpdates(context)
    }

    // 语言显示名：跟随系统本地化，其余为各自母语写法
    val langLabels = listOf(
        stringResource(R.string.lang_system), "简体中文", "繁體中文", "English", "Français", "Español"
    )

    val speechLabels = listOf(stringResource(R.string.pref_asr_default), "普通话", "English", "日本語", "한국어", "粵語")
    val speechIndex = SettingsStore.TRANSCRIPT_LANGUAGES.indexOf(speechLanguage).coerceAtLeast(0)
    val speechSupported = AsrFactory.supports(
        com.yuyin.reverb.data.local.TranscriptStore.localeFor(speechLanguage.ifEmpty { language })
    )
    var dlg by remember { mutableStateOf(Dlg.NONE) }

    /**
     * 切语言要重建 Activity(字符串资源按新 Locale 重新解析),但**不能**在弹窗的点击回调里
     * 同步 `recreate()`。那一刻 ChoiceDialog 自己的窗口还挂着,销毁 Activity 会把它留在一个
     * 已经没有主人的窗口上:系统先拿不到焦点窗口,5 秒后判
     * `Input dispatching timed out (Application does not have a focused window)` —— 一个
     * 看起来像卡死的 ANR(实测 1.0.7 与 1.0.8 的开发包都复现过,见 H257)。
     *
     * 所以这里只记一个「待重建」,等弹窗这一帧真正撤掉之后再动手。
     */
    var languageRecreate by remember { mutableStateOf(false) }
    if (languageRecreate) {
        LaunchedEffect(Unit) {
            // 第一帧:重组把 ChoiceDialog 摘掉,它的窗口在这一帧 dismiss;
            // 第二帧:让 WindowManager 把这条移除命令处理完,再销毁 Activity。
            withFrameNanos { }
            withFrameNanos { }
            languageRecreate = false
            (context as? Activity)?.recreate()
        }
    }

    var confirmCache by remember { mutableStateOf(false) }
    var confirmDownloads by remember { mutableStateOf(false) }
    var clearingDownloads by remember { mutableStateOf(false) }
    var confirmHistory by remember { mutableStateOf(false) }
    var confirmClearLog by remember { mutableStateOf(false) }
    // 删模型要确认一次:重下是 228 MB,误触的代价太大(而且多半是在蜂窝上误触)
    var confirmModelDelete by remember { mutableStateOf(false) }
    // 删翻译模型同样要确认:重下是约 246 MB
    var confirmTranslateDelete by remember { mutableStateOf<TranslationDirection?>(null) }

    // 进设置页时重算一次模型状态。只比大小,不读几百 MB 算 sha(见 ModelStore.refresh)
    LaunchedEffect(Unit) {
        container.modelStore.refresh()
        enZhStore.refresh()
        zhEnStore.refresh()
    }

    var cacheUsage by remember { mutableStateOf<CacheUsage?>(null) }
    var cleaning by remember { mutableStateOf(false) }
    var logBytes by remember { mutableStateOf(-1L) }
    var refreshTick by remember { mutableStateOf(0) }
    var wrongFile by remember { mutableStateOf<List<String>?>(null) }
    var pendingFeeds by remember { mutableStateOf<List<String>?>(null) }
    val launchImport = rememberOpmlImport(pendingFeeds) { pendingFeeds = null }
    // 提示条:备份 / OPML / 日志三条导出与恢复共用同一个 AlertDialog(见下面 backupMsg?.let)。
    // 这一行必须排在 exportLauncher **之前** —— Kotlin 的 lambda 只能捕获已声明的局部变量,
    // 原先它声明在下面,是因为那时只有备份那两条回调引用它。
    var backupMsg by remember { mutableStateOf<String?>(null) }
    var backupDetails by remember { mutableStateOf<String?>(null) }
    var importDownloadCount by remember { mutableIntStateOf(0) }

    fun showBackupResult(title: Int, sections: Set<BackupManager.Section>) {
        val names = SECTION_ROWS.filter { it.first in sections }.joinToString(" · ") { context.getString(it.second) }
        backupDetails = names + "\n\n" + context.getString(
            if (BackupManager.Section.DOWNLOADS in sections) R.string.backup_scope else R.string.backup_no_downloads
        )
        backupMsg = context.getString(title)
    }

    // mime 用 `text/x-opml` 而不是 `application/xml`,是为了文件名。MediaProvider 在 insert 时
    // 会按 mime 的注册扩展名补后缀:传 `application/xml` 时它给 `reverb-subscriptions.opml`
    // 又追加了 `.xml`,真机落盘成 `reverb-subscriptions.opml.xml`(09:11 之前的那次导出实测)。
    // 而鸿蒙 `Files.saveText('reverb-subscriptions.opml', …)` 落的是干净的 `.opml`,
    // 这一行副标题写的是「可导入其他播客 App」,双重后缀正是那些 App 的文件过滤器会漏掉的样子。
    // `text/x-opml` 在两侧都安全:Android 的 MimeTypeMap 认不认它,结果都是不补后缀
    // —— 认得则扩展名正是 `opml`(名字已以它结尾,追加是空操作),不认则压根没有可补的扩展名。
    // 见 H158。同一格的两条教训:①SAF 的 mime 参与文件名生成,不只是过滤器;
    // ②这一行的提示(本轮才补)弹的是 `备份完成`,而产物名字是错的 —— 所以判据要看 `ls -l` 的文件名与字节数。
    val exportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("text/x-opml")
    ) { uri ->
        if (uri != null) scope.launch {
            val ok = exportOpml(context, container, uri)
            // 这一格原先成功失败都不出声 —— H142 判据④(失败必须出声)那轮只补了 share/mail 两条,
            // OPML 导出漏了;鸿蒙 SettingsPage.exportOpml 一直是两条提示都有,所以补的是 Android 这一侧,
            // 不是把鸿蒙改成静默。文案取 backup_done / backup_failed:这一行就在 sec_backup 段里,
            // 与「备份资料与设置」用同一个键(那一行也在 sec_backup 段里),不像 log_export 那样换成 saved_fail。
            backupMsg = context.getString(if (ok) R.string.backup_done else R.string.backup_failed)
        }
    }

    var backupExportOpen by remember { mutableStateOf(false) }
    // 局域网同步面板。打开时才创建控制器(container.lanSync 是 lazy),关闭即停止监听。
    var showLanSync by remember { mutableStateOf(false) }
    // Android 17(targetSdk 37)起「本地网络」是运行时权限:局域网同步的组播发现与
    // 47820 直连都要它,不加就是静默发现不到对端(没有异常,只有超时)。
    // 36 及以下系统里没有这条权限,`launch` 会立刻以 false 回调 —— 所以入口先按 SDK_INT
    // 分流,旧系统不弹、也不摆"去设置里允许"那句。
    val lanPermLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) showLanSync = true
        else backupMsg = context.getString(R.string.lan_perm_denied)
    }
    var backupExportSel by remember { mutableStateOf(BackupManager.Section.entries.toSet()) }
    var backupImportJson by remember { mutableStateOf<String?>(null) }
    var backupImportAvail by remember { mutableStateOf(emptySet<BackupManager.Section>()) }
    var backupImportSel by remember { mutableStateOf(emptySet<BackupManager.Section>()) }
    val backupExportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/json")
    ) { uri ->
        if (uri != null) scope.launch {
            val selected = backupExportSel
            val ok = writeTextViaSaf(context, uri) { BackupManager.build(container, selected) }
            if (ok) showBackupResult(R.string.backup_done, selected)
            else backupMsg = context.getString(R.string.backup_failed)
        }
    }
    val backupImportLauncher = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) scope.launch {
            val text = withContext(Dispatchers.IO) {
                runCatching { context.contentResolver.openInputStream(uri)?.bufferedReader()?.use { it.readText() } }.getOrNull()
            }
            val preview = withContext(Dispatchers.IO) { text?.let(BackupManager::preview) }
            if (text != null && preview != null && preview.sections.isNotEmpty()) {
                val avail = preview.sections
                importDownloadCount = preview.downloadCount
                backupImportJson = text; backupImportAvail = avail; backupImportSel = avail
            } else {
                wrongFile = withContext(Dispatchers.IO) {
                    text?.takeIf { it.trimStart().removePrefix("\uFEFF").trimStart().startsWith("<") }
                        ?.let(OpmlSupport::extractFeedUrls).orEmpty()
                }
            }
        }
    }

    val logExportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("text/plain")
    ) { uri ->
        // 与鸿蒙的 `log_export` 同一格:把日志落到用户选的位置。
        // 这条行此前只有鸿蒙有 —— 补齐方向是给 Android 加,**不是**把鸿蒙那条删掉。
        // 走 SAF 而不是复用 `shareLog` 的 cacheDir:后者只给了分享目标,用户手上没有文件。
        if (uri != null) scope.launch {
            val ok = writeTextViaSaf(context, uri) {
                com.yuyin.reverb.util.Logger.allText().ifBlank { "(暂无日志)" }
            }
            // 失败用 `saved_fail`(「保存失败」)而不是复用 `backup_failed`:这一行不在备份段里,
            // 弹一句「备份失败」会让人以为刚导出的备份坏了。
            backupMsg = context.getString(if (ok) R.string.log_done else R.string.saved_fail)
        }
    }

    val cacheStr = cacheUsage?.let { human(it.bytes.values.sum()) } ?: stringResource(R.string.size_calculating)

    var path by rememberSaveable { mutableStateOf(listOf(HOME)) }
    val page = path.last()
    fun navigate(destination: Preference) { path = path + destination }
    fun goBack() {
        if (path.size == 1) onBack() else path = path.dropLast(1)
    }
    val downloads by container.downloadStore.downloads.collectAsStateWithLifecycle()
    var dlBytes by remember(downloads) { mutableStateOf(if (downloads.isEmpty()) 0L else -1L) }
    val dlStr = when {
        dlBytes < 0 -> stringResource(R.string.size_calculating)
        dlBytes == 0L -> stringResource(R.string.pref_no_downloads)
        else -> stringResource(R.string.pref_download_size, downloads.size, human(dlBytes))
    }
    val canClearDownloads = dlBytes > 0 && downloads.isNotEmpty() && !clearingDownloads
    LaunchedEffect(downloads) { confirmDownloads = false }
    var modelBytes by remember { mutableStateOf(-1L) }
    // 只在模型状态切换时重算目录占用，避免每次下载进度更新都遍历缓存。
    LaunchedEffect(refreshTick, page, modelStatus::class, enZhStatus::class, zhEnStatus::class, downloads) {
        withContext(Dispatchers.IO) {
            val usage = CacheUsage.read(context, container)
            val downloaded = DownloadManager.usageBytes()
            val logs = com.yuyin.reverb.util.Logger.sizeBytes()
            val models = container.modelStore.usageBytes() + enZhStore.usageBytes() + zhEnStore.usageBytes()
            withContext(Dispatchers.Main) {
                cacheUsage = usage
                dlBytes = downloaded
                logBytes = logs
                modelBytes = models
            }
        }
    }
    val storage = cacheUsage?.let { usage ->
        if (minOf(dlBytes, modelBytes, logBytes) < 0L) null
        else StorageSummary(dlBytes, usage.bytes.values.sum(), modelBytes + logBytes)
    }
    val theme = stringResource(themeLabel(themeMode))
    val accent = stringResource(ACCENT_LABEL_RES.getOrElse(accentIndex) { ACCENT_LABEL_RES[0] })
    val enabled = stringResource(R.string.pref_on)
    val disabled = stringResource(R.string.pref_off)
    SettingsPanel(
        page, ::goBack, ::navigate, defaultSpeed, skipBack, skipFwd,
        selectSpeed = { settings.setDefaultSpeed(it); PlayerController.setSpeed(it) },
        selectSkip = { dlg = if (it) Dlg.SKIP_BACK else Dlg.SKIP_FWD },
        openDestination = openDestination,
        editNavigation = editNavigation,
        storage = storage
    ) { item ->
        val title = stringResource(item.title)
        when (item) {
            HOME, FIND -> Unit
            PLAYER -> PreferenceLink(item, Icons.Rounded.GraphicEq, speedLabel(defaultSpeed)) { navigate(item) }
            TEXT -> PreferenceLink(item, Icons.Rounded.Subtitles, if (transcriptionEnabled) speechLabels[speechIndex] else stringResource(R.string.pref_original)) {
                navigate(item)
            }
            NOTIFY -> PreferenceLink(item, Icons.Rounded.NotificationsNone, toggle = updatesEnabled) {
                val on = !updatesEnabled
                if (on && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                    ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
                    PackageManager.PERMISSION_GRANTED
                ) {
                    // 尚未授权:先征求通知权限,结果回调里再落地开关
                    notifyLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
                } else {
                    settings.setUpdatesEnabled(on)
                    if (on) ReverbApp.scheduleFeedUpdates(context) else ReverbApp.cancelFeedUpdates(context)
                }
            }
            APPEARANCE -> PreferenceLink(item, Icons.Rounded.Palette, "${theme.substringAfterLast(" · ")} · $accent") { navigate(item) }
            CONTENT -> PreferenceLink(item, Icons.Rounded.Tune) { navigate(item) }
            STORAGE -> PreferenceLink(item, Icons.Rounded.Download, storage?.let { human(it.total) }) { navigate(item) }
            MOVE, EXCHANGE -> SettingRow(
                title, subtitle = stringResource(if (item == MOVE) R.string.pref_move_tip else R.string.pref_opml_tip),
                trailing = { Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null) }
            ) { navigate(item) }
            BACKUP -> PreferenceLink(item, Icons.Rounded.Inventory2) { navigate(item) }
            LAN -> PreferenceLink(item, Icons.Rounded.Sync, if (lanSyncEnabled) enabled else disabled) { navigate(item) }
            LOG -> PreferenceLink(item, Icons.Rounded.ChatBubbleOutline) { navigate(item) }
            ABOUT -> PreferenceLink(item, Icons.Rounded.Info, BuildConfig.VERSION_NAME) { navigate(item) }
            MODELS -> PreferenceLink(item, Icons.Rounded.Memory, if (modelBytes < 0) null else human(modelBytes)) { navigate(item) }
            FILES -> if (dlBytes > 0) {
                PreferenceLink(item, Icons.Rounded.FolderOpen, dlStr) { navigate(item) }
            } else SettingRow(dlStr)
            PREVIEW -> PreferenceLink(item, Icons.Rounded.Description) { navigate(item) }
            MIX -> SettingRow(title, subtitle = stringResource(R.string.pref_mix_tip),
                value = stringResource(if (contextualRadio) R.string.pref_contextual else R.string.pref_random)) {
                dlg = Dlg.RADIO
            }
            GUIDE -> SettingRow(title, stringResource(R.string.guide_card_sub)) {
                PlayerController.play(GuideEpisode.get(context))
            }
            ABOUT_INFO -> SettingRow(title, onClick = onOpenAbout)
            ENABLE_LAN -> SettingSwitch(title, stringResource(R.string.set_lan_sync_sub), lanSyncEnabled) {
                settings.setLanSyncEnabled(it)
                if (!it) showLanSync = false
            }
            RADIO -> ModuleSwitch(title, "radio", stringResource(R.string.radio_station_hint))
            MUSIC_MODULE -> ModuleSwitch(title, "music")
            BILI_MODULE -> ModuleSwitch(title, "bilibili")
            CAST -> SettingSwitch(title, stringResource(R.string.pref_cast_tip), castEnabled) {
                settings.setCastEnabled(it)
                if (!it) container.cast.stop()
            }
            THIRD_PARTY -> SettingSwitch(title, stringResource(R.string.third_party_content_hint), thirdPartyContentEnabled) { on ->
                if (on) {
                    val selected = regionOverride?.lowercase()
                    if (selected.isNullOrBlank() || selected in setOf("hk", "tw", "mo")) {
                        // 先落地区再开开关:回调会立刻拉榜,反过来会让第一帧用旧地区发请求。
                        regionStore.setOverride("us")
                    }
                }
                settings.setThirdPartyContentEnabled(on)
                if (!on) {
                    RadioStation.stop()
                    if (PlayerController.current.value?.isOnlineMusic == true) PlayerController.close()
                }
                ReverbWidgetProvider.renderAll(context)
            }
            PAIR -> SettingRow(title, enabled = lanSyncEnabled) {
                val needLanPerm = Build.VERSION.SDK_INT >= 37 &&
                    ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_LOCAL_NETWORK) !=
                    PackageManager.PERMISSION_GRANTED
                if (needLanPerm) lanPermLauncher.launch(Manifest.permission.ACCESS_LOCAL_NETWORK)
                else showLanSync = true
            }
            REGION -> SettingRow(
                stringResource(R.string.set_region),
                value = stringResource(REGION_OPTIONS.firstOrNull { it.code == regionOverride }?.labelRes ?: R.string.region_auto)
            ) { dlg = Dlg.REGION }
            THEME -> SettingRow(stringResource(R.string.set_theme), value = stringResource(themeLabel(themeMode))) { dlg = Dlg.THEME }
            COLOR -> SettingRow(
                stringResource(R.string.set_accent),
                value = stringResource(ACCENT_LABEL_RES.getOrElse(accentIndex) { ACCENT_LABEL_RES[0] }),
                trailing = { ColorSwatch(accentColor(accentIndex)) }
            ) { dlg = Dlg.ACCENT }
            FONT -> SettingRow(stringResource(R.string.set_font), value = stringResource(FONT_LABEL_RES[SettingsStore.fontIndexFor(fontScale)])) { dlg = Dlg.FONT }
            LANGUAGE -> SettingRow(stringResource(R.string.set_language), value = langLabels[LANG_TAGS.indexOf(language).coerceAtLeast(0)]) { dlg = Dlg.LANGUAGE }
            SPECTRUM -> SpectrumPreference(settings)
            SPEED -> SettingRow(stringResource(R.string.set_default_speed), value = speedLabel(defaultSpeed)) { dlg = Dlg.SPEED }
            REWIND -> SettingRow(stringResource(R.string.set_skip_back), value = stringResource(R.string.unit_seconds, skipBack)) { dlg = Dlg.SKIP_BACK }
            FORWARD -> SettingRow(stringResource(R.string.set_skip_fwd), value = stringResource(R.string.unit_seconds, skipFwd)) { dlg = Dlg.SKIP_FWD }
            WIFI -> SettingSwitch(stringResource(R.string.set_wifi_only), stringResource(R.string.set_wifi_only_sub), checked = !allowCellular) {
                settings.setAllowCellularDownload(!it)
            }
            TRANSCRIBE -> SettingSwitch(
                title,
                stringResource(when {
                    !transcriptionEnabled -> R.string.pref_only_original
                    !speechSupported -> R.string.transcript_lang_unsupported
                    else -> R.string.set_transcription_sub
                }),
                checked = transcriptionEnabled
            ) { on ->
                container.transcriptStore.resetForPreferenceChange()
                settings.setTranscriptionEnabled(on)
            }
            ORIGINAL -> SettingRow(title, subtitle = stringResource(R.string.pref_original_tip))
            SPEECH_LANGUAGE -> SettingRow(title, value = speechLabels[speechIndex], enabled = transcriptionEnabled) {
                dlg = Dlg.SPEECH_LANGUAGE
            }
            HIGHLIGHT -> SettingSwitch(
                stringResource(R.string.set_word_highlight),
                stringResource(R.string.set_word_highlight_sub),
                checked = wordHighlight
            ) { on -> settings.setWordHighlight(on) }
            EN_ZH -> ModelRow(
                title = stringResource(R.string.translate_model_row_en_zh),
                status = enZhStatus,
                model = ModelCatalog.translateEnZh,
                bytes = remember(enZhStatus::class) { enZhStore.usageBytes() },
                onDelete = { confirmTranslateDelete = TranslationDirection.EN_ZH },
                onDownload = { scope.launch { enZhStore.ensure() } }
            )
            ZH_EN -> ModelRow(
                title = stringResource(R.string.translate_model_row_zh_en),
                status = zhEnStatus,
                model = ModelCatalog.translateZhEn,
                bytes = remember(zhEnStatus::class) { zhEnStore.usageBytes() },
                onDelete = { confirmTranslateDelete = TranslationDirection.ZH_EN },
                onDownload = { scope.launch { zhEnStore.ensure() } }
            )
            CACHE -> SettingRow(stringResource(R.string.set_clear_cache), stringResource(R.string.set_clear_cache_sub, cacheStr)) { confirmCache = true }
            CLEAR_FILES -> if (dlBytes > 0) {
                SettingRow(title, subtitle = dlStr, enabled = canClearDownloads) { confirmDownloads = true }
            } else SettingRow(dlStr)
            HISTORY -> SettingRow(stringResource(R.string.set_clear_history)) { confirmHistory = true }
            EXPORT_OPML -> SettingRow(stringResource(R.string.set_export_opml), stringResource(R.string.set_export_opml_sub)) {
                exportLauncher.launch("reverb-subscriptions.opml")
            }
            IMPORT_OPML -> SettingRow(stringResource(R.string.set_import_opml), stringResource(R.string.set_import_opml_sub)) {
                launchImport()
            }
            EXPORT -> SettingRow(stringResource(R.string.set_full_backup), stringResource(R.string.set_full_backup_sub)) { backupExportOpen = true }
            RESTORE -> SettingRow(stringResource(R.string.set_restore), stringResource(R.string.set_restore_sub)) { backupImportLauncher.launch(arrayOf("*/*")) }
            SHARE -> SettingRow(stringResource(R.string.set_share_log), stringResource(R.string.set_share_log_sub)) {
                scope.launch { shareLog(context) { msg -> backupMsg = msg } }
            }
            MAIL -> SettingRow(stringResource(R.string.set_mail_log), stringResource(R.string.set_mail_log_sub)) {
                scope.launch { mailLog(context) { msg -> backupMsg = msg } }
            }
            SAVE -> SettingRow(stringResource(R.string.log_export), onClick = { logExportLauncher.launch("reverb-log.txt") })
            CLEAR_LOG -> SettingRow(
                stringResource(R.string.set_clear_log),
                stringResource(R.string.log_size, if (logBytes < 0) stringResource(R.string.size_calculating) else human(logBytes))
            ) { confirmClearLog = true }
            PRIVACY -> SettingRow(
                stringResource(R.string.set_privacy),
                stringResource(R.string.set_privacy_sub)
            ) {
                runCatching {
                    context.startActivity(
                        android.content.Intent(
                            android.content.Intent.ACTION_VIEW,
                            android.net.Uri.parse(context.getString(R.string.privacy_url))
                        )
                    )
                }
            }
            LICENSES -> SettingRow(stringResource(R.string.set_licenses), onClick = onOpenLicenses)
            VERSION -> SettingRow(stringResource(R.string.set_version), value = BuildConfig.VERSION_NAME)
            UPDATE -> UpdateSettingRow()
            ASR -> ModelRow(
                title = title, status = modelStatus,
                model = ModelCatalog.asr,
                bytes = remember(modelStatus::class) { container.modelStore.usageBytes() },
                onDelete = { confirmModelDelete = true },
                onDownload = { scope.launch { container.modelStore.ensure() } },
                progressLabel = R.string.model_downloading
            )
        }
    }
    val dismiss = { dlg = Dlg.NONE }
    when (dlg) {
        Dlg.REGION -> ChoiceDialog(
            stringResource(R.string.dlg_region_title),
            regionChoices.map { stringResource(it.labelRes) },
            regionChoices.indexOfFirst { it.code == regionOverride }.coerceAtLeast(0),
            onPick = { i -> regionStore.setOverride(regionChoices[i].code); dlg = Dlg.NONE }, onDismiss = dismiss
        )
        Dlg.THEME -> ThemeChoiceDialog(themeMode,
            onPick = { i -> settings.setThemeMode(i); dlg = Dlg.NONE }, onDismiss = dismiss
        )
        Dlg.FONT -> ChoiceDialog(
            stringResource(R.string.dlg_font_title), FONT_LABEL_RES.map { stringResource(it) }, SettingsStore.fontIndexFor(fontScale),
            onPick = { i -> settings.setFontScale(SettingsStore.FONT_SCALES[i]); dlg = Dlg.NONE }, onDismiss = dismiss
        )
        Dlg.RADIO -> ChoiceDialog(
            stringResource(R.string.set_radio_mode),
            listOf(stringResource(R.string.pref_random), stringResource(R.string.pref_contextual)),
            if (contextualRadio) 1 else 0,
            onPick = { i -> settings.setContextualRadio(i == 1); dlg = Dlg.NONE }, onDismiss = dismiss
        )
        Dlg.ACCENT -> AccentDialog(accentIndex,
            onPick = { i -> settings.setAccentIndex(i); dlg = Dlg.NONE }, onDismiss = dismiss)
        Dlg.SPEED -> ChoiceDialog(
            stringResource(R.string.dlg_speed_title), SPEED_VALUES.map { speedLabel(it) },
            SPEED_VALUES.indexOfFirst { kotlin.math.abs(it - defaultSpeed) < 0.01f }.coerceAtLeast(0),
            onPick = { i -> settings.setDefaultSpeed(SPEED_VALUES[i]); PlayerController.setSpeed(SPEED_VALUES[i]); dlg = Dlg.NONE },
            onDismiss = dismiss
        )
        Dlg.SKIP_BACK -> ChoiceDialog(
            stringResource(R.string.dlg_skip_back_title), SKIP_BACK_OPTIONS.map { stringResource(R.string.unit_seconds, it) },
            SKIP_BACK_OPTIONS.indexOf(skipBack).coerceAtLeast(0),
            onPick = { i -> settings.setSkipBackSec(SKIP_BACK_OPTIONS[i]); dlg = Dlg.NONE }, onDismiss = dismiss
        )
        Dlg.SKIP_FWD -> ChoiceDialog(
            stringResource(R.string.dlg_skip_fwd_title), SKIP_FWD_OPTIONS.map { stringResource(R.string.unit_seconds, it) },
            SKIP_FWD_OPTIONS.indexOf(skipFwd).coerceAtLeast(0),
            onPick = { i -> settings.setSkipForwardSec(SKIP_FWD_OPTIONS[i]); dlg = Dlg.NONE }, onDismiss = dismiss
        )
        Dlg.SPEECH_LANGUAGE -> ChoiceDialog(
            stringResource(R.string.pref_asr_language), speechLabels, speechIndex,
            onPick = { i ->
                if (i != speechIndex) {
                    container.transcriptStore.resetForPreferenceChange()
                    settings.setTranscriptLanguage(SettingsStore.TRANSCRIPT_LANGUAGES[i])
                }
                dlg = Dlg.NONE
            }, onDismiss = dismiss
        )
        Dlg.LANGUAGE -> ChoiceDialog(
            stringResource(R.string.dlg_language_title), langLabels,
            LANG_TAGS.indexOf(language).coerceAtLeast(0),
            onPick = { i ->
                settings.setLanguage(LANG_TAGS[i]); dlg = Dlg.NONE; languageRecreate = true
            }, onDismiss = dismiss
        )
        Dlg.NONE -> Unit
    }

    if (confirmCache) CacheCleanupDialog(
        usage = cacheUsage, busy = cleaning,
        onClear = { selected ->
            cleaning = true
            scope.launch {
                val ok = withContext(Dispatchers.IO) {
                    runCatching { CacheUsage.clear(context, container, selected) }.isSuccess
                }
                if (!ok) Toast.makeText(context, R.string.cache_failed, Toast.LENGTH_SHORT).show()
                confirmCache = false
                cleaning = false
                cacheUsage = null
                refreshTick++
            }
        },
        dismiss = { confirmCache = false }
    )
    if (confirmDownloads && canClearDownloads) ConfirmDialog(
        stringResource(R.string.set_clear_downloads), stringResource(R.string.confirm_clear_downloads), stringResource(R.string.action_delete),
        onConfirm = {
            confirmDownloads = false
            clearingDownloads = true
            val selected = downloads
            scope.launch {
                try {
                    val complete = withContext(Dispatchers.IO) { DownloadManager.deleteFiles(selected) }
                    if (!complete) backupMsg = context.getString(R.string.pref_download_error)
                    refreshTick++
                } finally {
                    clearingDownloads = false
                }
            }
        },
        onDismiss = { confirmDownloads = false }
    )
    if (confirmHistory) ManageHistoryDialog(container.historyStore) { confirmHistory = false }
    if (confirmModelDelete) ConfirmDialog(
        stringResource(R.string.model_row_title),
        stringResource(R.string.confirm_delete_model, human(ModelCatalog.asr.totalBytes)),
        stringResource(R.string.action_delete),
        onConfirm = { container.modelStore.delete(); confirmModelDelete = false },
        onDismiss = { confirmModelDelete = false }
    )
    confirmTranslateDelete?.let { dir ->
        val store = container.translationEngine.store(dir)
        ConfirmDialog(
            stringResource(
                if (dir == TranslationDirection.EN_ZH) R.string.translate_model_row_en_zh
                else R.string.translate_model_row_zh_en
            ),
            stringResource(R.string.confirm_delete_translate_model, human(dir.model.totalBytes)),
            stringResource(R.string.action_delete),
            onConfirm = { store.delete(); confirmTranslateDelete = null },
            onDismiss = { confirmTranslateDelete = null }
        )
    }
    if (confirmClearLog) ConfirmDialog(
        stringResource(R.string.set_clear_log), stringResource(R.string.log_clear_confirm), stringResource(R.string.action_clear_confirm),
        onConfirm = { com.yuyin.reverb.util.Logger.clear(); confirmClearLog = false; refreshTick++ },
        onDismiss = { confirmClearLog = false }
    )

    if (backupExportOpen) BackupSectionDialog(
        title = stringResource(R.string.backup_export_title), confirmLabel = stringResource(R.string.backup_confirm),
        available = null, selected = backupExportSel,
        downloadCount = container.downloadStore.backupEpisodes().size,
        onToggle = { s, on -> backupExportSel = if (on) backupExportSel + s else backupExportSel - s },
        onConfirm = { backupExportOpen = false; backupExportLauncher.launch("reverb-backup.json") },
        onDismiss = { backupExportOpen = false }
    )
    backupImportJson?.let { json ->
        BackupSectionDialog(
            title = stringResource(R.string.backup_restore_title), confirmLabel = stringResource(R.string.restore_confirm),
            available = backupImportAvail, selected = backupImportSel,
            downloadCount = importDownloadCount,
            onToggle = { s, on -> backupImportSel = if (on) backupImportSel + s else backupImportSel - s },
            onConfirm = {
                val sel = backupImportSel
                backupImportJson = null
                scope.launch {
                    val importedSettings = withContext(Dispatchers.IO) { BackupManager.apply(container, json, sel) }
                    if (importedSettings) {
                        if (container.settingsStore.updatesEnabled.value) ReverbApp.scheduleFeedUpdates(context)
                        else ReverbApp.cancelFeedUpdates(context)
                    }
                    refreshTick++
                    showBackupResult(R.string.restore_done, sel)
                }
            },
            onDismiss = { backupImportJson = null }
        )
    }
    wrongFile?.let { urls ->
        val opml = urls.isNotEmpty()
        fun chooseAgain() {
            wrongFile = null
            backupImportLauncher.launch(arrayOf("*/*"))
        }
        AlertDialog(
            onDismissRequest = { wrongFile = null },
            title = { Text(stringResource(if (opml) R.string.backup_opml_title else R.string.backup_invalid)) },
            text = { Text(stringResource(if (opml) R.string.pref_opml_tip else R.string.backup_types)) },
            confirmButton = {
                if (opml) TextButton(onClick = {
                    wrongFile = null
                    path = path.dropLast(1) + EXCHANGE
                    pendingFeeds = urls
                }) { Text(stringResource(R.string.backup_opml_switch)) }
                else TextButton(onClick = ::chooseAgain) { Text(stringResource(R.string.backup_pick_again)) }
            },
            dismissButton = {
                if (opml) TextButton(onClick = ::chooseAgain) { Text(stringResource(R.string.backup_pick_again)) }
                else TextButton(onClick = { wrongFile = null }) { Text(stringResource(R.string.action_cancel)) }
            }
        )
    }
    backupMsg?.let { msg ->
        AlertDialog(
            onDismissRequest = { backupMsg = null; backupDetails = null },
            title = { Text(msg) },
            text = backupDetails?.let { details -> { Text(details) } },
            confirmButton = { TextButton(onClick = { backupMsg = null; backupDetails = null }) { Text(stringResource(R.string.action_know)) } }
        )
    }
    if (showLanSync) {
        LanSyncDialog(controller = container.lanSync, onDismiss = { showLanSync = false })
    }
}

/** 设置和空追更页共用系统文件选择、导入进度和结果。 */
@Composable
internal fun rememberOpmlImport(
    pendingFeeds: List<String>? = null, dismiss: () -> Unit = {}
): () -> Unit {
    val context = LocalContext.current
    val container = (context.applicationContext as ReverbApp).container
    val scope = rememberCoroutineScope()
    var importing by remember { mutableStateOf(false) }
    var importResult by remember { mutableStateOf<Int?>(null) }
    fun startImport(urls: List<String>) {
        importing = true
        scope.launch {
            try {
                importResult = importOpml(container, urls)
            } finally {
                importing = false
            }
        }
    }
    val importLauncher = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) scope.launch {
            val urls = withContext(Dispatchers.IO) {
                runCatching {
                    context.contentResolver.openInputStream(uri)?.bufferedReader()?.use { OpmlSupport.extractFeedUrls(it.readText()) }
                }.getOrNull().orEmpty()
            }
            startImport(urls)
        }
    }
    if (pendingFeeds != null) {
        AlertDialog(
            onDismissRequest = dismiss,
            title = { Text(stringResource(R.string.set_import_opml)) },
            text = { Text(stringResource(R.string.opml_confirm_count, pendingFeeds.size)) },
            confirmButton = {
                TextButton(onClick = {
                    dismiss()
                    startImport(pendingFeeds)
                }) { Text(stringResource(R.string.set_import_opml)) }
            },
            dismissButton = { TextButton(onClick = dismiss) { Text(stringResource(R.string.action_cancel)) } }
        )
    }
    if (importing) {
        AlertDialog(
            onDismissRequest = { },
            title = { Text(stringResource(R.string.opml_importing_title)) },
            text = {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    CircularProgressIndicator(Modifier.size(20.dp), strokeWidth = 2.dp, color = MaterialTheme.colorScheme.primary)
                    Spacer(Modifier.width(12.dp))
                    Text(stringResource(R.string.opml_importing_msg))
                }
            },
            confirmButton = { }
        )
    }
    importResult?.let { n ->
        AlertDialog(
            onDismissRequest = { importResult = null },
            title = { Text(stringResource(R.string.opml_done_title)) },
            text = { Text(if (n > 0) stringResource(R.string.opml_done_n, n) else stringResource(R.string.opml_done_none)) },
            confirmButton = { TextButton(onClick = { importResult = null }) { Text(stringResource(R.string.action_know)) } }
        )
    }

    return { importLauncher.launch(arrayOf("*/*")) }
}

private suspend fun importOpml(container: AppContainer, urls: List<String>): Int {
    val podcasts = ArrayList<Podcast>()
    for (u in urls) {
        val fr = runCatching { container.repository.feed(u) }.getOrNull()
        if (fr != null) podcasts.add(fr.podcast)
    }
    if (podcasts.isNotEmpty()) container.subscriptionStore.addAll(podcasts)
    return podcasts.size
}

private suspend fun exportOpml(context: Context, container: AppContainer, uri: Uri): Boolean =
    writeTextViaSaf(context, uri) {
        OpmlSupport.buildOpml(container.subscriptionStore.subscriptions.value)
    }

/**
 * 经 SAF 把一段文本写到用户选的位置,返回**真实**成败。三条导出(备份 / OPML / 日志)共用。
 *
 * 两个坑都在「假成功」这一侧:
 * ① `openOutputStream(uri)?.use { … }` 整个包在 `runCatching` 里,而 ContentResolver 的契约是
 *    **打不开就返回 null、不抛异常** —— 于是 null 分支让 `isSuccess` 照样为 true,
 *    用户看到「备份完成」而文件里什么都没有。这里把 null 变成 error,让它真的算失败。
 * ② 生成文本(备份 JSON / OPML / 整份日志)也放在 `withContext(Dispatchers.IO)` 里面,
 *    调用方只拿一个 Bool —— 大 JSON 序列化不能落到 UI 线程(硬规矩 8 的同一口径)。
 */
private suspend fun writeTextViaSaf(context: Context, uri: Uri, build: () -> String): Boolean =
    withContext(Dispatchers.IO) {
        runCatching {
            val text = build()
            context.contentResolver.openOutputStream(uri)?.use { it.write(text.toByteArray(Charsets.UTF_8)) }
                ?: error("openOutputStream 返回 null(目标不可写):$uri")
        }.onFailure { com.yuyin.reverb.util.Logger.e("Settings", "SAF 写入失败", it) }.isSuccess
    }

/**
 * 导出全部日志到 cacheDir/shares/ 并经系统分享面板发出(text/plain)。
 *
 * **失败必须出声**(H142 判据 ④,2026-10-07 真机造出来过一次):「分享日志」「发送日志」这两个入口原先是
 * `catch { Logger.e(...) }` 就结束了 —— 面板不弹、界面不给任何反馈,用户看到的就是"点了没反应"(与 H141 那条"点了不动"同族)。
 * 鸿蒙同两条一直在失败时写 `this.hint`,所以这里补的是**缺的那一侧**,不是把另一侧删掉。
 * 文案用 `log_send_failed`(「日志发送失败」):不能复用 `share_failed`(它的值是「分享图片生成失败」,
 * 讲的是剪藏海报),也不能复用 `backup_failed`(本端值是「备份失败」,而这一行不在备份段里 ——
 * 同一个坑在 `log_export` 上已经踩过一次,见该行的注释)。
 */
private suspend fun shareLog(context: Context, onFailed: (String) -> Unit) {
    try {
        val text = com.yuyin.reverb.util.Logger.allText().ifBlank { "(暂无日志)" }
        val uri = withContext(Dispatchers.IO) {
            val dir = File(context.cacheDir, "shares").apply { mkdirs() }
            val file = File(dir, "reverb-log.txt")
            file.writeText(text)
            androidx.core.content.FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        }
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_SUBJECT, "Reverb log")
            clipData = ClipData.newRawUri("reverb-log", uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        val chooser = Intent.createChooser(send, context.getString(R.string.set_share_log))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(chooser)
    } catch (e: Exception) {
        com.yuyin.reverb.util.Logger.e("Settings", "share log failed", e)
        onFailed(context.getString(R.string.log_send_failed))
    }
}

/**
 * 把日志作为附件、经系统邮件发送到开发者邮箱(收件人/主题预填)。
 * 失败出声的口径与 `shareLog` 完全一致(见那里的注释),文案同样用 `log_send_failed`。
 */
private suspend fun mailLog(context: Context, onFailed: (String) -> Unit) {
    try {
        val text = com.yuyin.reverb.util.Logger.allText().ifBlank { "(暂无日志)" }
        val uri = withContext(Dispatchers.IO) {
            val dir = File(context.cacheDir, "shares").apply { mkdirs() }
            val file = File(dir, "reverb-log.txt")
            file.writeText(text)
            androidx.core.content.FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        }
        val ver = try {
            context.packageManager.getPackageInfo(context.packageName, 0).versionName
        } catch (e: Exception) { "?" }
        val body = "请描述你遇到的问题:\n\n\n——\n余音 Android v$ver · Android ${android.os.Build.VERSION.RELEASE}"
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "message/rfc822"
            putExtra(Intent.EXTRA_EMAIL, arrayOf("woooxooom@gmail.com"))
            putExtra(Intent.EXTRA_SUBJECT, "余音 Android 日志反馈")
            putExtra(Intent.EXTRA_TEXT, body)
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = ClipData.newRawUri("reverb-log", uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        val chooser = Intent.createChooser(send, context.getString(R.string.set_mail_log))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(chooser)
    } catch (e: Exception) {
        com.yuyin.reverb.util.Logger.e("Settings", "mail log failed", e)
        onFailed(context.getString(R.string.log_send_failed))
    }
}

/**
 * 与 `PlayerScreen.formatSpeed` 同一个坑:`%.2f` 走设备默认 locale,法/西环境里小数点渲染成逗号,
 * 只去 `.` 就留下悬挂逗号(真机 fr/es 通读实测界面上写着 `1,×`,见 H160)。
 */
internal fun speedLabel(v: Float): String = "%.2f".format(v).trimEnd('0').trimEnd('.', ',') + "×"

private fun human(bytes: Long): String = com.yuyin.reverb.util.Bytes.human(bytes)

@Composable
internal fun modelPreview(model: ModelCatalog.Model): String {
    val purpose = when (model) {
        ModelCatalog.asr -> R.string.model_purpose_asr
        ModelCatalog.translateEnZh -> R.string.model_purpose_en_zh
        else -> R.string.model_purpose_zh_en
    }
    return stringResource(purpose) + "\n" + stringResource(
        R.string.model_estimate, human(model.totalBytes), human(model.recommendedSpaceBytes)
    )
}

@Composable
private fun ModelRow(
    title: String,
    status: ModelStore.Status,
    model: ModelCatalog.Model,
    bytes: Long,
    onDelete: () -> Unit,
    onDownload: () -> Unit,
    progressLabel: Int = R.string.translate_downloading
) {
    SettingRow(
        title,
        subtitle = when (status) {
            is ModelStore.Status.Ready -> stringResource(R.string.model_row_ready, human(bytes))
            is ModelStore.Status.Downloading -> stringResource(
                progressLabel,
                ((status.done * 100) / status.total.coerceAtLeast(1)).toInt(),
                human(status.done),
                human(status.total)
            )
            is ModelStore.Status.Failed -> modelPreview(model) + "\n" + stringResource(
                if (status.reason == ModelStore.REASON_UNMETERED) R.string.model_wifi else R.string.model_failed
            )
            ModelStore.Status.Absent -> modelPreview(model)
        },
        trailing = {
            when (status) {
                is ModelStore.Status.Ready -> TextButton(onClick = onDelete) {
                    Text(stringResource(R.string.action_delete))
                }
                is ModelStore.Status.Downloading -> Unit
                else -> TextButton(onClick = onDownload) {
                    Text(stringResource(if (status is ModelStore.Status.Failed) R.string.action_retry else R.string.action_download))
                }
            }
        }
    )
}

@Composable
private fun accentColor(index: Int): Color {
    val a = com.yuyin.reverb.ui.theme.ACCENTS.getOrElse(index) { com.yuyin.reverb.ui.theme.ACCENTS[0] }
    return if (MaterialTheme.colorScheme.onPrimary != Color.White) a.primaryDark else a.primaryLight
}

@Composable
internal fun SettingRow(
    title: String,
    subtitle: String? = null,
    value: String? = null,
    trailing: (@Composable () -> Unit)? = null,
    enabled: Boolean = true,
    onClick: (() -> Unit)? = null
) {
    val stackValue = !value.isNullOrBlank() && (value.length > 12 ||
        LocalDensity.current.fontScale > 1.1f || !subtitle.isNullOrBlank())
    val base = Modifier.fillMaxWidth().alpha(if (enabled) 1f else .5f)
    Row(
        modifier = (if (onClick != null) base.clickable(enabled = enabled, onClick = onClick) else base)
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        // 同 SettingSwitch:右侧有取值或 trailing 时,文字栏要留出间距,
        // 否则长副标题折行后会贴住右边的取值/控件
        Column(
            Modifier
                .weight(1f)
                .padding(end = if (!value.isNullOrBlank() || trailing != null) 12.dp else 0.dp)
        ) {
            Text(title, style = MaterialTheme.typography.bodyLarge, color = MaterialTheme.colorScheme.onBackground)
            if (stackValue) Text(value.orEmpty(), style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.primary)
            if (!subtitle.isNullOrBlank()) {
                Text(subtitle, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        if (!stackValue && !value.isNullOrBlank()) {
            Text(
                value,
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                // 右侧还有 trailing(目前只有配色那颗色点)时补一段间距,否则字会贴着它
                modifier = Modifier.padding(start = 12.dp, end = if (trailing != null) 10.dp else 0.dp)
            )
        }
        if (trailing != null) trailing()
    }
}

@Composable
internal fun SettingSwitch(title: String, subtitle: String?, checked: Boolean, enabled: Boolean = true, onChange: (Boolean) -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .toggleable(checked, enabled = enabled, role = Role.Switch, onValueChange = onChange)
            .alpha(if (enabled) 1f else .5f)
            .padding(horizontal = 16.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        // **end 内边距不能省**:文字栏是 weight(1f),会一路吃到开关的左边缘,
        // 长副标题折行后第二行正好顶在开关上。给 16dp 让它们之间有口气。
        Column(
            Modifier
                .weight(1f)
                .padding(end = 16.dp)
        ) {
            Text(title, style = MaterialTheme.typography.bodyLarge, color = MaterialTheme.colorScheme.onBackground)
            if (!subtitle.isNullOrBlank()) {
                Text(subtitle, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        Switch(checked = checked, enabled = enabled, onCheckedChange = null)
    }
}

@Composable
private fun ColorSwatch(color: Color) {
    Box(
        Modifier
            .size(20.dp)
            .clip(CircleShape)
            .background(color)
    )
}

internal fun themeLabel(mode: Int) = THEME_LABEL_RES.getOrElse(mode) { THEME_LABEL_RES[0] }

@Composable
internal fun ThemeChoiceDialog(mode: Int, onPick: (Int) -> Unit, onDismiss: () -> Unit) {
    ChoiceDialog(stringResource(R.string.dlg_theme_title),
        THEME_LABEL_RES.map { stringResource(it) }, mode, onPick, onDismiss)
}

@Composable
internal fun ChoiceDialog(
    title: String,
    options: List<String>,
    selectedIndex: Int,
    onPick: (Int) -> Unit,
    onDismiss: () -> Unit,
    hint: String? = null
) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                if (hint != null) Text(hint, style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(bottom = 8.dp))
                options.forEachIndexed { i, o ->
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .clickable { onPick(i) }
                            .padding(vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        RadioButton(selected = i == selectedIndex, onClick = { onPick(i) })
                        Spacer(Modifier.width(8.dp))
                        Text(o, style = MaterialTheme.typography.bodyLarge)
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text(stringResource(R.string.action_cancel)) } }
    )
}

@Composable
private fun AccentDialog(selectedIndex: Int, onPick: (Int) -> Unit, onDismiss: () -> Unit) {
    val dark = MaterialTheme.colorScheme.onPrimary != Color.White
    val accents = com.yuyin.reverb.ui.theme.ACCENTS
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.dlg_accent_title)) },
        text = {
            Column {
                accents.forEachIndexed { i, a ->
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .clickable { onPick(i) }
                            .padding(vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        RadioButton(selected = i == selectedIndex, onClick = { onPick(i) })
                        Spacer(Modifier.width(8.dp))
                        ColorSwatch(if (dark) a.primaryDark else a.primaryLight)
                        Spacer(Modifier.width(12.dp))
                        Text(stringResource(ACCENT_LABEL_RES.getOrElse(i) { ACCENT_LABEL_RES[0] }), style = MaterialTheme.typography.bodyLarge)
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text(stringResource(R.string.action_cancel)) } }
    )
}

@Composable
private fun ConfirmDialog(
    title: String,
    message: String,
    confirmLabel: String,
    onConfirm: () -> Unit,
    onDismiss: () -> Unit
) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = { Text(message) },
        confirmButton = { TextButton(onClick = onConfirm) { Text(confirmLabel, color = MaterialTheme.colorScheme.error) } },
        dismissButton = { TextButton(onClick = onDismiss) { Text(stringResource(R.string.action_cancel)) } }
    )
}

private val SECTION_ROWS = listOf(
    BackupManager.Section.SUBSCRIPTIONS to R.string.backup_row_subscriptions,
    // 电台与订阅同属「用户收集的收听入口」,放在订阅后面
    BackupManager.Section.STATIONS to R.string.backup_row_stations,
    BackupManager.Section.FAVORITES to R.string.backup_row_favorites,
    BackupManager.Section.STAMPS to R.string.backup_row_stamps,
    // 批注紧跟印记:两者都是「用户自己写出来的字」,在勾选列表里也该挨在一起
    BackupManager.Section.NOTES to R.string.backup_row_notes,
    BackupManager.Section.DOWNLOADS to R.string.backup_row_downloads,
    BackupManager.Section.HISTORY to R.string.backup_row_history,
    BackupManager.Section.LISTEN_STATS to R.string.backup_row_listen_stats,
    BackupManager.Section.SETTINGS to R.string.backup_row_settings
)

@Composable
private fun BackupSectionDialog(
    title: String,
    confirmLabel: String,
    available: Set<BackupManager.Section>?,
    downloadCount: Int,
    selected: Set<BackupManager.Section>,
    onToggle: (BackupManager.Section, Boolean) -> Unit,
    onConfirm: () -> Unit,
    onDismiss: () -> Unit
) {
    val rows = SECTION_ROWS.filter { available == null || it.first in available }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                Text(
                    stringResource(if (BackupManager.Section.DOWNLOADS in selected)
                        R.string.backup_scope else R.string.backup_no_downloads),
                    style = MaterialTheme.typography.bodyMedium,
                    modifier = Modifier.padding(bottom = 8.dp)
                )
                rows.forEach { (sec, labelRes) ->
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .heightIn(min = 48.dp)
                            .toggleable(sec in selected, role = Role.Checkbox) { onToggle(sec, it) },
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Checkbox(checked = sec in selected, onCheckedChange = null)
                        Spacer(Modifier.width(8.dp))
                        val label = if (sec == BackupManager.Section.DOWNLOADS)
                            stringResource(R.string.backup_download_count, downloadCount)
                        else stringResource(labelRes)
                        Text(label, style = MaterialTheme.typography.bodyLarge)
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onConfirm, enabled = selected.isNotEmpty()) { Text(confirmLabel) } },
        dismissButton = { TextButton(onClick = onDismiss) { Text(stringResource(R.string.action_cancel)) } }
    )
}
