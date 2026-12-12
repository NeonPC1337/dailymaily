package at.dailymaily.app.util

import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

/** Zeitzone der Tagesfrage – Wechsel um Mitternacht Wiener Zeit (wie TZ in server.js / worker.js). */
val VIENNA: ZoneId = ZoneId.of("Europe/Vienna")

/** Millisekunden bis zur nächsten Mitternacht in Wien (berücksichtigt Sommer-/Winterzeit). */
fun msUntilViennaMidnight(now: Instant = Instant.now()): Long {
    val local = now.atZone(VIENNA)
    val next = local.toLocalDate().plusDays(1).atStartOfDay(VIENNA)
    return Duration.between(local, next).toMillis()
}

/** Ziel des Countdowns: Server-Angabe (nextQuestionIn) ist maßgeblich, fehlt sie, bis Mitternacht Wien rechnen. */
fun countdownTarget(serverMillis: Long?, nowMs: Long): Long =
    if (serverMillis != null && serverMillis > 0) nowMs + serverMillis
    else nowMs + msUntilViennaMidnight(Instant.ofEpochMilli(nowMs))

/** Format wie im Web: "7:05:09" (Stunden ohne führende Null). Negative Werte → "0:00:00". */
fun formatCountdown(ms: Long): String {
    val total = (ms.coerceAtLeast(0) / 1000)
    val h = total / 3600
    val m = (total / 60) % 60
    val s = total % 60
    return "%d:%02d:%02d".format(Locale.ROOT, h, m, s)
}

private val dateHeader = DateTimeFormatter.ofPattern("EEEE, d. MMMM", Locale.GERMAN)
private val dateShort = DateTimeFormatter.ofPattern("d.M.yyyy", Locale.GERMAN)

/** "Samstag, 12. Dezember" für die Fragekarte. */
fun formatQuestionDate(isoDate: String): String = runCatching { LocalDate.parse(isoDate).format(dateHeader) }.getOrDefault(isoDate)

/** "12.12.2026" für den Verlauf im Profil. */
fun formatShortDate(isoDate: String): String = runCatching { LocalDate.parse(isoDate).format(dateShort) }.getOrDefault(isoDate)
