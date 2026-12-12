package at.dailymaily.app.ui.today

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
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
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import at.dailymaily.app.data.AnswerStat
import at.dailymaily.app.data.FeedItem
import at.dailymaily.app.data.Today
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
import at.dailymaily.app.util.Texts
import at.dailymaily.app.util.formatCountdown
import at.dailymaily.app.util.formatQuestionDate

/** Aktionen des Tabs „Heute“ (damit der Screen ohne ViewModel testbar/vorschaubar bleibt). */
data class TodayActions(
    val reload: () -> Unit = {},
    val select: (String) -> Unit = {},
    val type: (String) -> Unit = {},
    val guestName: (String) -> Unit = {},
    val guestCity: (String) -> Unit = {},
    val submit: () -> Unit = {},
    val cityQuery: (String) -> Unit = {},
    val lookupCity: () -> Unit = {},
    val openRegister: () -> Unit = {},
    val openLogin: () -> Unit = {},
    val share: () -> Unit = {},
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TodayScreen(state: TodayUiState, me: User?, actions: TodayActions, modifier: Modifier = Modifier) {
    val t = state.today
    PullToRefreshBox(
        isRefreshing = state.loading && t != null,
        onRefresh = actions.reload,
        modifier = modifier.fillMaxSize(),
    ) {
        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp, vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            if (t == null) {
                if (state.loadError != null) {
                    DmCard {
                        SectionTitle("Keine Verbindung")
                        ErrorText(state.loadError)
                        PrimaryButton("Nochmal versuchen", actions.reload)
                    }
                } else {
                    Box(Modifier.fillMaxWidth().padding(48.dp), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator(color = Dm.colors.accent)
                    }
                }
                return@Column
            }
            if (me == null && !t.answered) WhoAreYou(state, actions)
            QuestionCard(t, state.countdownMs)
            if (!t.answered) AnswerArea(state, me != null, t, actions)
            else Results(state, me, t, actions)
            TopCities(t)
            Spacer(Modifier.height(8.dp))
        }
    }
}

@Composable
private fun WhoAreYou(state: TodayUiState, actions: TodayActions) {
    DmCard {
        SectionTitle("Wer bist du?")
        Hint("Antworte als Gast mit Name und Stadt – oder erstelle einen Account für Streaks, Punkte & Abzeichen 🔥 (ohne E-Mail).")
        DmTextField(
            state.guestName, actions.guestName, "Name (z.B. Peter87)",
            Modifier.testTag("guestName"),
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Next),
        )
        DmTextField(
            state.guestCity, actions.guestCity, "Stadt",
            Modifier.testTag("guestCity"),
            keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Words, imeAction = ImeAction.Next),
        )
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            SmallButton("Account erstellen", actions.openRegister, Modifier.weight(1f))
            GhostButton("Einloggen", actions.openLogin, Modifier.weight(1f))
        }
    }
}

@Composable
private fun QuestionCard(t: Today, countdownMs: Long) {
    val c = Dm.colors
    Column(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(Dm.radiusQuestion))
            .background(c.accent)
            .padding(22.dp)
            .testTag("questionCard"),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Text(formatQuestionDate(t.date), style = MaterialTheme.typography.labelMedium, color = c.onAccent)
        Text(t.question.emoji, fontSize = 44.sp, modifier = Modifier.semantics { contentDescription = "" })
        Text(
            t.question.text, style = MaterialTheme.typography.headlineMedium, color = c.onAccent,
            modifier = Modifier.semantics { heading() },
        )
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(Texts.answersCount(t.total), style = MaterialTheme.typography.labelMedium, color = c.onAccent)
            Text(
                "Nächste Frage in ${formatCountdown(countdownMs)}",
                style = MaterialTheme.typography.labelMedium, color = c.onAccent,
            )
        }
    }
}

/** Farbpunkte bei Farbfragen (UX: „Antworten mit Farbpunkten“). */
private fun colorDot(option: String): Color? = when (option.lowercase()) {
    "schwarz" -> Color(0xFF1F1A17)
    "weiß" -> Color(0xFFFFFFFF)
    "grau" -> Color(0xFF9A928B)
    "blau" -> Color(0xFF2F6FDE)
    "rot" -> Color(0xFFE0362C)
    "grün" -> Color(0xFF2E9E57)
    "gelb" -> Color(0xFFF7C928)
    "braun" -> Color(0xFF7A4E2D)
    "beige" -> Color(0xFFE3D2B4)
    else -> null
}

@Composable
private fun AnswerArea(state: TodayUiState, loggedIn: Boolean, t: Today, actions: TodayActions) {
    val c = Dm.colors
    val q = t.question
    if (!q.isText) {
        val options = q.options.orEmpty()
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            options.chunked(2).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    row.forEach { o -> OptionButton(o, o == state.selected, { actions.select(o) }, Modifier.weight(1f)) }
                    if (row.size == 1) Spacer(Modifier.weight(1f))
                }
            }
        }
    }
    DmTextField(
        state.typed, actions.type,
        if (q.isText) "Deine Antwort…" else "Oder eigene Antwort eintippen…",
        Modifier.testTag("ownAnswer"),
        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences, imeAction = ImeAction.Send),
        keyboardActions = KeyboardActions(onSend = { actions.submit() }),
    )
    Text(
        "${state.typed.length}/40", style = MaterialTheme.typography.bodySmall, color = c.muted,
        modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.End,
    )
    ErrorText(state.answerError)
    PrimaryButton(
        if (state.submitting) "Wird gesendet…" else "Antwort abschicken",
        actions.submit,
        Modifier.testTag("submit"),
        enabled = state.canSubmit(loggedIn),
    )
}

@Composable
private fun OptionButton(text: String, selected: Boolean, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val c = Dm.colors
    val shape = RoundedCornerShape(Dm.radiusInput)
    Row(
        modifier
            .heightIn(min = 52.dp)
            .clip(shape)
            .background(if (selected) c.goldSoft else c.surface)
            .border(if (selected) 2.dp else 1.dp, if (selected) c.accent else c.line, shape)
            .clickable(role = Role.RadioButton, onClick = onClick)
            .semantics { this.selected = selected }
            .padding(horizontal = 14.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        colorDot(text)?.let { dot ->
            Box(Modifier.size(14.dp).clip(CircleShape).background(dot).border(1.dp, c.line, CircleShape))
        }
        Text(text, style = MaterialTheme.typography.labelLarge, color = c.ink)
    }
}

@Composable
private fun Results(state: TodayUiState, me: User?, t: Today, actions: TodayActions) {
    val c = Dm.colors
    state.reward?.let { rw ->
        DmCard(color = c.goldSoft, border = c.gold, modifier = Modifier.testTag("reward")) {
            Text("+${rw.points} Punkte", style = MaterialTheme.typography.headlineMedium, color = c.ink)
            Text(Texts.rewardStreak(rw.streak), style = MaterialTheme.typography.bodyLarge, color = c.ink)
            rw.newBadges.forEach { b ->
                Text("Neues Abzeichen: ${b.emoji} ${b.name}", style = MaterialTheme.typography.titleMedium, color = c.ink)
            }
        }
    }

    DmCard(modifier = Modifier.testTag("myResult")) {
        Hint("Deine Antwort")
        Text(t.myAnswer.orEmpty(), style = MaterialTheme.typography.titleLarge, color = c.accentText)
        Column(Modifier.semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite }) {
            Text(Texts.sameBig(t), style = MaterialTheme.typography.displayLarge, color = c.ink)
            Text(Texts.sameSub(t), style = MaterialTheme.typography.bodyLarge, color = c.ink)
        }
        t.sameCity?.let { Text(Texts.sameCityLine(it), style = MaterialTheme.typography.bodyMedium, color = c.muted) }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            SmallButton("Teilen", actions.share, Modifier.weight(1f))
            GhostButton("Freunde fragen", actions.share, Modifier.weight(1f))
        }
    }

    if (me == null) {
        DmCard(color = c.goldSoft, border = c.gold) {
            Text("🔥 Streak sichern", style = MaterialTheme.typography.titleMedium, color = c.ink)
            Hint("Mit einem Account sammelst du Streaks, Punkte und Abzeichen – ohne E-Mail.")
            SmallButton("Account erstellen", actions.openRegister)
        }
    }

    CityLookup(state, t, actions)

    t.stats?.let { stats ->
        DmCard {
            SectionTitle("So hat die Community geantwortet")
            stats.forEach { StatRow(it, it.answer.equals(t.myAnswer, ignoreCase = true)) }
        }
    }

    t.feed?.let { feed ->
        DmCard {
            SectionTitle("Live-Feed")
            if (feed.isEmpty()) Hint("Noch keine Einträge.")
            feed.forEach { FeedRow(it) }
        }
    }
}

@Composable
private fun CityLookup(state: TodayUiState, t: Today, actions: TodayActions) {
    val c = Dm.colors
    var showSuggestions by remember { mutableStateOf(false) }
    DmCard(modifier = Modifier.testTag("cityLookup")) {
        SectionTitle("Stadt-Abfrage")
        Hint("Wie viele Leute haben in einer bestimmten Stadt dasselbe geantwortet wie du?")
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
            DmTextField(
                state.cityQuery, { actions.cityQuery(it); showSuggestions = true }, "Stadt, z.B. Graz",
                Modifier.weight(1f).testTag("cityInput"),
                keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Words, imeAction = ImeAction.Search),
                keyboardActions = KeyboardActions(onSearch = { showSuggestions = false; actions.lookupCity() }),
            )
            SmallButton("Nachschauen", { showSuggestions = false; actions.lookupCity() })
        }
        // Vorschläge: Städte, aus denen heute schon jemand geantwortet hat (wie <datalist> im Web)
        val q = state.cityQuery.trim()
        val suggestions = t.allCities.orEmpty()
            .filter { q.isNotEmpty() && it.startsWith(q, ignoreCase = true) && !it.equals(q, ignoreCase = true) }
            .take(5)
        if (showSuggestions && suggestions.isNotEmpty()) {
            Column {
                suggestions.forEach { s ->
                    Text(
                        "📍 $s", style = MaterialTheme.typography.bodyLarge, color = c.ink,
                        modifier = Modifier
                            .fillMaxWidth()
                            .heightIn(min = Dm.touch)
                            .clickable { actions.cityQuery(s); showSuggestions = false; actions.lookupCity() }
                            .padding(vertical = 12.dp),
                    )
                }
            }
        }
        ErrorText(state.cityError)
        state.cityResult?.let { r ->
            Column(Modifier.semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite }) {
                if (r.total == 0) {
                    Hint(Texts.cityEmpty(r))
                } else {
                    Text(r.same.toString(), style = MaterialTheme.typography.displayLarge, color = c.ink)
                    Text(Texts.citySub(r), style = MaterialTheme.typography.bodyMedium, color = c.ink)
                    Text(Texts.cityTop(r), style = MaterialTheme.typography.bodySmall, color = c.muted)
                }
            }
        }
    }
}

@Composable
private fun StatRow(st: AnswerStat, mine: Boolean) {
    val c = Dm.colors
    var shown by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { shown = true }
    val fraction by animateFloatAsState(if (shown) st.pct / 100f else 0f, tween(700), label = "bar")
    Column(Modifier.semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(
                (if (mine) "👉 " else "") + st.answer,
                style = MaterialTheme.typography.bodyMedium,
                fontWeight = if (mine) FontWeight.ExtraBold else FontWeight.SemiBold,
                color = c.ink, modifier = Modifier.weight(1f),
            )
            Text("${Texts.people(st.count)} · ${st.pct} %", style = MaterialTheme.typography.bodySmall, color = c.muted)
        }
        Box(Modifier.fillMaxWidth().height(10.dp).clip(RoundedCornerShape(5.dp)).background(c.line)) {
            Box(
                Modifier.fillMaxWidth(fraction.coerceIn(0f, 1f)).fillMaxHeight()
                    .clip(RoundedCornerShape(5.dp)).background(if (mine) c.accent else c.gold),
            )
        }
    }
}

@Composable
private fun FeedRow(f: FeedItem) {
    val c = Dm.colors
    ListRow(
        start = {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(
                    "${f.name} aus ${f.city}", style = MaterialTheme.typography.bodyMedium, color = c.ink,
                )
                if (f.guest) {
                    Text(
                        "Gast", style = MaterialTheme.typography.labelMedium, color = c.muted,
                        modifier = Modifier.clip(RoundedCornerShape(6.dp)).background(c.line).padding(horizontal = 6.dp, vertical = 1.dp),
                    )
                }
            }
        },
        end = { Text(f.answer, style = MaterialTheme.typography.labelLarge, color = c.accentText) },
    )
}

@Composable
private fun TopCities(t: Today) {
    val c = Dm.colors
    DmCard {
        SectionTitle("Aktivste Städte heute")
        if (t.topCities.isEmpty()) Hint("Noch niemand – sei die/der Erste!")
        t.topCities.forEach { city ->
            ListRow(
                start = { Text("📍 ${city.city}", style = MaterialTheme.typography.bodyMedium, color = c.ink) },
                end = { Text(city.count.toString(), style = MaterialTheme.typography.labelLarge, color = c.ink) },
            )
        }
    }
}
