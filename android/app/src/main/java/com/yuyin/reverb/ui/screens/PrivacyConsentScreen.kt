package com.yuyin.reverb.ui.screens

import android.content.Intent
import android.content.res.Resources
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowDropDown
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.yuyin.reverb.R
import com.yuyin.reverb.ui.theme.actionButtonColors
import com.yuyin.reverb.util.LocaleUtil
import java.util.Locale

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
fun PrivacyConsentScreen(initialLanguage: String, onAccept: (String) -> Unit, onDecline: () -> Unit) {
    val context = LocalContext.current
    val configuration = LocalConfiguration.current
    // 独立预览语言。选择、关闭弹窗和旋转屏幕都不写设置，也不视为同意。
    var selection by rememberSaveable { mutableStateOf(initialLanguage) }
    var choosing by rememberSaveable { mutableStateOf(false) }
    val system = Resources.getSystem().configuration.locales[0]
    val automatic = LocaleUtil.consentTag(system, "")
    val languages = LocaleUtil.consentLanguages
    val tag = LocaleUtil.consentTag(system, selection)
    val strings = remember(context, configuration, tag) {
        LocaleUtil.localized(context, Locale.forLanguageTag(tag)).resources
    }
    val choices = listOf("") + languages.keys
    if (choosing) {
        ChoiceDialog(
            title = strings.getString(R.string.set_language),
            options = listOf(strings.getString(R.string.lang_system) + " · " + languages[automatic]) + languages.values,
            selectedIndex = choices.indexOf(selection).coerceAtLeast(0),
            onPick = { selection = choices[it]; choosing = false },
            onDismiss = { choosing = false },
            hint = strings.getString(R.string.consent_app_language),
            cancelLabel = strings.getString(R.string.action_cancel)
        )
    }
    val policyLink: @Composable () -> Unit = {
        TextButton(onClick = {
            runCatching {
                context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(strings.getString(R.string.privacy_url))))
            }
        }) { Text(strings.getString(R.string.privacy_read_full)) }
    }
    val large = LocalDensity.current.fontScale > 1.25f
    BoxWithConstraints(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background).systemBarsPadding()) {
        val compact = maxHeight < 420.dp
        val stackActions = !compact && (large || maxWidth < 380.dp || tag == "fr" || tag == "es")
        Column(
            Modifier.fillMaxSize()
                .padding(horizontal = if (compact) 16.dp else 24.dp, vertical = if (compact) 0.dp else 12.dp)
        ) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween) {
                TextButton(onClick = { choosing = true }) {
                    Icon(Icons.Rounded.Language, contentDescription = strings.getString(R.string.set_language))
                    Spacer(Modifier.width(6.dp))
                    Text(languages.getValue(tag))
                    Icon(Icons.Rounded.ArrowDropDown, contentDescription = null)
                }
                val alternate = if (tag == "en") "zh-CN" else "en"
                TextButton(onClick = { selection = alternate }) { Text(languages.getValue(alternate)) }
            }
            key(tag) {
                val scroll = rememberScrollState()
                Box(Modifier.weight(1f)) {
                    Column(Modifier.fillMaxSize().verticalScroll(scroll), verticalArrangement = Arrangement.spacedBy(if (compact) 8.dp else 16.dp)) {
                        Text(strings.getString(R.string.privacy_consent_title),
                            style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                        Box(Modifier.width(40.dp).height(3.dp)
                            .background(MaterialTheme.colorScheme.secondary, RoundedCornerShape(2.dp)))
                        if (tag == "ko") {
                            Text(strings.getString(R.string.consent_app_language),
                                style = MaterialTheme.typography.titleSmall, color = MaterialTheme.colorScheme.primary)
                        }
                        for (id in consentSections) {
                            val paragraph = strings.getString(id)
                            if (paragraph.isNotBlank()) Text(paragraph, style = MaterialTheme.typography.bodyLarge,
                                color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        // 横屏把外链放在正文末尾，首屏保留足够的阅读空间。
                        if (compact) policyLink()
                        Spacer(Modifier.height(4.dp))
                    }
                    if (scroll.canScrollForward) {
                        Box(Modifier.align(Alignment.BottomCenter).fillMaxWidth().height(32.dp)
                            .background(Brush.verticalGradient(listOf(Color.Transparent, MaterialTheme.colorScheme.background))))
                    }
                }
            }
            if (!compact) policyLink()

            val accept = { onAccept(LocaleUtil.appSelection(selection)) }
            val declineText = strings.getString(R.string.privacy_decline)
            val acceptText = strings.getString(R.string.privacy_accept)
            if (stackActions) {
                TextButton(onClick = onDecline, modifier = Modifier.fillMaxWidth()) { Text(declineText) }
                Button(colors = actionButtonColors(), onClick = accept, modifier = Modifier.fillMaxWidth()) { Text(acceptText) }
            } else {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End),
                    verticalAlignment = Alignment.CenterVertically) {
                    TextButton(onClick = onDecline, modifier = Modifier.weight(1f, fill = false)) { Text(declineText) }
                    Button(colors = actionButtonColors(), onClick = accept, modifier = Modifier.weight(1f, fill = false)) {
                        Text(acceptText)
                    }
                }
            }
        }
    }
}

// 所有语言复用同一组告知条目。新增数据用途时同步更新各译文和 SettingsStore.PRIVACY_VERSION。
private val consentSections = listOf(
    R.string.privacy_consent_body, R.string.privacy_consent_catalog, R.string.privacy_consent_auth,
    R.string.privacy_consent_video, R.string.privacy_consent_update, R.string.privacy_consent_asr,
    R.string.privacy_consent_translate, R.string.privacy_consent_mic, R.string.privacy_consent_voice,
    R.string.privacy_consent_lan, R.string.privacy_consent_radio, R.string.privacy_consent_bili,
    R.string.lib_music_privacy, R.string.online_music_privacy
)
