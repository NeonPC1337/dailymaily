package at.dailymaily.app.ui.leaderboard

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import at.dailymaily.app.data.ApiException
import at.dailymaily.app.data.DailyMailyApi
import at.dailymaily.app.data.Leaderboard
import at.dailymaily.app.data.LeaderboardEntry
import at.dailymaily.app.ui.components.DmCard
import at.dailymaily.app.ui.components.ErrorText
import at.dailymaily.app.ui.components.Hint
import at.dailymaily.app.ui.components.PrimaryButton
import at.dailymaily.app.ui.theme.Dm
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

enum class BoardKey { Streak, Points }

data class LeaderboardUiState(
    val loading: Boolean = false,
    val data: Leaderboard? = null,
    val key: BoardKey = BoardKey.Streak,
    val error: String? = null,
) {
    val rows: List<LeaderboardEntry> get() = data?.let { if (key == BoardKey.Streak) it.byStreak else it.byPoints }.orEmpty()
}

/** Tab „Rangliste“ (loadBoard/renderBoard in docs/app.js). Lädt bei jedem Öffnen des Tabs neu. */
class LeaderboardViewModel(private val api: DailyMailyApi) : ViewModel() {
    private val _state = MutableStateFlow(LeaderboardUiState())
    val state: StateFlow<LeaderboardUiState> = _state.asStateFlow()

    fun load() = viewModelScope.launch {
        _state.update { it.copy(loading = true, error = null) }
        try {
            val d = api.leaderboard()
            _state.update { it.copy(loading = false, data = d) }
        } catch (e: ApiException) {
            _state.update { it.copy(loading = false, error = e.message) }
        }
    }

    fun setKey(k: BoardKey) = _state.update { it.copy(key = k) }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LeaderboardScreen(
    state: LeaderboardUiState,
    myName: String?,
    onKey: (BoardKey) -> Unit,
    onReload: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val c = Dm.colors
    PullToRefreshBox(isRefreshing = state.loading && state.data != null, onRefresh = onReload, modifier = modifier.fillMaxSize()) {
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 16.dp, vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Segmented(state.key, onKey)
            when {
                state.data == null && state.error != null -> DmCard {
                    ErrorText(state.error)
                    PrimaryButton("Nochmal versuchen", onReload)
                }
                state.data == null -> Box(Modifier.fillMaxWidth().padding(48.dp), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator(color = c.accent)
                }
                else -> DmCard {
                    if (state.rows.isEmpty()) Hint("Noch keine Einträge.")
                    state.rows.forEachIndexed { i, u -> BoardRow(i, u, state.key, myName != null && myName == u.username) }
                }
            }
        }
    }
}

@Composable
private fun Segmented(key: BoardKey, onKey: (BoardKey) -> Unit) {
    val c = Dm.colors
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(Dm.radiusInput)).background(c.line).padding(4.dp),
        horizontalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        listOf(BoardKey.Streak to "🔥 Streak", BoardKey.Points to "⭐ Punkte").forEach { (k, label) ->
            val active = k == key
            Box(
                Modifier.weight(1f).heightIn(min = Dm.touch)
                    .clip(RoundedCornerShape(Dm.radiusInput - 4.dp))
                    .background(if (active) c.accent else c.line)
                    .clickable(role = Role.Tab) { onKey(k) }
                    .semantics { selected = active },
                contentAlignment = Alignment.Center,
            ) { Text(label, style = MaterialTheme.typography.labelLarge, color = if (active) c.onAccent else c.ink) }
        }
    }
}

@Composable
private fun BoardRow(i: Int, u: LeaderboardEntry, key: BoardKey, me: Boolean) {
    val c = Dm.colors
    val shape = RoundedCornerShape(Dm.radiusInput)
    Row(
        Modifier.fillMaxWidth().heightIn(min = 56.dp)
            .clip(shape)
            .then(if (me) Modifier.background(c.goldSoft).border(1.5.dp, c.gold, shape) else Modifier)
            .padding(horizontal = 10.dp, vertical = 6.dp)
            .semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text(
            listOf("🥇", "🥈", "🥉").getOrNull(i) ?: (i + 1).toString(),
            style = MaterialTheme.typography.titleMedium, color = c.ink, textAlign = TextAlign.Center,
            modifier = Modifier.width(32.dp),
        )
        Column(Modifier.weight(1f)) {
            Text(u.username, style = MaterialTheme.typography.titleMedium, color = c.ink)
            Text("${u.city} · Level ${u.level}", style = MaterialTheme.typography.bodySmall, color = c.muted)
        }
        Text(
            if (key == BoardKey.Streak) "🔥 ${u.streak}" else "⭐ ${u.points}",
            style = MaterialTheme.typography.titleMedium, color = c.ink,
        )
    }
}
