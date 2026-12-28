package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.data.local.Stamp
import java.time.YearMonth
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Test

class StampCalendarTest {
    @Test fun localBoundaryUnknownAndSameDay() {
        fun row(id: String, t: Long) = Stamp(id, "静", "a", "b", t)
        val rows = listOf(row("a", 0), row("b", 1709251199000), row("c", 1709251200000),
            row("c", 1709251201000), row("d", 1709251202))
        val book = StampCalendar(rows, ZoneId.of("UTC"))
        assertEquals(1, book.unknown.size)
        assertEquals(1, book.months[YearMonth.of(2024, 2)]?.get(29)?.size)
        assertEquals(2, book.months[YearMonth.of(2024, 3)]?.get(1)?.size)
        assertEquals(1, StampCalendar(rows, ZoneId.of("Asia/Shanghai")).months.size)
    }
}
