package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.ui.theme.actionButtonColors
import android.annotation.SuppressLint
import android.webkit.JavascriptInterface
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.remote.BilibiliSource
import kotlinx.coroutines.launch

/**
 * 短信验证码登录(1.1.5):手机号 → 极验滑块(WebView) → 验证码。
 * 极验用系统 WebView 加载官方 H5 页,用户在网页里手动滑一次,
 * 经 JavascriptInterface 回传 validate / seccode —— 不接三方 SDK。
 */
@Composable
fun SmsLoginPane(onSuccess: () -> Unit) {
    val context = LocalContext.current
    val container = (context.applicationContext as ReverbApp).container
    val source = container.repository.bilibili
    val scope = rememberCoroutineScope()

    var tel by remember { mutableStateOf("") }
    var code by remember { mutableStateOf("") }
    var captcha by remember { mutableStateOf<BilibiliSource.SmsCaptcha?>(null) }
    var captchaKey by remember { mutableStateOf("") }
    var stage by remember { mutableStateOf(Stage.PHONE) }
    var message by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }

    fun fetchCaptcha() {
        scope.launch {
            busy = true; message = ""; code = ""; captchaKey = ""
            val c = runCatching { source.smsCaptcha() }.getOrNull()
            if (c != null) { captcha = c; stage = Stage.SLIDER }
            else message = context.getString(R.string.bili_sms_get_fail)
            busy = false
        }
    }

    fun sendSms(validate: String, seccode: String) {
        val c = captcha ?: return
        scope.launch {
            busy = true
            c.validate = validate
            c.seccode = if (seccode.isBlank()) "$validate|jordan" else seccode
            when (val r = source.smsSend(tel, c)) {
                is BilibiliSource.SmsSendResult.Sent -> {
                    captchaKey = r.captchaKey; stage = Stage.CODE; message = ""
                }
                is BilibiliSource.SmsSendResult.CaptchaFailed ->
                    message = context.getString(R.string.bili_sms_verify_fail)
                is BilibiliSource.SmsSendResult.TooFrequent ->
                    message = context.getString(R.string.bili_sms_freq)
                is BilibiliSource.SmsSendResult.Error ->
                    message = context.getString(R.string.bili_sms_send_fail) + " (${r.reason})"
            }
            busy = false
        }
    }

    fun login() {
        scope.launch {
            busy = true
            when (val r = source.smsLogin(tel, code, captchaKey)) {
                is BilibiliSource.SmsLoginResult.Success -> { message = ""; onSuccess() }
                is BilibiliSource.SmsLoginResult.WrongCode ->
                    message = context.getString(R.string.bili_sms_wrong_code)
                is BilibiliSource.SmsLoginResult.Expired ->
                    message = context.getString(R.string.bili_sms_code_hint)
                is BilibiliSource.SmsLoginResult.Error ->
                    message = context.getString(R.string.bili_sms_login_fail) + " (${r.reason})"
            }
            busy = false
        }
    }

    Column(Modifier.fillMaxSize().padding(16.dp)) {
        Text(stringResource(R.string.bili_sms_title), style = MaterialTheme.typography.titleMedium)
        Spacer(Modifier.height(12.dp))
        when (stage) {
            Stage.PHONE -> {
                OutlinedTextField(
                    value = tel, onValueChange = { tel = it },
                    label = { Text(stringResource(R.string.bili_sms_phone)) },
                    singleLine = true, modifier = Modifier.fillMaxWidth()
                )
                Spacer(Modifier.height(8.dp))
                Button(colors = actionButtonColors(), onClick = { fetchCaptcha() }, enabled = tel.length >= 11 && !busy) {
                    Text(stringResource(R.string.bili_sms_next))
                }
            }
            Stage.SLIDER -> {
                captcha?.let { c ->
                    GeetestWebView(gt = c.gt, challenge = c.challenge,
                                   onResult = { v, s -> sendSms(v, s) },
                                   onError = { message = context.getString(R.string.bili_sms_verify_fail) },
                                   modifier = Modifier.fillMaxWidth().weight(1f))
                }
            }
            Stage.CODE -> {
                Text(stringResource(R.string.bili_sms_sent), style = MaterialTheme.typography.bodySmall)
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(
                    value = code, onValueChange = { code = it },
                    label = { Text(stringResource(R.string.bili_sms_code)) },
                    singleLine = true, modifier = Modifier.fillMaxWidth()
                )
                Spacer(Modifier.height(8.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Button(colors = actionButtonColors(), onClick = { fetchCaptcha() }, enabled = !busy) {
                        Text(stringResource(R.string.bili_sms_resend))
                    }
                    Spacer(Modifier.height(8.dp))
                    Button(colors = actionButtonColors(), onClick = { login() }, enabled = code.length >= 6 && !busy) {
                        Text(stringResource(R.string.bili_sms_login))
                    }
                }
            }
        }
        if (busy) {
            Spacer(Modifier.height(8.dp))
            CircularProgressIndicator()
        }
        if (message.isNotBlank()) {
            Spacer(Modifier.height(8.dp))
            Text(message, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.error)
        }
    }
}

private enum class Stage { PHONE, SLIDER, CODE }

/** 极验滑块 WebView。JS 桥回传 validate / seccode。 */
@SuppressLint("SetJavaScriptEnabled")
@Composable
private fun GeetestWebView(gt: String, challenge: String,
                           onResult: (String, String) -> Unit,
                           onError: () -> Unit,
                           modifier: Modifier = Modifier) {
    AndroidView(factory = { ctx ->
        WebView(ctx).apply {
            settings.javaScriptEnabled = true
            settings.userAgentString = "Mozilla/5.0 (Linux; Android 13) " +
                "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36"
            webViewClient = WebViewClient()
            addJavascriptInterface(object {
                @JavascriptInterface
                fun geetest(validate: String, seccode: String) {
                    post { onResult(validate, seccode) }
                }
                @JavascriptInterface
                fun fail() { post { onError() } }
            }, "reverbBridge")
            val safeGt = jsString(gt)
            val safeCh = jsString(challenge)
            val html = """
              <!DOCTYPE html><html><head><meta charset="utf-8">
              <meta name="viewport" content="width=device-width,initial-scale=1">
              <style>body{margin:0;font-family:sans-serif;display:flex;align-items:center;
              justify-content:center;min-height:100vh}#cap{width:100%;max-width:320px}</style>
              </head><body><div id="cap"></div>
              <script src="https://static.geetest.com/static/js/gt.0.4.9.js"></script>
              <script>
              window.addEventListener('load',function(){
                if(typeof initGeetest!=='function'){reverbBridge.fail();return;}
                initGeetest({gt:$safeGt,challenge:$safeCh,offline:false,
                  new_captcha:true,product:'popup',width:'300px',lang:'zh-cn'},
                function(c){c.appendTo('#cap');
                  c.onSuccess(function(){var r=c.getValidate();
                    if(!r||!r.geetest_validate){reverbBridge.fail();return;}
                    reverbBridge.geetest(r.geetest_validate,r.geetest_seccode);});
                  c.onError(function(){reverbBridge.fail();});});
              });</script></body></html>
            """.trimIndent()
            loadDataWithBaseURL("https://passport.bilibili.com/", html, "text/html", "utf-8", null)
        }
    }, modifier = modifier)
}

private fun jsString(s: String): String {
    val b = StringBuilder("\"")
    for (ch in s) when (ch) {
        '"' -> b.append("\\\"")
        '\\' -> b.append("\\\\")
        '\n' -> b.append("\\n")
        '\r' -> b.append("\\r")
        '\t' -> b.append("\\t")
        else -> b.append(ch)
    }
    return b.append("\"").toString()
}
