package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.data.remote.TranscriptFetcher
import okhttp3.OkHttpClient
import org.junit.Assert.assertEquals
import org.junit.Test

class TranscriptGroupingTest {
    private val parser = TranscriptFetcher(OkHttpClient())

    @Test fun speakerAndParagraphSurviveWordMerging() {
        val lines = parser.parse("""[
            {"start":0,"end":0.1,"body":"I","speaker":0,"paragraph":1},
            {"start":0.1,"end":0.2,"body":"see","speaker":0,"paragraph":1},
            {"start":0.2,"end":0.3,"body":"Hi","speaker":1,"paragraph":1},
            {"start":0.3,"end":0.4,"body":"Yes","speaker":1,"paragraph":2},
            {"start":1.9,"end":2.0,"body":"Bye","speaker":1,"paragraph":2}
        ]""", "")!!
        assertEquals(listOf("I see", "Hi", "Yes", "Bye"), lines.map { it.text })
        assertEquals(listOf(false, true, true, true), lines.map { it.paragraphStart })
        assertEquals(2, lines.first().words!!.size)
    }

    @Test fun cuesAndPauseSpacing() {
        for ((a, b) in listOf("<v Anna>" to "<v Bo>", "SPEAKER_01:" to "SPEAKER_02:", "甲：" to "乙：")) {
            val lines = parser.parse("WEBVTT\n\n00:00.000 --> 00:01.000\n${a}Hi\n\n00:01.000 --> 00:02.000\n${b}OK", "")!!
            val first = lines.first()
            val second = lines[1]
            assertEquals(0, transcriptGap(null, first, true))
            assertEquals(20, transcriptGap(first, second, true))
            assertEquals(12, transcriptGap(first, second.copy(paragraphStart = false), true))
            assertEquals(20, transcriptGap(first, second.copy(paragraphStart = false, startMs = 2500), true))
        }
    }
}
