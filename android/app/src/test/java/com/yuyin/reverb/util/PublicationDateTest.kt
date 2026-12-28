package com.yuyin.reverb.util

import java.time.ZoneId
import java.util.Locale
import org.junit.Assert.*
import org.junit.Test

class PublicationDateTest {
    private val cn = ZoneId.of("Asia/Shanghai")
    private val west = ZoneId.of("America/Los_Angeles")
    private val spanish = Locale.forLanguageTag("es-ES")

    @Test fun monthLanguageFollowsUiEvenWhenDefaultIsDifferent() {
        val original = Locale.getDefault()
        try {
            Locale.setDefault(spanish)
            assertEquals("2026年12月26日", PublicationDate.display("2026-12-26", Locale.CHINA, west))
            Locale.setDefault(Locale.CHINA)
            assertEquals("26 dic 2026", PublicationDate.display("2026-12-26", spanish, cn))
        } finally {
            Locale.setDefault(original)
        }
    }

    @Test fun sameInstantCrossesYearOnlyInTheEast() {
        for (raw in listOf("2026-12-31T18:00:00.000Z", "2026-12-31T13:00:00-0500",
            "Thu, 31 Dec 2026 13:00:00 -05:00", "31 Dec 2026 18:00:00 GMT",
            "Thu, 31 Dec 2026 13:00 -0500")) {
            assertEquals(raw, "2027年1月1日", PublicationDate.display(raw, Locale.CHINA, cn))
            assertEquals(raw, "Dec 31, 2026", PublicationDate.display(raw, Locale.US, west))
        }
    }

    @Test fun invalidDatesStayHiddenAndLocalDatesStayLocal() {
        for (raw in listOf("", "2026-02-30", "2026-12-26Tgarbage", "broken RSS 2026",
            "Fri, 31 Feb 2026 12:00:00 GMT")) {
            assertEquals(raw, "", PublicationDate.display(raw, Locale.CHINA, cn))
        }
        assertEquals("Jan 1, 2027", PublicationDate.display("2027-01-01T00:00:01", Locale.US, west))
    }
}
