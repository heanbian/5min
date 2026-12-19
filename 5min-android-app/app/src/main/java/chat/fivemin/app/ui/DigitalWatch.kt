package chat.fivemin.app.ui

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import chat.fivemin.app.ui.theme.FiveMinColors

/**
 * 七段电子表：现代细段 + 鼠尾草绿底盘，几何与各端对齐（viewBox 144×48）。
 * Glyphs centered in viewBox (x margins 6 / 6); host Box centers in dial.
 */
private val DigitSegs = arrayOf(
    "abcdef", "bc", "abged", "abgcd", "fgbc",
    "afgcd", "afgcde", "abc", "abcdefg", "abfgcd",
)
private const val AllSegs = "abcdefg"
/** 熄灭段底盘：浅鼠尾草灰绿，不随亮段染色 */
private val Chassis get() = FiveMinColors.watchChassis
private const val WatchW = 144f
private const val WatchH = 48f
/** Centered slots — prior [2,34,64,78,110] left-biased ~4 units */
private val WatchSlots = listOf(
    Slot("digit", 6f),
    Slot("digit", 38f),
    Slot("colon", 66f),
    Slot("digit", 82f),
    Slot("digit", 114f),
)

private data class Slot(val kind: String, val x: Float)

@Composable
fun DigitalWatchTime(
    text: String,
    color: Color,
    modifier: Modifier = Modifier,
    blinking: Boolean = false,
) {
    val blinkTransition = rememberInfiniteTransition(label = "colonBlink")
    val colonAlpha by blinkTransition.animateFloat(
        initialValue = 1f,
        targetValue = if (blinking) 0.22f else 1f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 500),
            repeatMode = RepeatMode.Reverse,
        ),
        label = "colonAlpha",
    )
    val resolvedColon = if (blinking) colonAlpha else 1f

    // Fill dial, then center the φ-width watch — avoids fillMaxWidth(0.64) alone sitting off-axis
    Box(
        modifier = modifier.fillMaxSize(),
        contentAlignment = Alignment.Center,
    ) {
        Canvas(
            modifier = Modifier
                .fillMaxWidth(0.64f)
                .aspectRatio(WatchW / WatchH),
        ) {
            val scale = minOf(size.width / WatchW, size.height / WatchH)
            val dx = (size.width - WatchW * scale) / 2f
            // Optical nudge: 7-seg mass reads high; +2% of viewBox height toward geometric center
            val dy = (size.height - WatchH * scale) / 2f + WatchH * scale * 0.02f
            translate(dx, dy) {
                scale(scale, scale, pivot = Offset.Zero) {
                    drawDigitalWatch(text, color, resolvedColon)
                }
            }
        }
    }
}

private fun DrawScope.drawDigitalWatch(text: String, color: Color, colonAlpha: Float) {
    val raw = text.filter { it.isDigit() }.padStart(4, '0').takeLast(4)
    val digits = raw.map { it.digitToInt() }
    val oy = 5f
    var di = 0
    for (slot in WatchSlots) {
        if (slot.kind == "colon") {
            drawColon(slot.x, oy, color.copy(alpha = colonAlpha))
        } else {
            drawDigit(digits[di++], slot.x, oy, color)
        }
    }
}

private fun DrawScope.drawDigit(d: Int, ox: Float, oy: Float, color: Color) {
    val segs = digitSegMap(ox, oy)
    val on = DigitSegs.getOrElse(d) { "" }
    for (k in AllSegs) {
        val path = segs[k] ?: continue
        drawPath(path, if (on.contains(k)) color else Chassis)
    }
}

private fun DrawScope.drawColon(ox: Float, oy: Float, color: Color) {
    val cx = ox + 6f
    drawCircle(color = color, radius = 2.15f, center = Offset(cx, oy + 11f))
    drawCircle(color = color, radius = 2.15f, center = Offset(cx, oy + 27f))
}

private fun digitSegMap(ox: Float, oy: Float): Map<Char, Path> {
    val dw = 24f
    val dh = 38f
    val t = 3f
    val gap = 1.25f
    val mid = dh / 2f
    val inset = 2.2f
    return mapOf(
        'a' to hBar(ox + inset, oy, dw - inset * 2f, t),
        'g' to hBar(ox + inset, oy + mid - t / 2f, dw - inset * 2f, t),
        'd' to hBar(ox + inset, oy + dh - t, dw - inset * 2f, t),
        'f' to vBar(ox, oy + t + gap, mid - t - gap * 2f, t),
        'b' to vBar(ox + dw - t, oy + t + gap, mid - t - gap * 2f, t),
        'e' to vBar(ox, oy + mid + gap, mid - t - gap * 2f, t),
        'c' to vBar(ox + dw - t, oy + mid + gap, mid - t - gap * 2f, t),
    )
}

private fun hBar(x: Float, y: Float, w: Float, t: Float): Path = Path().apply {
    val tip = t * 0.55f
    moveTo(x, y + t / 2f)
    lineTo(x + tip, y)
    lineTo(x + w - tip, y)
    lineTo(x + w, y + t / 2f)
    lineTo(x + w - tip, y + t)
    lineTo(x + tip, y + t)
    close()
}

private fun vBar(x: Float, y: Float, h: Float, t: Float): Path = Path().apply {
    val tip = t * 0.55f
    moveTo(x + t / 2f, y)
    lineTo(x + t, y + tip)
    lineTo(x + t, y + h - tip)
    lineTo(x + t / 2f, y + h)
    lineTo(x, y + h - tip)
    lineTo(x, y + tip)
    close()
}
