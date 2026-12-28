package com.yuyin.reverb.ui.screens

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class NeteaseLoginTest {
    @Test fun officialHttpsPagesOnly() {
        assertTrue(allowedLoginPage("https", "music.163.com", null, -1))
        assertTrue(allowedLoginPage("https", "dl.reg.163.com", null, 443))
        assertFalse(allowedLoginPage("https", "music.163.com.example.org", null, -1))
        assertFalse(allowedLoginPage("http", "music.163.com", null, -1))
        assertFalse(allowedLoginPage("https", "music.163.com", "user", -1))
        assertFalse(allowedLoginPage("https", "music.163.com", null, 8080))
    }
}
