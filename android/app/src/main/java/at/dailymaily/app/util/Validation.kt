package at.dailymaily.app.util

/** Eingabeprüfung wie im Web-Frontend und auf dem Server (worker.js: USER_RE, clean(), max. 40 Zeichen). */
object Validation {
    const val ANSWER_MAX = 40
    const val NAME_MAX = 20
    const val CITY_MAX = 40
    const val PASSWORD_MIN = 6
    private val USER_RE = Regex("^[A-Za-z0-9_.-]{3,20}$")
    private val FORBIDDEN = Regex("[\\u0000-\\u001f<>]")

    /** Wie clean() auf dem Server: Steuerzeichen und < > entfernen, trimmen, kürzen. */
    fun clean(input: String, max: Int): String = input.replace(FORBIDDEN, "").trim().take(max)

    /** Für Textfelder: höchstens [max] Zeichen zulassen (Tippen wird abgeschnitten). */
    fun limit(input: String, max: Int): String = input.replace(FORBIDDEN, "").take(max)

    fun isValidAnswer(answer: String): Boolean = clean(answer, ANSWER_MAX).isNotEmpty()

    fun isValidName(name: String): Boolean = USER_RE.matches(name.trim())

    fun isValidCity(city: String): Boolean = clean(city, CITY_MAX).length >= 2

    fun isValidPassword(pw: String): Boolean = pw.length >= PASSWORD_MIN

    /** Die Antwort, die abgeschickt wird: eigener Text hat Vorrang vor der angeklickten Vorgabe (wie currentAnswer()). */
    fun effectiveAnswer(typed: String, selected: String?): String? = typed.trim().ifEmpty { null } ?: selected

    /** Absenden erlaubt? Gäste brauchen Name (≥ 3) und Stadt (≥ 2) – wie updateSubmit() im Web. */
    fun canSubmit(typed: String, selected: String?, loggedIn: Boolean, guestName: String, guestCity: String): Boolean {
        val answer = effectiveAnswer(typed, selected) ?: return false
        if (!isValidAnswer(answer)) return false
        return loggedIn || (guestName.trim().length >= 3 && guestCity.trim().length >= 2)
    }
}
