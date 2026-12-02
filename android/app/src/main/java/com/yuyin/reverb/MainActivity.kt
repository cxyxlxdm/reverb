package com.yuyin.reverb

import android.content.Context
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import com.yuyin.reverb.data.local.JsonWriter
import com.yuyin.reverb.util.LocaleUtil
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.view.WindowCompat
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.ui.ReverbRoot
import com.yuyin.reverb.ui.screens.PrivacyConsentScreen
import com.yuyin.reverb.ui.theme.ReverbTheme
import com.yuyin.reverb.update.SelfUpdate

class MainActivity : ComponentActivity() {
    // 每次收到「打开播放页」意图就自增，ReverbRoot 监听此信号并导航
    private var openPlayerSignal by mutableIntStateOf(0)
    // 小组件带过来的那一集:冷启动时播放器还没恢复,播放页要靠它装载成暂停态再进
    private var openEpisodeId by mutableStateOf<String?>(null)

    override fun attachBaseContext(newBase: Context) {
        super.attachBaseContext(LocaleUtil.wrap(newBase))
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (intent?.getBooleanExtra(EXTRA_OPEN_PLAYER, false) == true) {
            openPlayerSignal++
            openEpisodeId = intent?.getStringExtra(EXTRA_OPEN_EPISODE)
        }

        val app = application as ReverbApp
        val settings = app.container.settingsStore
        // 已同意过就照常启动被门控的组件;未同意则**一个都不启动**(理由见 PrivacyConsentScreen)
        if (settings.privacyAccepted.value) startGatedComponents()

        setContent {
            val mode by settings.themeMode.collectAsStateWithLifecycle()
            val fontScale by settings.fontScale.collectAsStateWithLifecycle()
            val accent by settings.accentIndex.collectAsStateWithLifecycle()
            val accepted by settings.privacyAccepted.collectAsStateWithLifecycle()
            ReverbTheme(mode = mode, fontScale = fontScale, accentIndex = accent) {
                if (accepted) {
                    ReverbRoot(openPlayerSignal = openPlayerSignal, openEpisodeId = openEpisodeId)
                } else {
                    PrivacyConsentScreen(
                        onAccept = {
                            settings.acceptPrivacy()
                            startGatedComponents()
                        },
                        onDecline = { finishAndRemoveTask() }
                    )
                }
            }
        }
    }

    /**
     * 退到后台时把去抖中的持久化补完。
     *
     * `JsonWriter` 把「整份写回」类的落盘改成了 400ms 去抖 + IO 线程(否则播放中每 5 秒
     * 就在主线程上构造并写掉几百 KB,见 TROUBLESHOOTING H65)。代价是进程被杀时可能丢
     * 窗口内的最后一次写 —— 所以这里必须同步落一次。
     * 放在 `onStop` 而不是 `onPause`:切后台一定经过 onStop,而 onPause 会被弹窗之类频繁触发。
     * 三端同一处理:鸿蒙在 `EntryAbility.onBackground`、macOS 在 `willTerminate`。
     */
    override fun onStop() {
        super.onStop()
        JsonWriter.flush()
        // 进度与封面都在本地上,退后台后让小组件读一次最新的 history.json(flush 之后)。
        com.yuyin.reverb.widget.WidgetRefresh.request(this, force = true)
    }

    /**
     * 启动那些会读取系统网络信息的组件。**只能在用户同意隐私政策之后调用。**
     *
     * - PlayerController.init 会连上 PlaybackService → 创建 ExoPlayer,
     *   media3 内部的 NetworkTypeObserver 会调 ConnectivityManager.getActiveNetworkInfo();
     * - 订阅更新的 WorkManager 周期任务带网络约束,其约束追踪器同样会读网络状态。
     * 应用市场把这类调用判定为「获取 SSID」,要求必须在同意之后才发生。
     */
    private fun startGatedComponents() {
        PlayerController.init(applicationContext)
        val container = (application as ReverbApp).container
        if (container.settingsStore.updatesEnabled.value) {
            ReverbApp.scheduleFeedUpdates(this)
        }
        // 应用内更新:每次进程只检测一次([SelfUpdate.start] 内部挡重)。放在这里而不是
        // Application.onCreate —— 它要读网络状态判「是不是 Wi-Fi」,与上面两条同一个门。
        // **只有自分发包做这件事**(`SELF_UPDATE`):商店包由市场负责升级,应用内去 GitHub
        // 拉新包是各家商店明令禁止的;2026-12-02 重新分流时按渠道常量门控。
        if (BuildConfig.SELF_UPDATE) {
            SelfUpdate.start(applicationContext, container.httpClient)
        }
    }

    // 服务已在运行、Activity 处于 SINGLE_TOP 复用时，新意图走这里
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.getBooleanExtra(EXTRA_OPEN_PLAYER, false)) {
            openPlayerSignal++
            openEpisodeId = intent.getStringExtra(EXTRA_OPEN_EPISODE)
        }
    }

    companion object {
        const val EXTRA_OPEN_PLAYER = "open_player"
        /** 小组件那一条对应的集 id;没有它时只能开「正在播的那一集」(通知栏那条老路径)。 */
        const val EXTRA_OPEN_EPISODE = "open_episode"
    }
}
