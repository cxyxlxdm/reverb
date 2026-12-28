package com.yuyin.reverb.util

import java.time.DateTimeException
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.time.format.DateTimeFormatterBuilder
import java.time.format.ResolverStyle
import java.time.temporal.ChronoField
import java.util.Locale

/** 排序与展示共用解析规则。只有日期的源不作跨时区换算。 */
internal object PublicationDate {
    private val weekday = Regex("^[A-Za-z]{3},\\s*")
    private val compactOffset = Regex("([+-]\\d{2})(\\d{2})$")
    private val rss = DateTimeFormatterBuilder().parseCaseInsensitive()
        .appendPattern("d MMM uuuu HH:mm[:ss] z")
        .toFormatter(Locale.ENGLISH).withResolverStyle(ResolverStyle.STRICT)

    fun instant(raw: String, zone: ZoneId = ZoneId.systemDefault()): Instant? {
        val value = raw.trim()
        if (value.isEmpty()) return null
        return try {
            when {
                value.length == 10 -> LocalDate.parse(value).atStartOfDay(zone).toInstant()
                value.first().isDigit() && value.getOrNull(4) == '-' -> {
                    val parsed = DateTimeFormatter.ISO_DATE_TIME.parse(compactOffset.replace(value, "$1:$2"))
                    if (parsed.isSupported(ChronoField.INSTANT_SECONDS)) Instant.from(parsed)
                    else LocalDateTime.from(parsed).atZone(zone).toInstant()
                }
                else -> {
                    val date = compactOffset.replace(value.replaceFirst(weekday, ""), "$1:$2")
                    ZonedDateTime.parse(date, rss).toInstant()
                }
            }
        } catch (_: DateTimeException) {
            null
        }
    }

    fun display(raw: String, locale: Locale, zone: ZoneId = ZoneId.systemDefault()): String {
        val date = instant(raw, zone)?.atZone(zone)?.toLocalDate() ?: return ""
        val pattern = when (locale.language) {
            "zh" -> "uuuu年M月d日"
            "fr", "es" -> "d MMM uuuu"
            else -> "MMM d, uuuu"
        }
        return date.format(DateTimeFormatter.ofPattern(pattern, locale))
    }
}
