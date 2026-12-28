package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.local.BackupManager.Section
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class BackupFormatTest {
    @Test fun rejectUnrecognizedOrWrongSectionTypes() {
        for (text in listOf("<opml/>", "{}", """{"version":2,"settings":{}}""",
            """{"history":"hello","subscriptions":false}""", """{"settings":[]}""",
            """{"history":[]}garbage""", """{"history":""")) {
            assertTrue(text, BackupManager.preview(text).sections.isEmpty())
        }
    }

    @Test fun acceptPartialAndLegacyBackup() {
        val preview = BackupManager.preview("\uFEFF" + """{"version":1,"resumePoints":{},"notes":[]}""")
        assertEquals(setOf(Section.HISTORY, Section.NOTES), preview.sections)
        assertEquals(setOf(Section.SETTINGS), BackupManager.preview("""{"settings":{}}""").sections)
    }
}
