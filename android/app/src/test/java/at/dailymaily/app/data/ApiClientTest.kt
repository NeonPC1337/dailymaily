package at.dailymaily.app.data

import at.dailymaily.app.Samples
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test
import java.io.IOException

class ApiClientTest {
    private class Recorder(var reply: Pair<Int, String> = 200 to "{}", var fail: Boolean = false) : HttpTransport {
        val calls = mutableListOf<Triple<String, String, Map<String, String>>>()
        val bodies = mutableListOf<String?>()
        override fun send(method: String, url: String, headers: Map<String, String>, body: String?): Pair<Int, String> {
            calls += Triple(method, url, headers); bodies += body
            if (fail) throw IOException("offline")
            return reply
        }
    }

    @Test fun today_parsesBeforeAnswer_withoutSpoilers() = runTest {
        val rec = Recorder(200 to Samples.TODAY_BEFORE)
        val t = ApiClient(InMemorySessionStore(url = "https://dm.test/"), rec).today()
        assertEquals("GET", rec.calls[0].first)
        assertEquals("https://dm.test/api/today", rec.calls[0].second)
        assertEquals("👖", t.question.emoji)
        assertEquals(4, t.question.options!!.size)
        assertFalse(t.answered)
        assertNull(t.stats); assertNull(t.feed); assertNull(t.sameAsMe)
        assertEquals(45_296_000L, t.nextQuestionIn)
    }

    @Test fun sendsTokenAndGuestIdHeaders() = runTest {
        val rec = Recorder(200 to """{"user":null}""")
        ApiClient(InMemorySessionStore(token = "a".repeat(64), guestId = "b".repeat(32)), rec).me()
        val h = rec.calls[0].third
        assertEquals("Bearer " + "a".repeat(64), h["Authorization"])
        assertEquals("b".repeat(32), h["X-Guest-Id"])
        assertFalse(h.containsKey("Content-Type"))
    }

    @Test fun guestAnswer_postsJson_andStoresGuestId() = runTest {
        val rec = Recorder(200 to Samples.ANSWER_GUEST)
        val session = InMemorySessionStore()
        val t = ApiClient(session, rec).answer("Grau", "Peter87", "Wien")
        assertEquals("POST", rec.calls[0].first)
        assertEquals("application/json", rec.calls[0].third["Content-Type"])
        assertEquals("""{"answer":"Grau","guestName":"Peter87","guestCity":"Wien"}""", rec.bodies[0])
        assertEquals("0123456789abcdef0123456789abcdef", session.guestId())
        assertEquals(2, t.sameAsMe!!.others)
        assertEquals("Wien", t.sameCity!!.city)
        assertTrue(t.feed!!.first().guest)
    }

    @Test fun userAnswer_omitsGuestFields_andParsesReward() = runTest {
        val rec = Recorder(200 to Samples.ANSWER_USER)
        val t = ApiClient(InMemorySessionStore(token = "c".repeat(64)), rec).answer("super", null, null)
        assertEquals("""{"answer":"super"}""", rec.bodies[0])
        assertEquals(12, t.reward!!.points)
        assertEquals("Erste Antwort", t.reward!!.newBadges.single().name)
        assertEquals("Peter87", t.user!!.username)
        assertTrue(t.question.isText)
    }

    @Test fun login_storesToken_logout_clearsToken() = runTest {
        val session = InMemorySessionStore()
        val rec = Recorder(200 to """{"user":${Samples.USER},"token":"${"d".repeat(64)}"}""")
        val api = ApiClient(session, rec)
        val u = api.login("Peter87", "geheim1")
        assertEquals("Peter87", u.username)
        assertEquals("d".repeat(64), session.token())
        assertEquals("""{"username":"Peter87","password":"geheim1"}""", rec.bodies[0])
        rec.reply = 200 to """{"ok":true,"token":null}"""
        api.logout()
        assertNull(session.token())
    }

    @Test fun logout_clearsTokenEvenWithoutConnection() = runTest {
        val session = InMemorySessionStore(token = "e".repeat(64))
        try { ApiClient(session, Recorder(fail = true)).logout(); fail() } catch (_: ApiException) {}
        assertNull(session.token())
    }

    @Test fun serverError_usesGermanMessage() = runTest {
        val rec = Recorder(409 to """{"error":"Du hast heute schon geantwortet."}""")
        try {
            ApiClient(InMemorySessionStore(), rec).answer("Grau", "Peter87", "Wien"); fail()
        } catch (e: ApiException) {
            assertEquals("Du hast heute schon geantwortet.", e.message)
            assertEquals(409, e.status)
        }
    }

    @Test fun noConnection_message() = runTest {
        try { ApiClient(InMemorySessionStore(), Recorder(fail = true)).today(); fail() } catch (e: ApiException) {
            assertEquals("Keine Verbindung zum Server.", e.message)
        }
    }

    @Test fun missingServerUrl_message() = runTest {
        try { ApiClient(InMemorySessionStore(url = " "), Recorder()).today(); fail() } catch (e: ApiException) {
            assertTrue(e.message!!.startsWith("Keine Server-Adresse"))
        }
    }

    @Test fun city_encodesName() = runTest {
        val rec = Recorder(200 to Samples.CITY)
        val r = ApiClient(InMemorySessionStore(url = "https://dm.test"), rec).city("St. Pölten")
        assertEquals("https://dm.test/api/city?name=St.%20P%C3%B6lten", rec.calls[0].second)
        assertEquals(2, r.same); assertEquals("Blau", r.top.first().answer)
    }

    @Test fun leaderboard_and_unknownFieldsIgnored() = runTest {
        val rec = Recorder(200 to Samples.LEADERBOARD.replace("{\"byStreak\"", "{\"neu\":1,\"byStreak\""))
        val b = ApiClient(InMemorySessionStore(), rec).leaderboard()
        assertEquals("Peter87", b.byPoints.single().username)
    }
}
