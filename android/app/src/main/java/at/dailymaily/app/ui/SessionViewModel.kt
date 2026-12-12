package at.dailymaily.app.ui

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import at.dailymaily.app.data.ApiException
import at.dailymaily.app.data.DailyMailyApi
import at.dailymaily.app.data.SessionStore
import at.dailymaily.app.data.User
import at.dailymaily.app.util.Validation
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

enum class AuthMode { Login, Register }

data class AuthUiState(
    val open: Boolean = false,
    val mode: AuthMode = AuthMode.Login,
    val username: String = "",
    val city: String = "",
    val password: String = "",
    val busy: Boolean = false,
    val error: String? = null,
)

/**
 * Wer ist eingeloggt? Gemeinsamer Zustand für alle Tabs (entspricht `me` in docs/app.js)
 * plus Login/Registrierung (Modal im Web, Dialog in der App).
 */
class SessionViewModel(private val api: DailyMailyApi, private val session: SessionStore) : ViewModel() {
    private val _me = MutableStateFlow<User?>(null)
    val me: StateFlow<User?> = _me.asStateFlow()

    private val _auth = MutableStateFlow(AuthUiState())
    val auth: StateFlow<AuthUiState> = _auth.asStateFlow()

    /** Einmalige Meldungen (Snackbar), z.B. „Hi Peter87 👋“. */
    private val _messages = MutableStateFlow<String?>(null)
    val messages: StateFlow<String?> = _messages.asStateFlow()

    /** Wird nach Login/Logout erhöht, damit „Heute“ neu lädt. */
    private val _authVersion = MutableStateFlow(0)
    val authVersion: StateFlow<Int> = _authVersion.asStateFlow()

    init { refresh() }

    fun refresh() = viewModelScope.launch {
        _me.value = try { api.me() } catch (e: ApiException) { _me.value }
    }

    fun setUser(user: User) { _me.value = user }

    fun showMessage(text: String) { _messages.value = text }
    fun messageShown() { _messages.value = null }

    fun openAuth(mode: AuthMode) = viewModelScope.launch {
        val cur = _auth.value
        // Bei der Registrierung Gast-Name und Stadt vorausfüllen (wie im Web)
        val prefill = mode == AuthMode.Register && cur.username.isBlank()
        _auth.value = cur.copy(
            open = true, mode = mode, error = null, busy = false,
            username = if (prefill) session.guestName() else cur.username,
            city = if (prefill) session.guestCity() else cur.city,
        )
    }

    fun closeAuth() = _auth.update { it.copy(open = false, password = "", error = null) }
    fun onUsername(v: String) = _auth.update { it.copy(username = Validation.limit(v, Validation.NAME_MAX)) }
    fun onCity(v: String) = _auth.update { it.copy(city = Validation.limit(v, Validation.CITY_MAX)) }
    fun onPassword(v: String) = _auth.update { it.copy(password = v) }

    fun submitAuth() {
        val s = _auth.value
        if (s.busy) return
        _auth.value = s.copy(busy = true, error = null)
        viewModelScope.launch {
            try {
                val user = if (s.mode == AuthMode.Register) {
                    api.register(s.username.trim(), s.city.trim(), s.password)
                } else {
                    api.login(s.username.trim(), s.password)
                }
                _me.value = user
                _auth.value = AuthUiState(username = s.username)
                _authVersion.update { it + 1 }
                showMessage(if (s.mode == AuthMode.Register) "Willkommen, ${user.username}! 🎉" else "Hi ${user.username} 👋")
            } catch (e: ApiException) {
                _auth.update { it.copy(busy = false, error = e.message) }
            }
        }
    }

    fun logout() = viewModelScope.launch {
        try { api.logout() } catch (_: ApiException) { }
        _me.value = null
        _authVersion.update { it + 1 }
        showMessage("Ausgeloggt.")
    }
}
