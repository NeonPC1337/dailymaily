package at.dailymaily.app.util

import androidx.compose.ui.graphics.Color

/** Farbpunkte bei Farbfragen – Werte aus shared/design-tokens.json (color.answerDots). */
object AnswerColors {
    private val map = mapOf(
        "schwarz" to 0xFF1F1A17, "weiß" to 0xFFFFFFFF, "grau" to 0xFF9A9590, "blau" to 0xFF2F5FD0,
        "grün" to 0xFF3F8F5A, "rot" to 0xFFD23B2E, "gelb" to 0xFFF5C431, "beige" to 0xFFE7D3B5,
        "braun" to 0xFF7A5233, "rosa" to 0xFFF2A7C3, "lila" to 0xFF7B57C9, "orange" to 0xFFFF8A3D,
    )

    /** Schlüssel = normalisierte Antwort (klein, ohne Leerzeichen). */
    fun color(option: String): Color? = map[option.lowercase().replace(" ", "")]?.let { Color(it) }

    fun isMulticolor(option: String) = option.lowercase() == "bunt/gemustert"
}
