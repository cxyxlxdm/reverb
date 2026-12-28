package com.yuyin.reverb.data.local

import org.junit.Assert.*
import org.junit.Test

class NavigationLayoutTest {
    @Test fun commuteUpgradesOnlyOriginalDefaultOnce() {
        val expected = NavScene(listOf("discover","inbox","music","library"))
        val old = NavScene(listOf("inbox","downloads","music","library"))
        val current = NavigationLayout(activeScene = "commute")
        assertEquals(expected, current.scene)
        fun legacy(scene: NavScene): NavigationLayout {
            val raw = org.json.JSONObject(current.editing(scene).encode())
            raw.remove("defaultsVersion")
            return NavigationLayout.decode(raw.toString())
        }
        assertEquals(expected, legacy(old).scene)
        for (custom in listOf(old.copy(home = "music"), old.copy(musicLanding = "mine"), old.move("music", 0))) {
            assertEquals(custom, legacy(custom).scene)
        }
        assertEquals(old, NavigationLayout.decode(current.editing(old).encode()).scene)
        assertEquals(listOf("discover","inbox","library"), legacy(old).switched("music", false).scene.items)
    }

    @Test fun disableLeavesReachableHomeWithoutRestoringOldPins() {
        val pin = "playlist:" + java.util.UUID.randomUUID()
        val layout = NavigationLayout().editing(NavScene(listOf("music", pin)))
        val disabled = layout.switched("music", false)
        assertEquals(listOf("library"), disabled.scene.items)
        assertFalse(disabled.scenes.values.any { "music" in it.items })
        assertEquals("library", disabled.switched("music", true).scene.home)
    }
    @Test fun repairAndReplace() {
        val s = NavScene(listOf("music","music","radio","bad","queue","inbox","history","notes")).repair(emptySet())
        assertEquals(5, s.items.size)
        assertEquals(s, s.add("downloads"))
        val new = s.add("downloads","music").move("downloads", 3)
        assertEquals("downloads", new.home)
        assertEquals("radio",new.remove("downloads").home)
        assertEquals("library", NavScene(listOf("music")).repair(setOf("music")).home)
        assertEquals("music", NavScene(listOf("music")).remove("music").home)
    }
    @Test fun privacyAndCompatibility() {
        val c = Destinations.channel("https://user:secret@example.org")
        val l = NavigationLayout().editing(NavScene(listOf(c,"music"),musicLanding = "mine"))
        assertFalse(l.encode().contains("secret"))
        assertEquals(l,NavigationLayout.decode(l.encode()))
        assertThrows(NavigationLayout.Newer::class.java) { NavigationLayout.decode("""{"schemaVersion":2}""") }
        assertEquals("local",l.scene.copy(musicLanding="online").repair(emptySet(),false).musicLanding)
        assertTrue(l.copy(disabled=setOf("music")).normalize().scenes.values.none { "music" in it.items })
    }
}
