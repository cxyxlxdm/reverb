package com.yuyin.reverb.ui.screens

import android.annotation.SuppressLint
import android.webkit.CookieManager
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebStorage
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import com.yuyin.reverb.R
import com.yuyin.reverb.data.remote.NeteaseSource
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

private const val SITE = "https://music.163.com/"
internal fun allowedLoginPage(scheme: String?, host: String?, user: String?, port: Int): Boolean =
    scheme == "https" && user == null && (port == -1 || port == 443) &&
        host in setOf("music.163.com", "y.music.163.com", "reg.163.com", "dl.reg.163.com")

// 只清掉本应用内网易云的登录态，不接触浏览器或其他站点。
private fun clearSession() {
    val manager = CookieManager.getInstance()
    for (name in NeteaseSource.SESSION_NAMES) {
        for (domain in listOf("", "; Domain=.music.163.com")) {
            manager.setCookie(SITE, name + "=; Path=/; Max-Age=0; Secure" + domain)
        }
    }
}

@SuppressLint("SetJavaScriptEnabled")
@Composable
internal fun NeteaseWebLogin(source: NeteaseSource, close: () -> Unit) {
    val scope = rememberCoroutineScope()
    var checking by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    var offline by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxSize().imePadding().padding(horizontal = 16.dp)
        .padding(bottom = LocalGlassBottomPad.current + 8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("music.163.com", Modifier.align(Alignment.CenterHorizontally),
            style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        if (offline) {
            Text(stringResource(R.string.online_music_error))
            Button({ offline = false }) { Text(stringResource(R.string.action_retry)) }
            return@Column
        }
        AndroidView(modifier = Modifier.fillMaxWidth().weight(1f), factory = { context ->
            WebView(context).apply {
                clearSession()
                CookieManager.getInstance().setAcceptThirdPartyCookies(this, false)
                settings.apply {
                    javaScriptEnabled = true
                    domStorageEnabled = true
                    allowFileAccess = false
                    allowContentAccess = false
                    mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
                    cacheMode = WebSettings.LOAD_NO_CACHE
                }
                webViewClient = object : WebViewClient() {
                    override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                        val url = request.url
                        if (!request.isForMainFrame) return url.scheme != "https" && url.toString() != "about:blank"
                        return !allowedLoginPage(url.scheme, url.host, url.userInfo, url.port)
                    }
                    override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
                        if (request.isForMainFrame) offline = true
                    }
                }
                loadUrl(SITE + "m/login")
            }
        }, onRelease = {
            it.stopLoading()
            it.destroy()
            WebStorage.getInstance().deleteOrigin("https://music.163.com")
            clearSession()
        })
        Text(stringResource(if (failed) R.string.mod_connect_fail else R.string.mod_connect_hint),
            color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall)
        Button(enabled = !checking, modifier = Modifier.fillMaxWidth(), onClick = {
            checking = true
            scope.launch {
                try {
                    source.connect(CookieManager.getInstance().getCookie(SITE).orEmpty())
                    close()
                } catch (e: CancellationException) { throw e }
                catch (_: Exception) { failed = true }
                finally { checking = false }
            }
        }) { Text(stringResource(R.string.mod_connect)) }
    }
}
