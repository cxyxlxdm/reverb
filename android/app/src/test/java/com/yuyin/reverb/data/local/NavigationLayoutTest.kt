package com.yuyin.reverb.data.local

import org.junit.Assert.*
import org.junit.Test

class NavigationLayoutTest {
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
