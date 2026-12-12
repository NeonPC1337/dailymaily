package at.dailymaily.app.ui.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import at.dailymaily.app.ui.theme.Dm

@Composable
fun DmCard(
    modifier: Modifier = Modifier,
    color: Color = Dm.colors.surface,
    border: Color? = Dm.colors.line,
    content: @Composable ColumnScope.() -> Unit,
) {
    val shape = RoundedCornerShape(Dm.radiusCard)
    Column(
        modifier
            .fillMaxWidth()
            .clip(shape)
            .background(color)
            .then(if (border != null) Modifier.border(1.dp, border, shape) else Modifier)
            .padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
        content = content,
    )
}

@Composable
fun SectionTitle(text: String, modifier: Modifier = Modifier) {
    Text(text, style = MaterialTheme.typography.titleLarge, color = Dm.colors.ink, modifier = modifier.semantics { heading() })
}

@Composable
fun Hint(text: String, modifier: Modifier = Modifier) {
    Text(text, style = MaterialTheme.typography.bodyMedium, color = Dm.colors.muted, modifier = modifier)
}

@Composable
fun ErrorText(text: String?) {
    if (!text.isNullOrBlank()) Text(text, style = MaterialTheme.typography.bodyMedium, color = Dm.colors.error)
}

/** Primärer Button: dunkel (ink) mit hellem Text, 56 dp hoch. */
@Composable
fun PrimaryButton(text: String, onClick: () -> Unit, modifier: Modifier = Modifier, enabled: Boolean = true) {
    Button(
        onClick = onClick,
        enabled = enabled,
        modifier = modifier.fillMaxWidth().heightIn(min = Dm.mainButton),
        shape = RoundedCornerShape(Dm.radiusInput),
        colors = ButtonDefaults.buttonColors(
            containerColor = Dm.colors.nav, contentColor = Dm.colors.onNav,
            disabledContainerColor = Dm.colors.line, disabledContentColor = Dm.colors.muted,
        ),
    ) { Text(text, style = MaterialTheme.typography.labelLarge) }
}

/** Kleinerer dunkler Button (z.B. „Nachschauen“ neben einem Eingabefeld). */
@Composable
fun SmallButton(text: String, onClick: () -> Unit, modifier: Modifier = Modifier, enabled: Boolean = true) {
    Button(
        onClick = onClick,
        enabled = enabled,
        modifier = modifier.heightIn(min = Dm.touch),
        shape = RoundedCornerShape(Dm.radiusInput),
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 10.dp),
        colors = ButtonDefaults.buttonColors(containerColor = Dm.colors.nav, contentColor = Dm.colors.onNav),
    ) { Text(text, style = MaterialTheme.typography.labelLarge.copy(fontSize = 15.sp)) }
}

@Composable
fun GhostButton(text: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
    OutlinedButton(
        onClick = onClick,
        modifier = modifier.heightIn(min = Dm.touch),
        shape = RoundedCornerShape(Dm.radiusInput),
        border = BorderStroke(1.5.dp, Dm.colors.ink),
        colors = ButtonDefaults.outlinedButtonColors(contentColor = Dm.colors.ink),
    ) { Text(text, style = MaterialTheme.typography.labelLarge.copy(fontSize = 15.sp)) }
}

@Composable
fun DmTextField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default,
    keyboardActions: KeyboardActions = KeyboardActions.Default,
    visualTransformation: VisualTransformation = VisualTransformation.None,
) {
    OutlinedTextField(
        value = value,
        onValueChange = onValueChange,
        modifier = modifier.fillMaxWidth(),
        placeholder = { Text(placeholder, color = Dm.colors.muted) },
        label = null,
        singleLine = true,
        shape = RoundedCornerShape(Dm.radiusInput),
        keyboardOptions = keyboardOptions,
        keyboardActions = keyboardActions,
        visualTransformation = visualTransformation,
        textStyle = MaterialTheme.typography.bodyLarge,
        colors = OutlinedTextFieldDefaults.colors(
            focusedBorderColor = Dm.colors.accent, unfocusedBorderColor = Dm.colors.lineStrong,
            focusedContainerColor = Dm.colors.surface, unfocusedContainerColor = Dm.colors.surface,
            cursorColor = Dm.colors.accentText, focusedTextColor = Dm.colors.ink, unfocusedTextColor = Dm.colors.ink,
        ),
    )
}

/** Kleine Pille in der Kopfzeile („🔥 5“, „⭐ 120“). */
@Composable
fun Pill(text: String, modifier: Modifier = Modifier) {
    Box(
        modifier
            .clip(RoundedCornerShape(50))
            .background(Dm.colors.goldSoft)
            .padding(horizontal = 10.dp, vertical = 5.dp),
        contentAlignment = Alignment.Center,
    ) { Text(text, style = MaterialTheme.typography.labelMedium, color = Dm.colors.ink) }
}

/** Zeile „Name …… Wert“ für Listen (Feed, Städte, Verlauf). */
@Composable
fun ListRow(start: @Composable () -> Unit, end: @Composable () -> Unit, modifier: Modifier = Modifier) {
    Row(
        modifier.fillMaxWidth().heightIn(min = 40.dp).padding(vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(Modifier.weight(1f)) { start() }
        end()
    }
}
