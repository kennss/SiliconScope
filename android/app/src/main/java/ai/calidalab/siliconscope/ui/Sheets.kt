//
//  File:      Sheets.kt
//  Created:   2027-01-01
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The sheets that slide up over a page, and the parts of the forms in them: grouped rows, text fields,
//             capsule buttons. They look as iOS draws them.
//  Notes:     A sheet is a window of its own, so each sets the design's scale again.
//
package ai.calidalab.siliconscope.ui

import androidx.annotation.DrawableRes
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.BottomSheetDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch

class SheetButton(val text: String, val isEnabled: Boolean = true, val isStrong: Boolean = false, val onClick: (close: () -> Unit) -> Unit)

/**
 * [opensHalf]: it first covers half the screen, so the page behind stays in view, and grows when pulled up.
 * [onClosed] is called once it is off the screen; [content] and the buttons get a function that makes it go.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun Sheet(
    title: String, onClosed: () -> Unit, color: Color, opensHalf: Boolean = false,
    left: SheetButton? = null, right: SheetButton? = null, content: @Composable ColumnScope.(close: () -> Unit) -> Unit,
) {
    // Half of a phone on its side would show nothing but the title.
    val state = rememberModalBottomSheetState(skipPartiallyExpanded = !opensHalf || isLowScreen)
    val scope = rememberCoroutineScope()
    val close: () -> Unit = { scope.launch { state.hide() }.invokeOnCompletion { if (!state.isVisible) onClosed() } }
    val sides = WindowInsets.navigationBars.union(WindowInsets.displayCutout).only(WindowInsetsSides.Horizontal)
    ModalBottomSheet(
        onDismissRequest = onClosed,
        modifier = Modifier.windowInsetsPadding(WindowInsets.statusBars.union(WindowInsets.displayCutout.only(WindowInsetsSides.Top))).padding(top = 8.dp),
        sheetState = state,
        sheetMaxWidth = BottomSheetDefaults.SheetMaxWidth * 2,
        shape = RoundedCornerShape(topStart = 38.dp, topEnd = 38.dp),
        containerColor = color,
        contentColor = Palette.text,
        tonalElevation = 0.dp,
        scrimColor = Color.Black.copy(alpha = 0.5f),
        dragHandle = null,
        contentWindowInsets = { WindowInsets(0) },
    ) {
        DesignScale {
            Column(Modifier.fillMaxWidth().fillMaxHeight().allDay(LocalAllDay.current).windowInsetsPadding(sides)) {
                Box(Modifier.fillMaxWidth().height(16.dp), Alignment.Center) {
                    if (opensHalf) Spacer(Modifier.size(58.dp, 4.dp).background(Color.White.copy(alpha = 0.3f), CircleShape))
                }
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = 16.dp).heightIn(min = 48.dp).padding(bottom = 8.dp),
                    Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
                ) {
                    if (left != null) Capsule(left, close)
                    Line(title, Type.system(17f, FontWeight.SemiBold), Color.White, Modifier.weight(1f).semantics { heading() })
                    if (right != null) Capsule(right, close)
                }
                content(close)
            }
        }
    }
}

@Composable
private fun Capsule(button: SheetButton, close: () -> Unit) {
    val color = Color.White.copy(alpha = if (button.isEnabled) 1f else 0.3f)
    Box(
        Modifier.height(48.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.10f)).border(0.5.dp, Color.White.copy(alpha = 0.12f), CircleShape)
            .then(if (button.isEnabled) Modifier.tap { button.onClick(close) } else Modifier.semantics { disabled() })
            .semantics { role = Role.Button }.padding(horizontal = 20.dp),
        Alignment.Center,
    ) { Line(button.text, Type.system(17f, if (button.isStrong) FontWeight.SemiBold else FontWeight.Normal), color) }
}

/** Rows that belong together, with what they are above and what to know about them below. */
@Composable
fun FormSection(header: String? = null, footer: String? = null, vararg rows: @Composable RowScope.() -> Unit) {
    Column(Modifier.fillMaxWidth().padding(bottom = 18.dp)) {
        if (header != null) {
            Line(
                header, Type.system(17f, FontWeight.SemiBold), Palette.secondary,
                Modifier.padding(start = 20.dp, bottom = 9.dp).semantics { heading() },
            )
        }
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(26.dp)).background(Palette.group)) {
            rows.forEachIndexed { i, row ->
                if (i > 0) Spacer(Modifier.padding(horizontal = 20.dp).fillMaxWidth().height(0.5.dp).background(Palette.separator))
                Row(
                    Modifier.fillMaxWidth().heightIn(min = 52.dp).padding(horizontal = 20.dp, vertical = 8.dp),
                    Arrangement.spacedBy(12.dp), Alignment.CenterVertically, row,
                )
            }
        }
        if (footer != null) {
            Paragraph(footer, Type.system(13f), Palette.secondary, Modifier.padding(start = 20.dp, end = 20.dp, top = 9.dp))
        }
    }
}

@Composable
fun RowScope.FormButton(text: String, @DrawableRes icon: Int? = null, onClick: () -> Unit) {
    Row(
        Modifier.weight(1f).tap(onClick = onClick).semantics { role = Role.Button },
        Arrangement.spacedBy(14.dp), Alignment.CenterVertically,
    ) {
        if (icon != null) Icon(icon, Palette.accent, 24.dp)
        Line(text, Type.system(17f), Palette.accent)
    }
}

/** [title] is the placeholder, and with a [label] in front the text stands at the right. */
@Composable
fun RowScope.FormField(
    title: String, value: String, onChange: (String) -> Unit, label: String? = null,
    isMono: Boolean = true, isSecret: Boolean = false, keyboard: KeyboardType = KeyboardType.Text,
) {
    val allDay = LocalAllDay.current   // the keyboard is another app: typing doesn't touch this one
    if (label != null) Line(label, Type.system(17f), Palette.secondary)
    val align = if (label != null) TextAlign.End else TextAlign.Start
    val style: TextStyle = (if (isMono) Type.mono(Type.system(17f).fontSize.value.sp, FontWeight.Normal) else Type.system(17f))
        .copy(color = Color.White, textAlign = align)
    BasicTextField(
        value, { allDay.touched(); onChange(it) }, Modifier.weight(1f).semantics { contentDescription = label ?: title }, textStyle = style, singleLine = true,
        cursorBrush = SolidColor(Palette.accent),
        visualTransformation = if (isSecret) PasswordVisualTransformation() else VisualTransformation.None,
        keyboardOptions = KeyboardOptions(KeyboardCapitalization.None, autoCorrectEnabled = false, keyboardType = if (isSecret) KeyboardType.Password else keyboard),
    ) { field ->
        Box(contentAlignment = if (label != null) Alignment.CenterEnd else Alignment.CenterStart) {
            if (value.isEmpty()) Line(title, if (isSecret) Type.system(17f) else style, Palette.placeholder)
            field()
        }
    }
}
