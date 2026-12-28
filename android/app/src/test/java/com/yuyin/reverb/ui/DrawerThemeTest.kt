package com.yuyin.reverb.ui

import org.junit.Assert.assertEquals
import org.junit.Test

class DrawerThemeTest {
    @Test fun onlySystemThemeFollowsDevice() {
        assertEquals(2, resolvedTheme(0, true))
        assertEquals(1, resolvedTheme(0, false))
        for (mode in 1..3) {
            assertEquals(mode, resolvedTheme(mode, true))
            assertEquals(mode, resolvedTheme(mode, false))
        }
    }
}
