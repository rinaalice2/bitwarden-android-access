package com.x8bit.bitwarden.ui.auth.feature.environment

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import com.bitwarden.network.interceptor.AccessHeaders
import com.bitwarden.ui.platform.base.util.standardHorizontalMargin
import com.bitwarden.ui.platform.components.button.BitwardenOutlinedButton
import com.bitwarden.ui.platform.components.field.BitwardenTextField
import com.bitwarden.ui.platform.components.header.BitwardenListHeaderText
import com.bitwarden.ui.platform.components.model.CardStyle
import com.x8bit.bitwarden.R

/** Deliberately excluded from EnvironmentState, SavedStateHandle and action logs. */
internal class AccessDraft {
    var id by mutableStateOf("")
    var secret by mutableStateOf("")
    var name by mutableStateOf("")
    var value by mutableStateOf("")
    var remove by mutableStateOf(false)
    val untouched: Boolean
        get() = !remove && listOf(id, secret, name, value).all { it.isEmpty() }
}

@Composable
internal fun AccessFields(server: String, viewModel: EnvironmentViewModel) {
    val origin = AccessHeaders.origin(server)
    val saved = origin != null && viewModel.accessStore.contains(origin)
    val draft = viewModel.access
    val width = Modifier.fillMaxWidth().standardHorizontalMargin()
    Spacer(Modifier.height(16.dp))
    BitwardenListHeaderText(label = stringResource(R.string.gateway_title), modifier = width)
    if (origin == null) {
        BitwardenListHeaderText(label = stringResource(R.string.gateway_url), modifier = width)
        return
    }
    if (saved) {
        BitwardenOutlinedButton(
            label = stringResource(
                if (draft.remove) R.string.gateway_undo else R.string.gateway_remove,
            ),
            onClick = { draft.remove = !draft.remove },
            modifier = width,
        )
        if (draft.remove) return
    }
    BitwardenListHeaderText(
        label = stringResource(if (saved) R.string.gateway_saved else R.string.gateway_hint, origin),
        modifier = width,
    )
    AccessField(AccessHeaders.CLIENT_ID, draft.id) { draft.id = it }
    AccessField(AccessHeaders.CLIENT_SECRET, draft.secret) { draft.secret = it }
    AccessField(stringResource(R.string.gateway_name), draft.name, hidden = false) { draft.name = it }
    AccessField(stringResource(R.string.gateway_value), draft.value) { draft.value = it }
}

@Composable
private fun AccessField(label: String, value: String, hidden: Boolean = true, onEdit: (String) -> Unit) {
    Spacer(Modifier.height(8.dp))
    BitwardenTextField(
        label = label,
        value = value,
        onValueChange = onEdit,
        cardStyle = CardStyle.Full,
        keyboardType = if (hidden) KeyboardType.Password else KeyboardType.Ascii,
        visualTransformation = if (hidden) PasswordVisualTransformation() else VisualTransformation.None,
        modifier = Modifier.fillMaxWidth().standardHorizontalMargin(),
    )
}
