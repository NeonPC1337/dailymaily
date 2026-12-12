package at.dailymaily.app.util

/**
 * Eingabeprüfung wie auf dem Server (worker.js: USER_RE, clean(), max. 40 Zeichen).
 * Portiert aus ios/DailyMaily/Core/Rules.swift (AnswerInput, IdentityRules). Längen in UTF-16 wie JavaScript.
 */
object Validation {
    const val ANSWER_MAX = 40
    const val NAME_MAX = 20
    const val CITY_MAX = 40
    const val PASSWORD_MIN = 6
    private val USER_RE = Regex("^[A-Za-z0-9_.-]{3,20}$")
    private val FORBIDDEN = Regex("[\\u0000-\\u001f<>]")

    const val NAME_HINT = "3–20 Zeichen, nur Buchstaben, Zahlen, _ . -"

    /** Kürzt auf [max] UTF-16-Einheiten, ohne ein Emoji (Surrogatpaar) zu zerschneiden. */
    fun cut(input: String, max: Int): String {
        if (input.length <= max) return input
        var end = max
        if (Character.isHighSurrogate(input[end - 1])) end--
        return input.substring(0, end)
    }

    /** Wie clean() auf dem Server: Steuerzeichen und < > entfernen, trimmen, kürzen. */
    fun clean(input: String, max: Int): String = cut(input.replace(FORBIDDEN, "").trim(), max)

    /** Für Textfelder: höchstens [max] Zeichen zulassen (Tippen wird abgeschnitten). */
    fun limit(input: String, max: Int): String = cut(input.replace(FORBIDDEN, ""), max)

    fun remaining(typed: String): Int = ANSWER_MAX - typed.length

    fun isValidAnswer(answer: String): Boolean = clean(answer, ANSWER_MAX).isNotEmpty()

    fun isValidName(name: String): Boolean = USER_RE.matches(name.trim())

    fun isValidCity(city: String): Boolean = clean(city, CITY_MAX).length >= 2

    fun isValidPassword(pw: String): Boolean = pw.length >= PASSWORD_MIN

    /**
     * Die Antwort, die abgeschickt wird (AnswerInput.resolve): eigener Text hat Vorrang vor der angeklickten Vorgabe,
     * eine abgetippte Vorgabe („grau“) wird zur Vorgabe („Grau“). Leer → null.
     */
    fun effectiveAnswer(typed: String, selected: String?, options: List<String>? = null): String? {
        val own = clean(typed, ANSWER_MAX)
        if (own.isNotEmpty()) return options?.firstOrNull { it.equals(own, ignoreCase = true) } ?: own
        return selected?.takeIf { it.isNotEmpty() }
    }

    /** Absenden erlaubt? Gäste brauchen Name (≥ 3) und Stadt (≥ 2) – wie updateSubmit() im Web. */
    fun canSubmit(typed: String, selected: String?, loggedIn: Boolean, guestName: String, guestCity: String): Boolean {
        val answer = effectiveAnswer(typed, selected) ?: return false
        if (!isValidAnswer(answer)) return false
        return loggedIn || (isValidName(guestName) && isValidCity(guestCity))
    }
}
