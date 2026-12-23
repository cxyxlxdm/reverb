package com.yuyin.reverb.ui.screens

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import com.yuyin.reverb.R

/**
 * 首次启动的隐私政策告知与同意页。
 *
 * 为什么必须有:平台合规指引要求首次启动即以显著方式提示用户阅读隐私政策，且
 * **在用户同意之前不得申请任何个人信息或权限**。此前本应用在 MainActivity.onCreate
 * 里就连了 PlaybackService（→ 创建 ExoPlayer → media3 内部读系统网络信息），
 * 又在 ReverbApp.onCreate 里排了 WorkManager 周期任务（同样会读网络状态），
 * 两处都发生在同意之前 —— 个别商店据此判过不通过（"应用获取用户信息：SSID"）。
 *
 * 因此这一页是**硬门**:未同意时整个界面树只有这一页，被门控的组件一个都不启动。
 * 「不同意」直接退出应用 —— 本应用没有任何可以脱离网络使用的核心功能可退让，
 * 与其给一个残缺状态，不如说清楚。
 */
@Composable
fun PrivacyConsentScreen(onAccept: () -> Unit, onDecline: () -> Unit) {
    val context = LocalContext.current
    Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        Column(
            Modifier
                .fillMaxSize()
                // **必须自己避让系统栏**:本页渲染在 ReverbRoot 之外(未同意时不进主界面树),
                // 吃不到 ReverbRoot 根节点那个 systemBarsPadding()。漏了的表现是
                // 标题紧贴状态栏、和时间/信号挤在一起。
                .systemBarsPadding()
                .padding(horizontal = 28.dp, vertical = 28.dp)
        ) {
            // 左标题 + 下方一道 40×3 的「梁金」细线,与 app 里 ScreenHeader 同一形态。
            //
            // 试过居中,但底部两个按钮是靠右的 —— 那样一页里就有三种对齐
            // (标题居中 / 正文居左 / 按钮居右),反而散。居左只剩两种:
            // 内容左、操作右,也是对话框类界面的常规排法。
            Text(
                stringResource(R.string.privacy_consent_title),
                style = MaterialTheme.typography.headlineSmall,
                fontWeight = FontWeight.Bold
            )
            Spacer(Modifier.height(12.dp))
            Box(
                Modifier
                    .width(40.dp)
                    .height(3.dp)
                    .background(MaterialTheme.colorScheme.secondary, RoundedCornerShape(2.dp))
            )
            Spacer(Modifier.height(28.dp))
            // 正文可滚动区。字号放大后正文通常超出一屏,底部叠一层渐隐,
            // 既提示"下面还有",也让截断处不至于把半行字生硬切开。
            // 渐隐**只在真的还能往下滚时出现**(canScrollForward),滚到底自动消失。
            val bodyScroll = rememberScrollState()
            Box(Modifier.weight(1f)) {
                Column(
                    Modifier
                        .fillMaxSize()
                        .verticalScroll(bodyScroll)
                ) {
                    Text(
                        // bodyLarge(16sp)而非 bodyMedium(14sp):这一整页都是密排长文,
                        // 14sp 在长文上读着费劲。本页同样受设置里「字号」倍率影响
                        // (整棵树在 ReverbTheme 内)。
                        //
                        /**
                         * 正文之后追加五段能力说明:「节目检索」「视频链接」「应用内更新」
                         * 「离线语音转文字」「真实频谱(麦克风)」。
                         *
                         * 合并前这四条按渠道分成两份(default 有内容、store 覆盖成空串不渲染),
                         * 理由是「可见声明要与包内权限一致」—— 商店那份既不声明 RECORD_AUDIO、
                         * 也没有 api.github.com 与 REQUEST_INSTALL_PACKAGES(见 H70)。
                         * 2026-10-18 只有一份包之后这四样都在包里,四段也就只有一份文案(见 H205):
                         * 同意门对所有分发都出,而它说的每一句都对应包内真实存在的能力。
                         *
                         * 「视频链接」是 1.0.6 追加的第五段:它带来的是**新的网络访问地址**
                         * (视频站接口与它的 CDN),按本仓库的口径要进同意页,并且 PRIVACY_VERSION 要 +1
                         * 让老用户重看一次(见 `SettingsStore.PRIVACY_VERSION` 的历史表)。
                         *
                         * 「私有订阅」是未发版那一轮追加的段落:它不引入新的网络地址,但**新增了一类
                         * 在本机保存、并会随请求发出去的数据(用户名与密码)** —— 按同一口径 +1。
                         *
                         * 「局域网同步」与私有订阅同属一个未发版版本,所以共用同一次 `PRIVACY_VERSION`
                         * (没有再加一档):它新增的是**本机对外打开监听端口 + 把六个备份分区发给
                         * 用户自己配对的另一台设备**,不是新的第三方地址;文案里写清加密、配对码
                         * 与「删除不传播」,并把不含的东西(音频、口令、设置、队列)逐项列出。
                         * **鸿蒙版没有这个功能,所以那一端的同意页不加这一段** —— 不描述没有发生的传输。
                         *
                         * 「搜索历史与语音搜索」是 1.1.0 追加的段落:搜索历史是**新的本机数据**,
                         * 语音搜索给既有的 RECORD_AUDIO 添了第二个使用者(频谱那一段保持原样,
                         * 只讲它自己的用途)。按「改变数据的收集或用途」的口径 +1。
                         */
                        listOf(
                            stringResource(R.string.privacy_consent_body),
                            stringResource(R.string.privacy_consent_catalog),
                            stringResource(R.string.privacy_consent_auth),
                            stringResource(R.string.privacy_consent_video),
                            stringResource(R.string.privacy_consent_update),
                            stringResource(R.string.privacy_consent_asr),
                            // 1.1.7:端侧翻译模型与 ASR 模型同样按需从本站镜像下载(既有域名的新用途)。
                            stringResource(R.string.privacy_consent_translate),
                            stringResource(R.string.privacy_consent_mic),
                            stringResource(R.string.privacy_consent_voice),
                            stringResource(R.string.privacy_consent_lan),
                            stringResource(R.string.privacy_consent_radio),
                            // 1.1.4:账号凭证是一类新的本机数据,按口径进同意页并让
                            // PRIVACY_VERSION +1,老用户重看一次(见 SettingsStore 历史表)。
                            stringResource(R.string.privacy_consent_bili),
                            // 1.1.9:Spotify 账号关联(OAuth token 落盘 + 发给 Spotify 接口域),
                            // 同一口径再 +1。
                            stringResource(R.string.privacy_consent_spotify)
                        ).filter { it.isNotBlank() }.joinToString("\n\n"),
                        style = MaterialTheme.typography.bodyLarge,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                if (bodyScroll.canScrollForward) {
                    Box(
                        Modifier
                            .align(Alignment.BottomCenter)
                            .fillMaxWidth()
                            .height(40.dp)
                            .background(
                                Brush.verticalGradient(
                                    listOf(Color.Transparent, MaterialTheme.colorScheme.background)
                                )
                            )
                    )
                }
            }
            // 正文与下面这个链接之间要留够 —— 正文是一大段密排文字,贴太近会像是正文的一部分
            Spacer(Modifier.height(22.dp))
            TextButton(onClick = {
                // 完整政策挂在官网。此处用系统浏览器打开，不内置 WebView。
                runCatching {
                    context.startActivity(
                        Intent(Intent.ACTION_VIEW, Uri.parse(context.getString(R.string.privacy_url)))
                    )
                }
            }) {
                Text(stringResource(R.string.privacy_read_full))
            }
            Spacer(Modifier.height(8.dp))
            // 两个按钮都靠右,之间留 12dp。
            //
            // 这个数值试过三档:原先 Arrangement.End 配 `Spacer(Modifier.height(0.dp))` ——
            // 横向布局里 height 什么也不做,于是文字与药丸只隔 6dp,挤在一起;
            // 换 SpaceBetween 撑满整行又太散(文字到药丸约 131dp)。
            // spacedBy(12dp) 落在中间:TextButton 自带 12dp 内边距,叠起来视觉间隙约 24dp。
            Row(
                Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(12.dp, Alignment.End),
                verticalAlignment = Alignment.CenterVertically
            ) {
                TextButton(onClick = onDecline) {
                    Text(
                        stringResource(R.string.privacy_decline),
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                Button(onClick = onAccept) {
                    Text(stringResource(R.string.privacy_accept))
                }
            }
        }
    }
}
