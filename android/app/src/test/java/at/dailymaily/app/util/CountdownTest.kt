package at.dailymaily.app.util

import org.junit.Assert.assertEquals
import org.junit.Test
import java.time.Instant

class CountdownTest {
    @Test fun format_likeWeb() {
        assertEquals("0:00:00", formatCountdown(0))
        assertEquals("0:00:00", formatCountdown(-5000))
        assertEquals("0:00:59", formatCountdown(59_999))
        assertEquals("7:05:09", formatCountdown((7 * 3600 + 5 * 60 + 9) * 1000L))
        assertEquals("23:59:59", formatCountdown(86_399_000))
    }

    @Test fun midnightVienna_winterTime() {
        // 12.12.2026 10:00 UTC = 11:00 Wien (UTC+1) → 13 h bis Mitternacht
        assertEquals(13 * 3600_000L, msUntilViennaMidnight(Instant.parse("2026-12-12T10:00:00Z")))
    }

    @Test fun midnightVienna_summerTime() {
        // 1.7.2026 20:30 UTC = 22:30 Wien (UTC+2) → 1,5 h
        assertEquals(90 * 60_000L, msUntilViennaMidnight(Instant.parse("2026-07-01T20:30:00Z")))
    }

    @Test fun midnightVienna_justAfterMidnight() {
        // 23:00:01 UTC im Winter = 00:00:01 Wien → fast 24 h
        assertEquals(86_399_000L, msUntilViennaMidnight(Instant.parse("2026-12-12T23:00:01Z")))
    }

    @Test fun midnightVienna_dayOfClockChange() {
        // 29.3.2026 hat in Wien nur 23 Stunden (Uhr springt 2→3). 00:00 Wien = 28.3. 23:00 UTC.
        assertEquals(23 * 3600_000L, msUntilViennaMidnight(Instant.parse("2026-03-28T23:00:00Z")))
        // 25.10.2026 hat 25 Stunden. 00:00 Wien (UTC+2) = 24.10. 22:00 UTC.
        assertEquals(25 * 3600_000L, msUntilViennaMidnight(Instant.parse("2026-10-24T22:00:00Z")))
    }

    @Test fun dates_german() {
        assertEquals("Samstag, 12. Dezember", formatQuestionDate("2026-12-12"))
        assertEquals("12.12.2026", formatShortDate("2026-12-12"))
        assertEquals("kaputt", formatQuestionDate("kaputt"))
    }

    @Test fun target_prefersServer_elseViennaMidnight() {
        val now = Instant.parse("2026-12-12T10:00:00Z").toEpochMilli()
        assertEquals(now + 5000, countdownTarget(5000, now))
        assertEquals(now + 13 * 3600_000L, countdownTarget(0, now))
        assertEquals(now + 13 * 3600_000L, countdownTarget(null, now))
    }
}
