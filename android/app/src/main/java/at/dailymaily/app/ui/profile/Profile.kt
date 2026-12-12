package at.dailymaily.app.ui.profile

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.clickable
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.sp
import at.dailymaily.app.ui.AuthMode
import at.dailymaily.app.ui.AuthUiState
import at.dailymaily.app.util.Validation
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import at.dailymaily.app.BuildConfig
import at.dailymaily.app.data.ApiException
import at.dailymaily.app.data.Badge
import at.dailymaily.app.data.DailyMailyApi
import at.dailymaily.app.data.HistoryItem
import at.dailymaily.app.data.SessionStore
import at.dailymaily.app.data.User
import at.dailymaily.app.ui.components.DmCard
import at.dailymaily.app.ui.components.DmTextField
import at.dailymaily.app.ui.components.ErrorText
import at.dailymaily.app.ui.components.GhostButton
import at.dailymaily.app.ui.components.Hint
import at.dailymaily.app.ui.components.ListRow
import at.dailymaily.app.ui.components.PrimaryButton
import at.dailymaily.app.ui.components.SectionTitle
import at.dailymaily.app.ui.components.SmallButton
import at.dailymaily.app.ui.theme.Dm
import at.dailymaily.app.util.formatShortDate
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

data class ProfileUiState(
    val history: List<HistoryItem>? = null,
    val historyError: String? = null,
    val serverUrl: String = "",
    val serverSaved: Boolean = false,
)

/** Tab „Profil“ (renderProfile in docs/app.js) plus Server-Adresse (nur in den Apps). */
class ProfileViewModel(private val api: DailyMailyApi, private val session: SessionStore) : ViewModel() {
    private val _state = MutableStateFlow(ProfileUiState())
    val state: StateFlow<ProfileUiState> = _state.asStateFlow()

    init { viewModelScope.launch { _state.update { it.copy(serverUrl = session.serverUrl()) } } }

    fun loadHistory() = viewModelScope.launch {
        try {
            val items = api.history()
            _state.update { it.copy(history = items, historyError = null) }
        } catch (e: ApiException) {
            _state.update { it.copy(historyError = e.message) }
        }
    }

    fun clearHistory() = _state.update { it.copy(history = null, historyError = null) }

    fun onServerUrl(v: String) = _state.update { it.copy(serverUrl = v, serverSaved = false) }

    fun saveServerUrl(onSaved: () -> Unit) = viewModelScope.launch {
        session.setServerUrl(_state.value.serverUrl.trim())
        _state.update { it.copy(serverSaved = true) }
        onSaved()
    }
}

@Composable
fun ProfileScreen(
    me: User?,
    state: ProfileUiState,
    auth: AuthUiState,
    authActions: AuthActions,
    onLogout: () -> Unit,
    onServerUrl: (String) -> Unit,
    onSaveServer: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        if (me == null) {
            AuthCard(auth, authActions)
        } else {
            UserProfile(me, state)
            GhostButton("Ausloggen", onLogout, Modifier.fillMaxWidth())
        }
        ServerCard(state, onServerUrl, onSaveServer)
        Text(
            "DailyMaily für Android · Version ${BuildConfig.VERSION_NAME}",
            style = MaterialTheme.typography.bodySmall, color = Dm.colors.muted,
            modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.Center,
        )
        Spacer(Modifier.height(8.dp))
    }
}

@Composable
private fun UserProfile(me: User, state: ProfileUiState) {
    val c = Dm.colors
    DmCard {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Box(Modifier.size(56.dp).clip(CircleShape).background(c.accent), contentAlignment = Alignment.Center) {
                Text(me.username.take(1).uppercase(), style = MaterialTheme.typography.headlineMedium, color = c.onAccent)
            }
            Column {
                Text(me.username, style = MaterialTheme.typography.titleLarge, color = c.ink)
                Text("📍 ${me.city}", style = MaterialTheme.typography.bodyMedium, color = c.muted)
            }
        }
    }
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Tile("🔥", me.streak.toString(), "Streak", Modifier.weight(1f))
        Tile("🏅", me.bestStreak.toString(), "Bester Streak", Modifier.weight(1f))
    }
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Tile("⭐", me.points.toString(), "Punkte", Modifier.weight(1f))
        Tile("💬", me.totalAnswers.toString(), "Antworten", Modifier.weight(1f))
    }
    DmCard {
        SectionTitle("Level ${me.level}")
        val frac = levelProgress(me.points, me.level, me.nextLevelAt)
        Box(
            Modifier.fillMaxWidth().height(12.dp).clip(RoundedCornerShape(6.dp)).background(c.line)
                .semantics { contentDescription = "Level-Fortschritt ${(frac * 100).roundToInt()} Prozent" },
        ) {
            Box(Modifier.fillMaxWidth(frac).fillMaxHeight().clip(RoundedCornerShape(6.dp)).background(c.gold))
        }
        Hint("Noch ${me.nextLevelAt - me.points} Punkte bis Level ${me.level + 1}. Längere Streaks = mehr Punkte pro Tag!")
    }
    DmCard {
        SectionTitle("Abzeichen")
        me.badges.chunked(4).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                row.forEach { BadgeCell(it, Modifier.weight(1f)) }
                repeat(4 - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
    DmCard {
        SectionTitle("Deine letzten Antworten")
        ErrorText(state.historyError)
        val items = state.history
        if (items != null && items.isEmpty()) Hint("Noch keine Antworten.")
        items?.forEach { h ->
            ListRow(
                start = { Text("${h.emoji} ${formatShortDate(h.date)} – ${h.question}", style = MaterialTheme.typography.bodyMedium, color = c.ink) },
                end = { Text(h.answer, style = MaterialTheme.typography.labelLarge, color = c.accentText) },
            )
        }
    }
}

@Composable
private fun Tile(icon: String, value: String, label: String, modifier: Modifier = Modifier) {
    val c = Dm.colors
    Column(
        modifier.clip(RoundedCornerShape(Dm.radiusCard)).background(c.surface)
            .border(1.dp, c.line, RoundedCornerShape(Dm.radiusCard)).padding(14.dp)
            .semantics(mergeDescendants = true) {},
    ) {
        Text("$icon $value", style = MaterialTheme.typography.headlineMedium, color = c.ink)
        Text(label, style = MaterialTheme.typography.bodySmall, color = c.muted)
    }
}

@Composable
private fun BadgeCell(b: Badge, modifier: Modifier = Modifier) {
    val c = Dm.colors
    val shape = RoundedCornerShape(16.dp)
    Column(
        modifier.heightIn(min = 88.dp).clip(shape)
            .background(if (b.earned) c.goldSoft else c.surface)
            .border(1.dp, if (b.earned) c.gold else c.line, shape)
            .padding(6.dp)
            .semantics(mergeDescendants = true) { contentDescription = b.name + if (b.earned) "" else " (gesperrt)" },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Text(b.emoji, style = MaterialTheme.typography.headlineMedium, modifier = Modifier.alpha(if (b.earned) 1f else 0.35f))
        Text(b.name, style = MaterialTheme.typography.bodySmall, color = if (b.earned) c.ink else c.muted, textAlign = TextAlign.Center, maxLines = 2)
    }
}

@Composable
private fun ServerCard(state: ProfileUiState, onServerUrl: (String) -> Unit, onSave: () -> Unit) {
    DmCard {
        SectionTitle("Server")
        Hint("Adresse des DailyMaily-Servers (Cloudflare Worker oder node server.js), z.B. https://dailymaily.name.workers.dev")
        DmTextField(
            state.serverUrl, onServerUrl, "https://…",
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Uri, imeAction = ImeAction.Done),
        )
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            SmallButton("Speichern", onSave)
            if (state.serverSaved) Hint("Gespeichert ✓")
        }
    }
}

/** Fortschritt zum nächsten Level (0…1). Level n beginnt bei 50·(n−1)² Punkten (StreakText.levelProgress in iOS). */
fun levelProgress(points: Int, level: Int, nextLevelAt: Int): Float {
    val prev = 50 * (level - 1) * (level - 1)
    val span = nextLevelAt - prev
    if (span <= 0) return 0f
    return ((points - prev).toFloat() / span).coerceIn(0f, 1f)
}

data class AuthActions(
    val mode: (AuthMode) -> Unit = {},
    val username: (String) -> Unit = {},
    val city: (String) -> Unit = {},
    val password: (String) -> Unit = {},
    val submit: () -> Unit = {},
)

/** Gast: Einloggen / Account erstellen direkt im Profil-Tab (wie iOS; im Web ein Modal). */
@Composable
private fun AuthCard(state: AuthUiState, a: AuthActions) {
    val c = Dm.colors
    val reg = state.mode == AuthMode.Register
    DmCard(modifier = Modifier.testTag("authCard")) {
        SectionTitle("Noch kein Account?")
        Hint("Mit Account sammelst du Streaks, Punkte, Level und Abzeichen und landest in der Rangliste. Keine E-Mail nötig.")
        Row(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(Dm.radiusInput)).background(c.surfaceSunk).padding(4.dp),
            horizontalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            listOf(AuthMode.Login to "Einloggen", AuthMode.Register to "Account erstellen").forEach { (m, label) ->
                val active = m == state.mode
                Box(
                    Modifier.weight(1f).heightIn(min = Dm.touch).clip(RoundedCornerShape(Dm.radiusInput - 4.dp))
                        .background(if (active) c.surface else c.surfaceSunk)
                        .clickable(role = Role.Tab) { a.mode(m) }
                        .semantics { selected = active },
                    contentAlignment = Alignment.Center,
                ) { Text(label, style = MaterialTheme.typography.labelLarge.copy(fontSize = 15.sp), color = c.ink) }
            }
        }
        DmTextField(
            state.username, a.username, "Username", Modifier.testTag("authUsername"),
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Next),
        )
        if (reg) {
            DmTextField(
                state.city, a.city, "Stadt", Modifier.testTag("authCity"),
                keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Words, imeAction = ImeAction.Next),
            )
        }
        DmTextField(
            state.password, a.password, "Passwort (min. 6 Zeichen)", Modifier.testTag("authPassword"),
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password, imeAction = ImeAction.Done),
            keyboardActions = KeyboardActions(onDone = { a.submit() }),
            visualTransformation = PasswordVisualTransformation(),
        )
        if (reg) Hint("Username: ${Validation.NAME_HINT}. Passwort: mindestens 6 Zeichen.")
        ErrorText(state.error)
        PrimaryButton(
            if (state.busy) "Bitte warten…" else if (reg) "Los geht’s 🔥" else "Einloggen",
            a.submit, Modifier.testTag("authSubmit"), enabled = !state.busy,
        )
    }
}
