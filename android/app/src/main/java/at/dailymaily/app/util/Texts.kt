package at.dailymaily.app.util

import at.dailymaily.app.data.CityResult
import at.dailymaily.app.data.SameCity
import at.dailymaily.app.data.Today

/** Texte mit Einzahl/Mehrzahl – wörtlich wie in docs/app.js, damit Web, iOS und Android gleich klingen. */
object Texts {
    const val SHARE_URL = "https://neonpc1337.github.io/dailymaily/"

    fun answersCount(n: Int) = "$n ${if (n == 1) "Antwort" else "Antworten"}"

    fun people(n: Int) = "$n ${if (n == 1) "Person" else "Leute"}"

    /** Große Zahl in „Deine Antwort“: Zahl oder 🦄. */
    fun sameBig(t: Today): String = t.sameAsMe?.let { if (it.others == 0) "🦄" else it.others.toString() } ?: ""

    fun sameSub(t: Today): String {
        val s = t.sameAsMe ?: return ""
        return if (s.others == 0) {
            if (t.total == 1) "Du bist heute die/der Erste – noch niemand sonst hat geantwortet."
            else "Niemand sonst hat das geantwortet – du bist ein Unikat!"
        } else {
            "${if (s.others == 1) "andere Person hat" else "andere Leute haben"} dasselbe geantwortet wie du · ${s.pct} % aller Antworten · Platz ${s.rank} der beliebtesten"
        }
    }

    fun sameCityLine(c: SameCity): String =
        if (c.others <= 0) {
            "📍 In ${c.city} hat sonst noch niemand dasselbe geantwortet" +
                if (c.cityTotal > 1) " (${c.cityTotal} Antworten aus ${c.city})." else "."
        } else {
            "📍 In ${c.city}: ${c.others} ${if (c.others == 1) "andere Person hat" else "andere Leute haben"} dasselbe geantwortet · ${c.total} von ${c.cityTotal} Antworten aus ${c.city}"
        }

    fun cityEmpty(r: CityResult) = "Aus ${r.city} hat heute noch niemand geantwortet."

    fun citySub(r: CityResult): String {
        val who = if (r.same == 1) "Person hat" else "Leute haben"
        return "${if (r.isOwnCity) "andere " else ""}$who in ${r.city} ebenfalls „${r.myAnswer}“ geantwortet · ${answersCount(r.total)} aus ${r.city} insgesamt"
    }

    fun cityTop(r: CityResult) = "Top in ${r.city}: " + r.top.joinToString(" · ") { "${it.answer} (${it.count})" }

    fun rewardStreak(streak: Int) = "🔥 $streak ${if (streak == 1) "Tag" else "Tage"} Streak – komm morgen wieder!"

    /** Text für das Android-Teilen-Menü (bis die Share-Karte als Bild kommt). */
    fun shareText(t: Today, streak: Int?): String = buildString {
        append("${t.question.emoji} ${t.question.text}\n")
        append("Meine Antwort: ${t.myAnswer}")
        t.sameAsMe?.let { s ->
            append(if (s.others == 0) " – ich bin ein Unikat 🦄" else " – ${s.others} ${if (s.others == 1) "andere Person" else "andere"} auch")
        }
        t.sameCity?.let { c -> if (c.others > 0) append(", ${c.others} davon in ${c.city}") }
        append("\n")
        if (streak != null && streak > 0) append("🔥 $streak ${if (streak == 1) "Tag" else "Tage"} Streak\n")
        append("Und du? DailyMaily – deine Tagesfrage: $SHARE_URL")
    }
}
