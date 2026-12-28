package com.yuyin.reverb.ui.screens

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.data.local.SettingsStore
import com.yuyin.reverb.ui.components.SpectrumPreview

@Composable
internal fun SpectrumPreference(settings: SettingsStore) {
    val context = LocalContext.current
    val enabled by settings.spectrumEnabled.collectAsStateWithLifecycle()
    var preview by rememberSaveable { mutableStateOf(false) }
    var declined by rememberSaveable { mutableStateOf(settings.microphoneDeclined) }
    fun granted() = ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) ==
        PackageManager.PERMISSION_GRANTED

    fun applyPermission(allowed: Boolean) {
        settings.microphoneDeclined = !allowed
        declined = !allowed
        settings.setSpectrumEnabled(allowed)
    }

    val request = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        applyPermission(it)
    }
    val systemSettings = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        applyPermission(granted())
    }
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) {
        if (granted()) declined = false
        else if (settings.spectrumEnabled.value) applyPermission(false)
    }

    SettingSwitch(
        stringResource(R.string.set_spectrum),
        stringResource(if (declined && !enabled) R.string.spectrum_denied else R.string.set_spectrum_sub),
        checked = enabled
    ) { on ->
        if (on) preview = true else settings.setSpectrumEnabled(false)
    }

    if (!preview) return
    val openSettings = declined && !granted()
    AlertDialog(
        onDismissRequest = { preview = false },
        title = { Text(stringResource(R.string.set_spectrum)) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                SpectrumPreview(
                    Modifier.fillMaxWidth().height(100.dp).clip(MaterialTheme.shapes.large)
                        .background(MaterialTheme.colorScheme.surface),
                    MaterialTheme.colorScheme.primary
                )
                Text(stringResource(R.string.spectrum_privacy))
            }
        },
        dismissButton = {
            TextButton(onClick = { preview = false }) { Text(stringResource(R.string.spectrum_keep)) }
        },
        confirmButton = {
            TextButton(onClick = {
                preview = false
                when {
                    granted() -> applyPermission(true)
                    openSettings -> runCatching {
                        systemSettings.launch(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", context.packageName, null)))
                    }.onFailure {
                        Toast.makeText(context, R.string.voice_settings_manual, Toast.LENGTH_LONG).show()
                    }
                    else -> request.launch(Manifest.permission.RECORD_AUDIO)
                }
            }) {
                Text(stringResource(if (openSettings) R.string.voice_open_settings else R.string.spectrum_enable))
            }
        }
    )
}
