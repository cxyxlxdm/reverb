package com.yuyin.reverb.ui.screens

import android.annotation.SuppressLint
import android.graphics.Bitmap
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import com.yuyin.reverb.R
import com.yuyin.reverb.data.remote.SpotifyWebAuth
import kotlinx.coroutines.delay

/**
 * Spotify 网页登录页(非官方方式):应用内 WebView 打开 Spotify 自己的登录页,
 * 用户在页面里正常登录;成功后 Spotify 会在本机 Cookie 里写下 `sp_dc`,这里轮询到它
 * 就交给上层去换网页版访问令牌。登录全程在 Spotify 的页面里完成,应用不接触账号密码。
 *
 * 两处小处理(与开源客户端 Spotui 同一做法):
 *  - 去掉 WebView 默认 UA 里的 `; wv` 与 `Version/4.0`,免得登录页把 WebView 当机器人;
 *  - 把同源请求的 `X-Requested-With` 改成浏览器标准的 `XMLHttpRequest`(WebView 默认会带
 *    包名,Spotify 的登录接口看到会回 internal_error)。
 */
@SuppressLint("SetJavaScriptEnabled")
@Composable
fun SpotifyWebLoginScreen(
    busy: Boolean,
    error: Boolean,
    onBack: () -> Unit,
    onRetry: () -> Unit,
    onSpDc: (String) -> Unit
) {
    var handled by remember { mutableStateOf(false) }
    BackHandler(enabled = !busy) { onBack() }

    // 轮询本机 Cookie:登录成功那一刻 sp_dc 就会出现在 .spotify.com 的 Cookie 里。
    LaunchedEffect(handled) {
        if (handled) return@LaunchedEffect
        while (true) {
            delay(800)
            val cm = CookieManager.getInstance()
            val cookies = listOf(
                cm.getCookie("https://open.spotify.com") ?: "",
                cm.getCookie("https://accounts.spotify.com") ?: ""
            ).joinToString("; ")
            val spDc = SpotifyWebAuth.parseSpDc(cookies)
            if (!spDc.isNullOrBlank()) {
                handled = true
                onSpDc(spDc)
                break
            }
        }
    }

    Column(Modifier.fillMaxSize()) {
        TopBar(
            title = stringResource(R.string.spotify_cookie_login_title),
            onBack = onBack,
            action = {
                if (busy) {
                    CircularProgressIndicator(strokeWidth = 2.dp, modifier = Modifier.size(18.dp))
                }
            }
        )
        Text(
            stringResource(
                if (busy) R.string.spotify_cookie_waiting else R.string.spotify_cookie_login_hint
            ),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp)
        )
        Box(Modifier.fillMaxSize()) {
            AndroidView(
                modifier = Modifier.fillMaxSize(),
                factory = { ctx ->
                    CookieManager.getInstance().apply {
                        setAcceptCookie(true)
                        removeAllCookies(null)
                        flush()
                    }
                    WebView(ctx).apply {
                        layoutParams = ViewGroup.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT,
                            ViewGroup.LayoutParams.MATCH_PARENT
                        )
                        CookieManager.getInstance().setAcceptThirdPartyCookies(this, true)
                        settings.javaScriptEnabled = true
                        settings.domStorageEnabled = true
                        settings.databaseEnabled = true
                        settings.loadWithOverviewMode = true
                        settings.useWideViewPort = true
                        settings.mixedContentMode = WebSettings.MIXED_CONTENT_COMPATIBILITY_MODE
                        settings.javaScriptCanOpenWindowsAutomatically = true
                        settings.userAgentString = WebSettings.getDefaultUserAgent(ctx)
                            .replace("; wv", "")
                            .replace(Regex("""Version/\d+(\.\d+)* """), "")
                        webViewClient = object : WebViewClient() {
                            override fun onPageStarted(view: WebView?, url: String?, favicon: Bitmap?) {
                                view?.evaluateJavascript(XRW_OVERRIDE_JS, null)
                            }

                            override fun onPageFinished(view: WebView?, url: String?) {
                                view?.evaluateJavascript(XRW_OVERRIDE_JS, null)
                                view?.let(::fixSpotifyLoginLayout)
                            }
                        }
                        loadUrl(SpotifyWebAuth.LOGIN_URL)
                    }
                }
            )
            if (error && !busy) {
                Surface(
                    shape = RoundedCornerShape(14.dp),
                    color = MaterialTheme.colorScheme.surface,
                    tonalElevation = 3.dp,
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .padding(16.dp)
                        .fillMaxWidth()
                ) {
                    Column(Modifier.padding(14.dp)) {
                        Text(
                            stringResource(R.string.spotify_cookie_failed),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.error
                        )
                        Spacer(Modifier.height(10.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Button(
                                onClick = {
                                    onRetry()
                                    handled = false
                                },
                                shape = RoundedCornerShape(12.dp)
                            ) {
                                Text(stringResource(R.string.spotify_cookie_retry))
                            }
                            OutlinedButton(onClick = onBack, shape = RoundedCornerShape(12.dp)) {
                                Text(stringResource(R.string.spotify_cookie_back))
                            }
                        }
                    }
                }
            }
        }
    }
}

/**
 * 把同源请求的 X-Requested-With 设成浏览器标准的 XMLHttpRequest;WebView 默认会带
 * "X-Requested-With: <包名>",Spotify 的登录接口看到它会回 internal_error。
 */
private val XRW_OVERRIDE_JS = """
    (function(){
      if (window.__reverbXrw) return; window.__reverbXrw = true;
      var H = 'X-Requested-With', V = 'XMLHttpRequest';
      function same(u){ try { return new URL(u, location.href).origin === location.origin; } catch(e) { return false; } }
      var f = window.fetch;
      window.fetch = function(input, init){
        var url = typeof input === 'string' ? input : (input && input.url) || String(input);
        if (same(url)) {
          init = Object.assign({}, init);
          var h = new Headers(init.headers || (input instanceof Request ? input.headers : undefined));
          if (!h.has(H)) h.set(H, V);
          init.headers = h;
        }
        return f.call(this, input, init);
      };
      var open = XMLHttpRequest.prototype.open, send = XMLHttpRequest.prototype.send;
      XMLHttpRequest.prototype.open = function(m, u){ this.__reverbSame = same(u); return open.apply(this, arguments); };
      XMLHttpRequest.prototype.send = function(){
        if (this.__reverbSame) try { this.setRequestHeader(H, V); } catch(e) {}
        return send.apply(this, arguments);
      };
    })();
""".trimIndent()

/** Spotify 的登录页在 WebView 里有时只算出几十像素高,撑满一次视口。 */
private fun fixSpotifyLoginLayout(webView: WebView) {
    webView.post {
        val h = webView.height.coerceAtLeast(1)
        webView.evaluateJavascript(
            """
            (function(){
              var style = document.getElementById('reverb-login-layout-fix');
              if (!style) {
                style = document.createElement('style');
                style.id = 'reverb-login-layout-fix';
                document.head.appendChild(style);
              }
              style.textContent = 'html,body,#__next{height:${h}px!important;min-height:${h}px!important;}' +
                'main{height:${h}px!important;min-height:${h}px!important;max-height:none!important;position:relative!important;overflow:auto!important;}';
            })();
            """.trimIndent(),
            null
        )
    }
}
