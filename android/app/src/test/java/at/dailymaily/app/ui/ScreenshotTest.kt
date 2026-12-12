package at.dailymaily.app.ui

import android.graphics.Bitmap
import android.graphics.Canvas
import androidx.activity.ComponentActivity
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.test.ext.junit.runners.AndroidJUnit4
import at.dailymaily.app.FakeApi
import at.dailymaily.app.data.InMemorySessionStore
import at.dailymaily.app.ui.theme.DailyMailyTheme
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

/** Bildschirmfotos für das Design-Review (landen in app/build/screenshots/). */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(qualifiers = "w360dp-h1600dp-mdpi")
class ScreenshotTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()

    private fun save(name: String) {
        rule.waitForIdle()
        val dir = File("build/screenshots").apply { mkdirs() }
        File(dir, "$name.png").outputStream().use {
            // View direkt zeichnen (captureToImage hängt unter Robolectric beim erzwungenen Neuzeichnen)
            val view = rule.activity.window.decorView
            val bmp = Bitmap.createBitmap(view.width, view.height, Bitmap.Config.ARGB_8888)
            view.draw(Canvas(bmp))
            bmp.compress(Bitmap.CompressFormat.PNG, 100, it)
        }
    }

    private fun flow(dark: Boolean, prefix: String) {
        rule.setContent { DailyMailyTheme(dark = dark) { DailyMailyApp(FakeApi(), InMemorySessionStore(), tickCountdown = false) } }
        save("${prefix}_1_vor_antwort")
        rule.onNodeWithTag("guestName").performTextInput("Peter87")
        rule.onNodeWithTag("guestCity").performTextInput("Wien")
        rule.onNodeWithText("Grau").performScrollTo().performClick()
        rule.onNodeWithTag("submit").performScrollTo().performClick()
        rule.waitForIdle()
        rule.onNodeWithTag("questionCard").performScrollTo()
        save("${prefix}_2_nach_antwort")
        rule.onNodeWithTag("tab_Leaderboard").performClick()
        save("${prefix}_3_rangliste")
        rule.onNodeWithTag("tab_Profile").performClick()
        save("${prefix}_4_profil")
    }

    @Test fun light() = flow(false, "hell")
    @Test fun dark() = flow(true, "dunkel")
}
