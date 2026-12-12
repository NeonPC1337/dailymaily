package at.dailymaily.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import at.dailymaily.app.ui.components.DmTextField
import at.dailymaily.app.ui.components.ErrorText
import at.dailymaily.app.ui.components.Hint
import at.dailymaily.app.ui.components.PrimaryButton
import at.dailymaily.app.ui.components.SectionTitle
import at.dailymaily.app.ui.theme.Dm

/** Login / Registrierung – im Web ein Modal, hier ein Dialog (Zurück-Taste schließt ihn). */
@Composable
fun AuthDialog(
    state: AuthUiState,
    onUsername: (String) -> Unit,
    onCity: (String) -> Unit,
    onPassword: (String) -> Unit,
    onSubmit: () -> Unit,
    onSwitch: (AuthMode) -> Unit,
    onClose: () -> Unit,
) {
    val reg = state.mode == AuthMode.Register
    val c = Dm.colors
    Dialog(onDismissRequest = onClose) {
        Column(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(Dm.radiusCard)).background(c.surface).padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                SectionTitle(if (reg) "Account erstellen" else "Einloggen", Modifier.weight(1f))
                Box(
                    Modifier.size(Dm.touch).clip(RoundedCornerShape(50)).clickable(onClick = onClose)
                        .semantics { contentDescription = "Schließen" },
                    contentAlignment = Alignment.Center,
                ) { Text("×", style = MaterialTheme.typography.headlineMedium, color = c.muted) }
            }
            DmTextField(
                state.username, onUsername, "Username", Modifier.testTag("authUsername"),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Next),
            )
            if (reg) {
                DmTextField(
                    state.city, onCity, "Stadt", Modifier.testTag("authCity"),
                    keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Words, imeAction = ImeAction.Next),
                )
            }
            DmTextField(
                state.password, onPassword, "Passwort (min. 6 Zeichen)", Modifier.testTag("authPassword"),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password, imeAction = ImeAction.Done),
                keyboardActions = KeyboardActions(onDone = { onSubmit() }),
                visualTransformation = PasswordVisualTransformation(),
            )
            ErrorText(state.error)
            PrimaryButton(
                if (state.busy) "Bitte warten…" else if (reg) "Los geht’s 🔥" else "Einloggen",
                onSubmit, Modifier.testTag("authSubmit"), enabled = !state.busy,
            )
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
                Hint(if (reg) "Schon registriert?" else "Neu hier?")
                TextButton(onClick = { onSwitch(if (reg) AuthMode.Login else AuthMode.Register) }, modifier = Modifier.heightIn(min = Dm.touch)) {
                    Text(if (reg) "Einloggen" else "Account erstellen", color = c.accentText, style = MaterialTheme.typography.labelLarge)
                }
            }
        }
    }
}
