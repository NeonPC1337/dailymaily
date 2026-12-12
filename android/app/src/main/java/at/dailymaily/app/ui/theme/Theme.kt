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

/** Design-Tokens aus claude/tagesfrage-design-ux.md (hell = Standard, dunkel = Option). */
@Immutable
data class DmColors(
    val bg: Color,
    val surface: Color,
    val ink: Color,
    val muted: Color,
    val line: Color,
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
    line = Color(0xFFEFE3D6), accent = Color(0xFFFF6A3D), onAccent = Color(0xFF1F1A17), accentText = Color(0xFFB83A14),
    gold = Color(0xFFFFB03D), goldSoft = Color(0xFFFFF0D6), freeze = Color(0xFFE4F0FB),
    nav = Color(0xFF1F1A17), onNav = Color(0xFFFFF7EE), error = Color(0xFFB3261E),
)

// Dunkles Theme: von Android abgeleitet (UX hat nur hell spezifiziert) – Markenfarben bleiben gleich.
val DarkDm = DmColors(
    bg = Color(0xFF17130F), surface = Color(0xFF241E19), ink = Color(0xFFF6EEE6), muted = Color(0xFFBFB0A3),
    line = Color(0xFF3A3029), accent = Color(0xFFFF6A3D), onAccent = Color(0xFF1F1A17), accentText = Color(0xFFFF9A73),
    gold = Color(0xFFFFB03D), goldSoft = Color(0xFF3A2E17), freeze = Color(0xFF1E2A36),
    nav = Color(0xFF0E0B09), onNav = Color(0xFFF6EEE6), error = Color(0xFFF2B8B5),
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
    displayLarge = TextStyle(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold, fontSize = 56.sp, lineHeight = 60.sp),
    headlineMedium = TextStyle(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold, fontSize = 26.sp, lineHeight = 31.sp),
    titleLarge = TextStyle(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold, fontSize = 20.sp, lineHeight = 25.sp),
    titleMedium = TextStyle(fontFamily = Nunito, fontWeight = FontWeight.ExtraBold, fontSize = 17.sp, lineHeight = 22.sp),
    bodyLarge = TextStyle(fontFamily = Nunito, fontWeight = FontWeight.Normal, fontSize = 16.sp, lineHeight = 22.sp),
    bodyMedium = TextStyle(fontFamily = Nunito, fontWeight = FontWeight.Normal, fontSize = 15.sp, lineHeight = 21.sp),
    bodySmall = TextStyle(fontFamily = Nunito, fontWeight = FontWeight.Normal, fontSize = 13.sp, lineHeight = 18.sp),
    labelLarge = TextStyle(fontFamily = Nunito, fontWeight = FontWeight.ExtraBold, fontSize = 16.sp, lineHeight = 20.sp),
    labelMedium = TextStyle(fontFamily = Nunito, fontWeight = FontWeight.Bold, fontSize = 13.sp, lineHeight = 17.sp),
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
