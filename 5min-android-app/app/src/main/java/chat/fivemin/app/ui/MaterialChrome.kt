/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Material 3 / Google-style dialog & bottom-sheet primitives for Mine (and similar) flows.
 */
package chat.fivemin.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.BottomSheetDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.RadioButton
import androidx.compose.material3.RadioButtonDefaults
import androidx.compose.material3.SheetValue
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import chat.fivemin.app.ui.theme.FiveMinColors
import chat.fivemin.app.ui.theme.FiveMinDimens
import chat.fivemin.app.ui.theme.FiveMinType

/** Material dialog corner. */
private val MaterialDialogShape = RoundedCornerShape(FiveMinDimens.radiusDialog)

/** Top corners rounded; bottom stays square so the sheet sits flush. */
private val SheetShape = RoundedCornerShape(
    topStart = FiveMinDimens.radiusSheet,
    topEnd = FiveMinDimens.radiusSheet,
    bottomStart = 0.dp,
    bottomEnd = 0.dp,
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MaterialPickSheet(
    title: String,
    onDismiss: () -> Unit,
    content: @Composable ColumnScope.() -> Unit,
) {
    val sheetState = rememberBottomSheetState(
        initialValue = SheetValue.Hidden,
        enabledValues = setOf(SheetValue.Hidden, SheetValue.Expanded),
    )
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        shape = SheetShape,
        containerColor = FiveMinColors.surface,
        tonalElevation = 0.dp,
        dragHandle = { BottomSheetDefaults.DragHandle(color = FiveMinColors.line) },
    ) {
        SheetHeader(title = title, onClose = onDismiss)
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(max = 520.dp)
                .verticalScroll(rememberScrollState())
                .navigationBarsPadding()
                .padding(horizontal = FiveMinDimens.padX)
                .padding(bottom = FiveMinDimens.spaceLg),
            verticalArrangement = Arrangement.spacedBy(FiveMinDimens.spaceTiny),
            content = content,
        )
    }
}

@Composable
fun MaterialPickRow(
    label: String,
    selected: Boolean,
    onClick: () -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .height(FiveMinDimens.listRowH)
            .clip(RoundedCornerShape(FiveMinDimens.radiusSm))
            .background(if (selected) FiveMinColors.brandSoft else androidx.compose.ui.graphics.Color.Transparent)
            .clickable(onClick = onClick)
            .padding(horizontal = FiveMinDimens.padBody),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(FiveMinDimens.spaceSm),
    ) {
        RadioButton(
            selected = selected,
            onClick = onClick,
            colors = RadioButtonDefaults.colors(
                selectedColor = FiveMinColors.brand,
                unselectedColor = FiveMinColors.muted,
            ),
        )
        Text(
            text = label,
            color = if (selected) FiveMinColors.brandStrong else FiveMinColors.ink,
            fontSize = FiveMinType.bodyLg,
            fontWeight = if (selected) FontWeight.Medium else FontWeight.Normal,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MaterialFormSheet(
    title: String,
    onDismiss: () -> Unit,
    content: @Composable ColumnScope.() -> Unit,
) {
    val sheetState = rememberBottomSheetState(
        initialValue = SheetValue.Hidden,
        enabledValues = setOf(SheetValue.Hidden, SheetValue.Expanded),
    )
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        shape = SheetShape,
        containerColor = FiveMinColors.surface,
        tonalElevation = 0.dp,
        dragHandle = { BottomSheetDefaults.DragHandle(color = FiveMinColors.line) },
    ) {
        SheetHeader(title = title, onClose = onDismiss)
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(horizontal = FiveMinDimens.padX)
                .padding(bottom = FiveMinDimens.spaceLg),
            content = content,
        )
    }
}

@Composable
private fun SheetHeader(title: String, onClose: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = FiveMinDimens.padX)
            .padding(bottom = FiveMinDimens.spaceXs),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = title,
            color = FiveMinColors.ink,
            fontSize = FiveMinType.sheetTitle,
            fontWeight = FontWeight.Medium,
            modifier = Modifier.weight(1f),
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        androidx.compose.foundation.layout.Box(
            modifier = Modifier
                .size(FiveMinDimens.secondaryControlH)
                .clip(CircleShape)
                .background(FiveMinColors.ghostBg)
                .clickable(onClick = onClose),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = Icons.Filled.Close,
                contentDescription = null,
                tint = FiveMinColors.muted,
                modifier = Modifier.size(FiveMinDimens.iconSm),
            )
        }
    }
}

@Composable
fun MaterialAlert(
    onDismissRequest: () -> Unit,
    title: String,
    text: String,
    confirmLabel: String,
    onConfirm: () -> Unit,
    dismissLabel: String? = null,
    onDismiss: (() -> Unit)? = null,
    destructive: Boolean = false,
) {
    MaterialAlertContent(
        onDismissRequest = onDismissRequest,
        title = title,
        confirmLabel = confirmLabel,
        onConfirm = onConfirm,
        dismissLabel = dismissLabel,
        onDismiss = onDismiss,
        destructive = destructive,
    ) {
        Text(
            text = text,
            color = FiveMinColors.muted,
            style = MaterialTheme.typography.bodyMedium,
            lineHeight = 22.sp,
        )
    }
}

@Composable
fun MaterialAlertContent(
    onDismissRequest: () -> Unit,
    title: String,
    confirmLabel: String,
    onConfirm: () -> Unit,
    dismissLabel: String? = null,
    onDismiss: (() -> Unit)? = null,
    destructive: Boolean = false,
    content: @Composable () -> Unit,
) {
    AlertDialog(
        onDismissRequest = onDismissRequest,
        shape = MaterialDialogShape,
        containerColor = FiveMinColors.surface,
        title = {
            Text(
                text = title,
                color = FiveMinColors.ink,
                style = MaterialTheme.typography.headlineSmall,
                fontWeight = FontWeight.SemiBold,
            )
        },
        text = content,
        confirmButton = {
            TextButton(onClick = onConfirm) {
                Text(
                    text = confirmLabel,
                    color = if (destructive) FiveMinColors.danger else FiveMinColors.brandStrong,
                    fontWeight = FontWeight.SemiBold,
                )
            }
        },
        dismissButton = if (dismissLabel != null && onDismiss != null) {
            {
                TextButton(onClick = onDismiss) {
                    Text(
                        text = dismissLabel,
                        color = FiveMinColors.muted,
                        fontWeight = FontWeight.Medium,
                    )
                }
            }
        } else {
            null
        },
    )
}

@Composable
fun MaterialTextAction(
    text: String,
    onClick: () -> Unit,
    emphatic: Boolean = false,
    enabled: Boolean = true,
) {
    TextButton(onClick = onClick, enabled = enabled) {
        Text(
            text = text,
            color = when {
                !enabled -> FiveMinColors.muted.copy(alpha = 0.45f)
                emphatic -> FiveMinColors.brandStrong
                else -> FiveMinColors.muted
            },
            fontWeight = if (emphatic) FontWeight.SemiBold else FontWeight.Medium,
        )
    }
}
