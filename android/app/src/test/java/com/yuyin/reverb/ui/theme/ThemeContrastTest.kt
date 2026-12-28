package com.yuyin.reverb.ui.theme

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.luminance
import org.junit.Assert.assertTrue
import org.junit.Test

class ThemeContrastTest {
    private fun checkText(text: Color, bg: Color, label: String) {
        val light = text.luminance() + .05f
        val base = bg.luminance() + .05f
        val ratio = maxOf(light, base) / minOf(light, base)
        assertTrue("$label $text on $bg: $ratio", ratio >= 4.5f)
    }

    @Test fun readableInAllTwelvePalettes() {
        for (a in ACCENTS) {
            for (s in listOf(lightScheme(a), darkScheme(a), whiteScheme(a))) {
                for (bg in listOf(s.background, s.surface, s.surfaceVariant)) {
                    checkText(s.primary, bg, a.label)
                    checkText(s.secondary, bg, a.label)
                    checkText(s.onSurfaceVariant, bg, a.label)
                }
                checkText(s.onPrimaryContainer, s.primaryContainer, "实心按钮 " + a.label)
                checkText(s.onSurfaceVariant, s.surfaceVariant, "禁用按钮 " + a.label)
                checkText(s.onPrimary, s.primary, a.label)
                checkText(s.onSecondary, s.secondary, a.label)
                val strip = s.surface.copy(alpha = .85f).compositeOver(s.background)
                checkText(s.primary, s.primary.copy(alpha = .12f).compositeOver(strip), a.label)
            }
        }
    }

    @Test fun bambooKeepsIndependentFillInkAndDecoration() {
        val bamboo = ACCENTS[3]
        assertTrue(bamboo.primaryLight == Color(0xFF4E8E43))
        for (s in listOf(lightScheme(bamboo), whiteScheme(bamboo))) {
            assertTrue(s.primaryContainer == Color(0xFF366A31))
            assertTrue(s.primary == Color(0xFF386832))
        }
    }
}
