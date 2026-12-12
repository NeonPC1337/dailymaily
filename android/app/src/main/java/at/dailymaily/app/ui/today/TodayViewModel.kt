package at.dailymaily.app.ui.today

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import at.dailymaily.app.data.ApiException
import at.dailymaily.app.data.CityResult
import at.dailymaily.app.data.DailyMailyApi
import at.dailymaily.app.data.Reward
import at.dailymaily.app.data.SessionStore
import at.dailymaily.app.data.Today
import at.dailymaily.app.data.User
import at.dailymaily.app.util.Validation
import at.dailymaily.app.util.countdownTarget
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

data class TodayUiState(
    val loading: Boolean = true,
    val today: Today? = null,
    val loadError: String? = null,
    val selected: String? = null,
    val typed: String = "",
    val guestName: String = "",
    val guestCity: String = "",
    val submitting: Boolean = false,
    val answerError: String? = null,
    val reward: Reward? = null,
    val cityQuery: String = "",
    val cityResult: CityResult? = null,
    val cityError: String? = null,
    val cityLoading: Boolean = false,
    val countdownMs: Long = 0,
) {
    fun canSubmit(loggedIn: Boolean): Boolean =
        !submitting && today?.answered == false &&
            Validation.canSubmit(typed, selected, loggedIn, guestName, guestCity)

    /** Gast hat einen Namen eingegeben, der nicht den Regeln entspricht (für den roten Hinweis). */
    val nameInvalid: Boolean get() = guestName.isNotBlank() && !Validation.isValidName(guestName)
}

/**
 * Tab „Heute“: Frage laden, Antwort wählen/tippen, abschicken, Ergebnisse, Stadt-Abfrage, Countdown.
 * Logik wie in docs/app.js (renderOptions, updateSubmit, submit, city-form, Countdown).
 *
 * @param onUser wird aufgerufen, wenn der Server nach der Antwort einen aktualisierten User schickt (Streak/Punkte).
 * @param tick Countdown jede Sekunde aktualisieren (in UI-Tests aus).
 */
class TodayViewModel(
    private val api: DailyMailyApi,
    private val session: SessionStore,
    private val onUser: (User) -> Unit = {},
    private val tick: Boolean = true,
    private val now: () -> Long = System::currentTimeMillis,
) : ViewModel() {
    private val _state = MutableStateFlow(TodayUiState())
    val state: StateFlow<TodayUiState> = _state.asStateFlow()

    private var target = 0L
    private var ticker: Job? = null

    init {
        viewModelScope.launch {
            _state.update { it.copy(guestName = session.guestName(), guestCity = session.guestCity()) }
            load()
        }
    }

    fun load() {
        viewModelScope.launch {
            _state.update { it.copy(loading = true, loadError = null) }
            try {
                apply(api.today(), keepReward = false)
            } catch (e: ApiException) {
                _state.update { it.copy(loading = false, loadError = e.message) }
            }
        }
    }

    private fun apply(t: Today, keepReward: Boolean) {
        target = countdownTarget(t.nextQuestionIn, now())
        _state.update {
            it.copy(
                loading = false, loadError = null, today = t,
                reward = if (keepReward) t.reward else null,
                selected = if (t.answered) null else it.selected?.takeIf { s -> t.question.options?.contains(s) == true },
                cityQuery = if (it.cityQuery.isBlank()) t.sameCity?.city ?: "" else it.cityQuery,
                countdownMs = target - now(),
            )
        }
        if (tick && ticker == null) startTicker()
    }

    private fun startTicker() {
        ticker = viewModelScope.launch {
            while (isActive) {
                delay(1000)
                val ms = target - now()
                if (ms <= 0) {
                    // Neue Frage um Mitternacht (Wien): alles zurücksetzen und neu laden
                    target = Long.MAX_VALUE
                    _state.update { it.copy(selected = null, typed = "", reward = null, cityResult = null, cityError = null) }
                    load()
                } else {
                    _state.update { it.copy(countdownMs = ms) }
                }
            }
        }
    }

    /** Antippen einer Vorgabe leert das eigene Feld. */
    fun select(option: String) = _state.update {
        it.copy(selected = if (it.selected == option) null else option, typed = "", answerError = null)
    }

    /** Wer zu tippen beginnt, wählt die angeklickte Vorgabe ab. */
    fun onTyped(text: String) = _state.update {
        val v = Validation.limit(text, Validation.ANSWER_MAX)
        it.copy(typed = v, selected = if (v.isNotBlank()) null else it.selected, answerError = null)
    }

    fun onGuestName(v: String) = _state.update { it.copy(guestName = Validation.limit(v, Validation.NAME_MAX)) }
    fun onGuestCity(v: String) = _state.update { it.copy(guestCity = Validation.limit(v, Validation.CITY_MAX)) }

    fun canSubmit(loggedIn: Boolean): Boolean = _state.value.canSubmit(loggedIn)

    fun submit(loggedIn: Boolean) {
        if (!canSubmit(loggedIn)) return
        val s = _state.value
        val answer = Validation.effectiveAnswer(s.typed, s.selected, s.today?.question?.options) ?: return
        _state.update { it.copy(submitting = true, answerError = null) }
        viewModelScope.launch {
            try {
                val name = if (loggedIn) null else s.guestName.trim()
                val city = if (loggedIn) null else s.guestCity.trim()
                if (!loggedIn) session.setGuest(name!!, city!!)
                val r = api.answer(answer, name, city)
                r.user?.let(onUser)
                _state.update { it.copy(submitting = false, typed = "", selected = null) }
                apply(r, keepReward = true)
            } catch (e: ApiException) {
                _state.update { it.copy(submitting = false, answerError = e.message) }
            }
        }
    }

    fun onCityQuery(v: String) = _state.update { it.copy(cityQuery = Validation.limit(v, Validation.CITY_MAX), cityError = null) }

    fun lookupCity() {
        val name = _state.value.cityQuery.trim()
        if (name.length < 2) {
            _state.update { it.copy(cityError = "Bitte gib eine Stadt ein.", cityResult = null) }
            return
        }
        _state.update { it.copy(cityLoading = true, cityError = null) }
        viewModelScope.launch {
            try {
                val r = api.city(name)
                _state.update { it.copy(cityLoading = false, cityResult = r) }
            } catch (e: ApiException) {
                _state.update { it.copy(cityLoading = false, cityError = e.message, cityResult = null) }
            }
        }
    }
}
