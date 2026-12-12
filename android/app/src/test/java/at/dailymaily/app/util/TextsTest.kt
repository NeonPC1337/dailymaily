package at.dailymaily.app.util

import at.dailymaily.app.Samples
import at.dailymaily.app.data.ApiClient
import at.dailymaily.app.data.CityResult
import at.dailymaily.app.data.SameCity
import at.dailymaily.app.data.Today
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class TextsTest {
    private fun today(s: String) = ApiClient.json.decodeFromString<Today>(s)

    @Test fun sameAsMe_texts() {
        val t = today(Samples.ANSWER_GUEST)
        assertEquals("2", Texts.sameBig(t))
        assertEquals("andere Leute haben dasselbe geantwortet wie du · 75 % aller Antworten · Platz 1 der beliebtesten", Texts.sameSub(t))
        val first = today(Samples.ANSWER_USER)
        assertEquals("🦄", Texts.sameBig(first))
        assertEquals("Du bist heute die/der Erste – noch niemand sonst hat geantwortet.", Texts.sameSub(first))
    }

    @Test fun sameCity_texts() {
        assertEquals(
            "📍 In Wien: 1 andere Person hat dasselbe geantwortet · 2 von 3 Antworten aus Wien",
            Texts.sameCityLine(SameCity("Wien", 1, 2, 3)),
        )
        assertEquals("📍 In Linz hat sonst noch niemand dasselbe geantwortet.", Texts.sameCityLine(SameCity("Linz", 0, 1, 1)))
    }

    @Test fun city_texts() {
        val r = CityResult("Graz", false, "Grau", 5, 2, emptyList())
        assertEquals("Leute haben in Graz ebenfalls „Grau“ geantwortet · 5 Antworten aus Graz insgesamt", Texts.citySub(r))
        assertEquals("Aus Linz hat heute noch niemand geantwortet.", Texts.cityEmpty(r.copy(city = "Linz", total = 0)))
    }

    @Test fun share_containsQuestionAnswerAndLink() {
        val s = Texts.shareText(today(Samples.ANSWER_GUEST), 5)
        assertTrue(s.contains("Welche Farbe hat deine Hose heute?"))
        assertTrue(s.contains("Meine Antwort: Grau – 2 andere auch, 1 davon in Wien"))
        assertTrue(s.contains("🔥 5 Tage Streak"))
        assertTrue(s.endsWith(Texts.SHARE_URL))
    }
}
