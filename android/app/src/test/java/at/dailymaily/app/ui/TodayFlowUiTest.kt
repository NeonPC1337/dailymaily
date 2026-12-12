package at.dailymaily.app.ui

import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.test.ext.junit.runners.AndroidJUnit4
import at.dailymaily.app.FakeApi
import at.dailymaily.app.data.InMemorySessionStore
import at.dailymaily.app.ui.theme.DailyMailyTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/** UI-Tests (Compose Testing, läuft mit Robolectric ohne Emulator). */
@RunWith(AndroidJUnit4::class)
class TodayFlowUiTest {
    @get:Rule val rule = createComposeRule()

    private fun start(api: FakeApi = FakeApi(), dark: Boolean = false): FakeApi {
        rule.setContent { DailyMailyTheme(dark = dark) { DailyMailyApp(api, InMemorySessionStore(), tickCountdown = false) } }
        rule.waitForIdle()
        return api
    }

    @Test fun spoilerProtection_noResultsBeforeAnswer() {
        start()
        rule.onNodeWithText("Welche Farbe hat deine Hose heute?").assertExists()
        rule.onNodeWithText("Wer bist du?").assertExists()
        rule.onNodeWithText("So hat die Community geantwortet").assertDoesNotExist()
        rule.onNodeWithText("Live-Feed").assertDoesNotExist()
        rule.onNodeWithText("Stadt-Abfrage").assertDoesNotExist()
        rule.onNodeWithTag("submit").performScrollTo().assertIsNotEnabled()
    }

    @Test fun guest_answers_and_seesResults() {
        val api = start()
        rule.onNodeWithTag("guestName").performTextInput("Peter87")
        rule.onNodeWithTag("guestCity").performTextInput("Wien")
        rule.onNodeWithText("Grau").performScrollTo().performClick()
        rule.onNodeWithTag("submit").performScrollTo().assertIsEnabled().performClick()
        rule.waitForIdle()

        assertEquals("Grau", api.answers.single().first)
        rule.onNodeWithText("Wer bist du?").assertDoesNotExist()
        rule.onNodeWithTag("myResult").assertExists()
        rule.onNodeWithText("andere Leute haben dasselbe geantwortet wie du", substring = true).assertExists()
        rule.onNodeWithText("📍 In Wien: 1 andere Person hat", substring = true).assertExists()
        rule.onNodeWithText("So hat die Community geantwortet").performScrollTo().assertExists()
        rule.onNodeWithText("Live-Feed").performScrollTo().assertExists()
        rule.onNodeWithText("🔥 Sichere deinen Streak – dauert 10 Sekunden").performScrollTo().assertExists()
    }

    @Test fun ownAnswer_replacesSelection() {
        val api = start()
        rule.onNodeWithTag("guestName").performTextInput("Peter87")
        rule.onNodeWithTag("guestCity").performTextInput("Wien")
        rule.onNodeWithText("Blau").performScrollTo().performClick()
        rule.onNodeWithTag("ownAnswer").performScrollTo().performTextInput("lila")
        rule.onNodeWithTag("submit").performScrollTo().performClick()
        rule.waitForIdle()
        assertEquals("lila", api.answers.single().first)
    }

    @Test fun cityLookup_afterAnswer() {
        start()
        rule.onNodeWithTag("guestName").performTextInput("Peter87")
        rule.onNodeWithTag("guestCity").performTextInput("Wien")
        rule.onNodeWithText("Grau").performScrollTo().performClick()
        rule.onNodeWithTag("submit").performScrollTo().performClick()
        rule.waitForIdle()
        rule.onNodeWithText("Nachschauen").performScrollTo().performClick()
        rule.waitForIdle()
        rule.onNodeWithText("Top in Graz: Blau (3) · Grau (2)").performScrollTo().assertExists()
    }

    @Test fun tabs_leaderboard_and_profile_darkTheme() {
        start(dark = true)
        rule.onNodeWithTag("tab_Leaderboard").performClick()
        rule.waitForIdle()
        rule.onNodeWithText("Peter87").assertExists()
        rule.onNodeWithTag("tab_Profile").performClick()
        rule.waitForIdle()
        rule.onNodeWithText("Noch kein Account?").assertExists()
    }

    @Test fun headerLogin_opensProfile_andShowsServerError() {
        start()
        rule.onNodeWithTag("headerLogin").performClick()
        rule.waitForIdle()
        rule.onNodeWithTag("authCard").assertExists()
        rule.onNodeWithTag("authUsername").performTextInput("Peter87")
        rule.onNodeWithTag("authPassword").performTextInput("falsch1")
        rule.onNodeWithTag("authSubmit").performScrollTo().performClick()
        rule.waitForIdle()
        rule.onNodeWithText("Username oder Passwort falsch.").performScrollTo().assertExists()
    }

    @Test fun invalidGuestName_showsHint() {
        start()
        rule.onNodeWithTag("guestName").performTextInput("Peter Pan")
        rule.onNodeWithText("3–20 Zeichen, nur Buchstaben, Zahlen, _ . -").assertExists()
    }
}
