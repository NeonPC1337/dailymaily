package at.dailymaily.app.ui

import android.content.Intent
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.Star
import androidx.compose.material3.Icon
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.width
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import at.dailymaily.app.R
import at.dailymaily.app.data.DailyMailyApi
import at.dailymaily.app.data.SessionStore
import at.dailymaily.app.ui.components.Pill
import at.dailymaily.app.ui.leaderboard.LeaderboardScreen
import at.dailymaily.app.ui.leaderboard.LeaderboardViewModel
import at.dailymaily.app.ui.profile.AuthActions
import at.dailymaily.app.ui.profile.ProfileScreen
import at.dailymaily.app.ui.profile.ProfileViewModel
import at.dailymaily.app.ui.theme.Dm
import at.dailymaily.app.ui.today.TodayActions
import at.dailymaily.app.ui.today.TodayScreen
import at.dailymaily.app.ui.today.TodayViewModel
import at.dailymaily.app.util.Texts
import kotlinx.coroutines.launch

// UI-Icons als Strich-Icons (UX: Emojis nur als Inhalt der Fragen)
enum class Tab(val label: String, val icon: ImageVector) {
    Today("Heute", Icons.Outlined.Home), Leaderboard("Rangliste", Icons.Outlined.Star), Profile("Profil", Icons.Outlined.Person)
}

/**
 * Wurzel der App: Kopfzeile, Inhalt des aktiven Tabs, dunkle Navigationsleiste unten, Login-Dialog.
 * Abhängigkeiten werden hereingereicht, damit UI-Tests eine Fake-API verwenden können.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun DailyMailyApp(api: DailyMailyApi, session: SessionStore, tickCountdown: Boolean = true) {
    val sessionVm: SessionViewModel = viewModel { SessionViewModel(api, session) }
    val me by sessionVm.me.collectAsStateWithLifecycle()
    val todayVm: TodayViewModel = viewModel { TodayViewModel(api, session, onUser = sessionVm::setUser, tick = tickCountdown) }
    val boardVm: LeaderboardViewModel = viewModel { LeaderboardViewModel(api) }
    val profileVm: ProfileViewModel = viewModel { ProfileViewModel(api, session) }

    val todayState by todayVm.state.collectAsStateWithLifecycle()
    val boardState by boardVm.state.collectAsStateWithLifecycle()
    val profileState by profileVm.state.collectAsStateWithLifecycle()
    val auth by sessionVm.auth.collectAsStateWithLifecycle()
    val message by sessionVm.messages.collectAsStateWithLifecycle()
    val authVersion by sessionVm.authVersion.collectAsStateWithLifecycle()

    var tab by rememberSaveable { mutableStateOf(Tab.Today) }
    val snackbar = remember { SnackbarHostState() }
    val scope = rememberCoroutineScope()
    val context = LocalContext.current

    // Android: Zurück-Taste führt aus Rangliste/Profil zurück zu „Heute“ (iOS hat keine Zurück-Taste).
    BackHandler(enabled = tab != Tab.Today) { tab = Tab.Today }

    LaunchedEffect(authVersion) { if (authVersion > 0) todayVm.load() }
    LaunchedEffect(tab, me?.username) {
        when (tab) {
            Tab.Leaderboard -> boardVm.load()
            Tab.Profile -> if (me != null) { sessionVm.refresh(); profileVm.loadHistory() } else profileVm.clearHistory()
            Tab.Today -> Unit
        }
    }
    LaunchedEffect(message) { message?.let { snackbar.showSnackbar(it); sessionVm.messageShown() } }
    // Neue Abzeichen zusätzlich als Snackbar (Toast im Web)
    LaunchedEffect(todayState.reward) {
        todayState.reward?.newBadges?.forEach { b -> snackbar.showSnackbar("${b.emoji} Abzeichen freigeschaltet: ${b.name}") }
    }

    val share = {
        todayState.today?.takeIf { it.answered }?.let { t ->
            val send = Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(Intent.EXTRA_SUBJECT, "DailyMaily – deine Tagesfrage")
                putExtra(Intent.EXTRA_TEXT, Texts.shareText(t, me?.streak))
            }
            context.startActivity(Intent.createChooser(send, "Teilen"))
        }
        Unit
    }

    Scaffold(
        containerColor = Dm.colors.bg,
        contentWindowInsets = WindowInsets(0),
        snackbarHost = { SnackbarHost(snackbar) },
        topBar = {
            Header(me?.streak, me?.points, onLogin = { sessionVm.openAuth(AuthMode.Login); tab = Tab.Profile })
        },
        bottomBar = { BottomBar(tab) { tab = it } },
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding).consumeWindowInsets(padding).imePadding()) {
            when (tab) {
                Tab.Today -> TodayScreen(
                    todayState, me,
                    TodayActions(
                        reload = todayVm::load,
                        select = { todayVm.select(it) },
                        type = { todayVm.onTyped(it) },
                        guestName = { todayVm.onGuestName(it) },
                        guestCity = { todayVm.onGuestCity(it) },
                        submit = { todayVm.submit(me != null) },
                        cityQuery = { todayVm.onCityQuery(it) },
                        lookupCity = todayVm::lookupCity,
                        openRegister = { sessionVm.openAuth(AuthMode.Register); tab = Tab.Profile },
                        openLogin = { sessionVm.openAuth(AuthMode.Login); tab = Tab.Profile },
                        share = share,
                    ),
                )
                Tab.Leaderboard -> LeaderboardScreen(boardState, me?.username, boardVm::setKey, { boardVm.load() })
                Tab.Profile -> ProfileScreen(
                    me, profileState, auth,
                    AuthActions(
                        mode = { sessionVm.openAuth(it) },
                        username = sessionVm::onUsername, city = sessionVm::onCity, password = sessionVm::onPassword,
                        submit = sessionVm::submitAuth,
                    ),
                    onLogout = { sessionVm.logout() },
                    onServerUrl = profileVm::onServerUrl,
                    onSaveServer = {
                        profileVm.saveServerUrl {
                            sessionVm.refresh(); todayVm.load()
                            scope.launch { snackbar.showSnackbar("Server gespeichert.") }
                        }
                    },
                )
            }
        }
    }

}

@Composable
private fun Header(streak: Int?, points: Int?, onLogin: () -> Unit) {
    val c = Dm.colors
    Row(
        Modifier.fillMaxWidth().background(c.bg).statusBarsPadding().padding(horizontal = 16.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Image(painterResource(R.drawable.dm_logo), contentDescription = null, modifier = Modifier.size(36.dp))
        Spacer(Modifier.width(10.dp))
        Column(Modifier.weight(1f)) {
            Text(
                buildAnnotatedString {
                    append("Daily")
                    withStyle(SpanStyle(color = c.brandMaily)) { append("Maily") }
                },
                style = MaterialTheme.typography.titleLarge.copy(fontSize = 21.sp), color = c.ink,
            )
            Text("deine Tagesfrage", style = MaterialTheme.typography.bodySmall, color = c.muted)
        }
        if (streak != null && points != null) {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) { Pill("🔥 $streak"); Pill("⭐ $points") }
        } else {
            Text(
                "Einloggen", style = MaterialTheme.typography.labelLarge, color = c.accentText,
                modifier = Modifier.testTag("headerLogin").heightIn(min = Dm.touch).clip(RoundedCornerShape(8.dp)).clickable(onClick = onLogin)
                    .padding(horizontal = 8.dp, vertical = 14.dp),
            )
        }
    }
}

@Composable
private fun BottomBar(active: Tab, onSelect: (Tab) -> Unit) {
    val c = Dm.colors
    Row(
        Modifier.fillMaxWidth().background(c.nav).navigationBarsPadding().padding(horizontal = 8.dp, vertical = 6.dp),
        horizontalArrangement = Arrangement.SpaceEvenly,
    ) {
        Tab.entries.forEach { t ->
            val sel = t == active
            Column(
                Modifier.weight(1f).heightIn(min = 56.dp).clip(RoundedCornerShape(14.dp))
                    .background(if (sel) c.accent else c.nav)
                    .clickable(role = Role.Tab) { onSelect(t) }
                    .semantics { selected = sel }
                    .testTag("tab_${t.name}")
                    .padding(vertical = 6.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
            ) {
                Icon(t.icon, contentDescription = null, tint = if (sel) c.onAccent else c.onNav)
                Text(t.label, style = MaterialTheme.typography.bodySmall, color = if (sel) c.onAccent else c.onNav)
            }
        }
    }
}
