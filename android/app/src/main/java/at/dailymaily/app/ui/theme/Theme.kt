package at.dailymaily.app.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import at.dailymaily.app.R

/** Design-Tokens aus shared/design-tokens.json v1.0 (Design & UX) – Werte nicht in der App ändern, nur dort. */
@Immutable
data class DmColors(
    val bg: Color,
    val surface: Color,
    val ink: Color,
    val muted: Color,
    val line: Color,
    /** Rahmen von Eingabefeldern. */
    val lineStrong: Color,
    /** Balken-Hintergrund. */
    val surfaceSunk: Color,
    /** Balken fremder Antworten. */
    val barNeutral: Color,
    /** Nur „Maily“ im Schriftzug. */
    val brandMaily: Color,
    val accent: Color,
    /** Text auf accent – immer dunkel (Weiß auf Orange erfüllt den Kontrast nicht). */
    val onAccent: Color,
    val accentText: Color,
    val gold: Color,
    val goldSoft: Color,
    val freeze: Color,
    /** Dunkle Navigationsleiste unten und primäre Buttons. */
    val nav: Color,
    val onNav: Color,
    val error: Color,
)

val LightDm = DmColors(
    bg = Color(0xFFFFF7EE), surface = Color(0xFFFFFFFF), ink = Color(0xFF1F1A17), muted = Color(0xFF6B5E55),
    line = Color(0xFFEFE3D6), lineStrong = Color(0xFFC9B6A4), surfaceSunk = Color(0xFFF5EBE0), barNeutral = Color(0xFFCDBBA8),
    brandMaily = Color(0xFFE8552A), accent = Color(0xFFFF6A3D), onAccent = Color(0xFF1F1A17), accentText = Color(0xFFB83A14),
    gold = Color(0xFFFFB03D), goldSoft = Color(0xFFFFF0D6), freeze = Color(0xFFE4F0FB),
    nav = Color(0xFF1F1A17), onNav = Color(0xFFFFF7EE), error = Color(0xFFB3261E),
)

val DarkDm = DmColors(
    bg = Color(0xFF17120F), surface = Color(0xFF231C18), ink = Color(0xFFFFF3E6), muted = Color(0xFFC2B2A3),
    line = Color(0xFF3A2F28), lineStrong = Color(0xFF5E4E43), surfaceSunk = Color(0xFF2E2520), barNeutral = Color(0xFF6E5D50),
    brandMaily = Color(0xFFFF6A3D), accent = Color(0xFFFF6A3D), onAccent = Color(0xFF1F1A17), accentText = Color(0xFFFF9466),
    gold = Color(0xFFFFB03D), goldSoft = Color(0xFF3B2A12), freeze = Color(0xFF1C2C3B),
    // Primärer Button = ink/onInk laut Tokens; die Leiste unten bleibt dunkel
    nav = Color(0xFF0E0B09), onNav = Color(0xFFFFF3E6), error = Color(0xFFF2B8B5),
)

val LocalDm = staticCompositionLocalOf { LightDm }

val Bricolage = FontFamily(Font(R.font.bricolage_grotesque_800, FontWeight.ExtraBold))
val Nunito = FontFamily(
    Font(R.font.nunito_sans_400, FontWeight.Normal),
    Font(R.font.nunito_sans_600, FontWeight.SemiBold),
    Font(R.font.nunito_sans_700, FontWeight.Bold),
    Font(R.font.nunito_sans_800, FontWeight.ExtraBold),
)

private val DmTypography = Typography(
    // Token bigNumber (84) – in der App 72 sp, damit 3-stellige Zahlen auf 360 dp mit großer Schrift passen
    displayLarge = TextStyle(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold, fontSize = 72.sp, lineHeight = 70.sp, letterSpacing = (-2).sp),
    displaySmall = TextStyle(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold, fontSize = 32.sp, lineHeight = 35.sp, letterSpacing = (-0.6).sp), // question
    headlineMedium = TextStyle(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold, fontSize = 24.sp, lineHeight = 28.sp, letterSpacing = (-0.3).sp), // title
    titleLarge = TextStyle(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold, fontSize = 19.sp, lineHeight = 23.sp), // headline
    titleMedium = TextStyle(fontFamily = Nunito, fontWeight = FontWeight.Bold, fontSize = 16.sp, lineHeight = 21.sp), // bodyLarge
    bodyLarge = TextStyle(fontFamily = Nunito, fontWeight = FontWeight.Normal, fontSize = 16.sp, lineHeight = 21.sp),
    bodyMedium = TextStyle(fontFamily = Nunito, fontWeight = FontWeight.Normal, fontSize = 15.sp, lineHeight = 20.sp), // body
    bodySmall = TextStyle(fontFamily = Nunito, fontWeight = FontWeight.SemiBold, fontSize = 13.sp, lineHeight = 17.sp), // caption
    labelLarge = TextStyle(fontFamily = Nunito, fontWeight = FontWeight.ExtraBold, fontSize = 17.sp, lineHeight = 20.sp), // button
    labelMedium = TextStyle(fontFamily = Nunito, fontWeight = FontWeight.ExtraBold, fontSize = 13.sp, lineHeight = 16.sp, letterSpacing = 0.6.sp), // overline
)

object Dm {
    val colors: DmColors @Composable get() = LocalDm.current
    val radiusInput = 14.dp
    val radiusCard = 22.dp
    val radiusQuestion = 28.dp
    /** Android-Mindestgröße für Touch-Ziele (UX: ≥ 44 px), Haupt-Button 56 dp. */
    val touch = 48.dp
    val mainButton = 56.dp
}

@Composable
fun DailyMailyTheme(dark: Boolean = isSystemInDarkTheme(), content: @Composable () -> Unit) {
    val c = if (dark) DarkDm else LightDm
    val scheme = if (dark) {
        darkColorScheme(
            primary = c.accent, onPrimary = c.onAccent, secondary = c.gold, onSecondary = c.onAccent,
            background = c.bg, onBackground = c.ink, surface = c.surface, onSurface = c.ink,
            surfaceVariant = c.line, onSurfaceVariant = c.muted, outline = c.line, error = c.error,
        )
    } else {
        lightColorScheme(
            primary = c.accent, onPrimary = c.onAccent, secondary = c.gold, onSecondary = c.onAccent,
            background = c.bg, onBackground = c.ink, surface = c.surface, onSurface = c.ink,
            surfaceVariant = c.line, onSurfaceVariant = c.muted, outline = c.line, error = c.error,
        )
    }
    CompositionLocalProvider(LocalDm provides c) {
        MaterialTheme(colorScheme = scheme, typography = DmTypography, content = content)
    }
}
