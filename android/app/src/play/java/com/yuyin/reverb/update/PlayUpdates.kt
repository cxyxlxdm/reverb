package com.yuyin.reverb.update

import android.content.Context
import androidx.compose.runtime.Composable
import okhttp3.OkHttpClient

// Play 负责应用的交付与升级。此构建不包含 APK 下载器、安装器或更新通知。
internal object SelfUpdate {
    @Suppress("UNUSED_PARAMETER")
    fun start(context: Context, http: OkHttpClient) = Unit
}

@Composable
internal fun SelfUpdateHost() = Unit

@Composable
internal fun UpdateSettingRow() = Unit

// 此版本没有可索引的站外更新设置。
internal const val updateSettingTitle = 0
