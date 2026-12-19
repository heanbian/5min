package chat.fivemin.app.ui.theme

import android.app.Activity
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import chat.fivemin.app.R

/** Plus Jakarta Sans — Latin UI；缺字时系统回退到中日韩字体 */
val FiveMinFontFamily = FontFamily(
    Font(R.font.plus_jakarta_sans_regular, FontWeight.Normal),
    Font(R.font.plus_jakarta_sans_medium, FontWeight.Medium),
    Font(R.font.plus_jakarta_sans_semibold, FontWeight.SemiBold),
    Font(R.font.plus_jakarta_sans_bold, FontWeight.Bold),
)

private data class FiveMinPalette(
    val brand: Color,
    val brandStrong: Color,
    val brandSoft: Color,
    val brandLift: Color,
    val bg: Color,
    val bg2: Color,
    val bgBottom: Color,
    val glow: Color,
    val surface: Color,
    val ink: Color,
    val muted: Color,
    val line: Color,
    val ghostBg: Color,
    val ghostInk: Color,
    val ghostLine: Color,
    val ring: Color,
    val warn: Color,
    val warnSoft: Color,
    val warnGlow: Color,
    val warnBottom: Color,
    val danger: Color,
    val dangerSoft: Color,
    val dangerGlow: Color,
    val dangerBottom: Color,
    val watchChassis: Color,
)

private val LightPalette = FiveMinPalette(
    brand = Color(0xFF2F9A68),
    brandStrong = Color(0xFF248556),
    brandSoft = Color(0xFFE5F5EC),
    brandLift = Color(0xFF36A872),
    bg = Color(0xFFEEF6F1),
    bg2 = Color(0xFFF2F5F3),
    bgBottom = Color(0xFFF4F8F5),
    glow = Color(0xFFDFF0E6),
    surface = Color(0xFFFFFFFF),
    ink = Color(0xFF1F2A24),
    muted = Color(0xFF5F6F66),
    line = Color(0xFFD7E5DC),
    ghostBg = Color(0xFFE8ECEA),
    ghostInk = Color(0xFF6B7570),
    ghostLine = Color(0xFFD5DBD7),
    ring = Color(0xFFCFE0D6),
    warn = Color(0xFFC9862D),
    warnSoft = Color(0xFFFFF6E8),
    warnGlow = Color(0xFFFFE9C8),
    warnBottom = Color(0xFFFFFAF2),
    danger = Color(0xFFD2554A),
    dangerSoft = Color(0xFFFFEFED),
    dangerGlow = Color(0xFFFFD7D2),
    dangerBottom = Color(0xFFFFF7F6),
    watchChassis = Color(0xFFE4ECE8),
)

private val DarkPalette = FiveMinPalette(
    brand = Color(0xFF3AAD76),
    brandStrong = Color(0xFF4BC285),
    brandSoft = Color(0xFF1A3328),
    brandLift = Color(0xFF45B87F),
    bg = Color(0xFF121A16),
    bg2 = Color(0xFF18211C),
    bgBottom = Color(0xFF141C18),
    glow = Color(0xFF1A3328),
    surface = Color(0xFF1C2721),
    ink = Color(0xFFE8F0EB),
    muted = Color(0xFF9AABA1),
    line = Color(0xFF2A3A32),
    ghostBg = Color(0xFF24302A),
    ghostInk = Color(0xFF9AABA1),
    ghostLine = Color(0xFF2A3A32),
    ring = Color(0xFF2A3D34),
    warn = Color(0xFFE0A04A),
    warnSoft = Color(0xFF2A2218),
    warnGlow = Color(0xFF3A2E1C),
    warnBottom = Color(0xFF241E16),
    danger = Color(0xFFE07068),
    dangerSoft = Color(0xFF2A1A18),
    dangerGlow = Color(0xFF3A2422),
    dangerBottom = Color(0xFF241614),
    watchChassis = Color(0xFF2A3A32),
)

/** Brand colors follow the system light / dark palette, same as Harmony. */
object FiveMinColors {
    @Volatile
    private var palette: FiveMinPalette = LightPalette

    internal fun apply(dark: Boolean) {
        palette = if (dark) DarkPalette else LightPalette
    }

    val brand get() = palette.brand
    val brandStrong get() = palette.brandStrong
    val brandSoft get() = palette.brandSoft
    val brandLift get() = palette.brandLift
    val bg get() = palette.bg
    val bg2 get() = palette.bg2
    val bgBottom get() = palette.bgBottom
    val glow get() = palette.glow
    val surface get() = palette.surface
    val ink get() = palette.ink
    val muted get() = palette.muted
    val line get() = palette.line
    val ghostBg get() = palette.ghostBg
    val ghostInk get() = palette.ghostInk
    val ghostLine get() = palette.ghostLine
    val ring get() = palette.ring
    val warn get() = palette.warn
    val warnSoft get() = palette.warnSoft
    val warnGlow get() = palette.warnGlow
    val warnBottom get() = palette.warnBottom
    val danger get() = palette.danger
    val dangerSoft get() = palette.dangerSoft
    val dangerGlow get() = palette.dangerGlow
    val dangerBottom get() = palette.dangerBottom
    val watchChassis get() = palette.watchChassis
}

/** Fibonacci / φ tokens shared with 5min-harmony-app. */
object FiveMinDimens {
    val radiusSm = 13.dp
    val radius = 21.dp
    val radiusCard = 13.dp
    val radiusDialog = 21.dp
    val radiusSheet = 28.dp
    val controlH = 52.dp
    val secondaryControlH = 40.dp
    val fieldH = 52.dp
    val rowH = 40.dp
    val listRowH = 52.dp
    val headerH = 52.dp
    val chipH = 40.dp
    val filterChipH = 40.dp
    val suggestedChipH = 28.dp
    val iconTap = 44.dp
    val iconSm = 21.dp
    val logo = 28.dp
    val topbarH = 44.dp
    val padX = 20.dp
    val padY = 13.dp
    val padBody = 13.dp
    val spaceTiny = 4.dp
    val spaceXs = 8.dp
    val spaceSm = 13.dp
    val spaceMd = 21.dp
    val spaceLg = 34.dp
    val stageGap = 13.dp
    val sectionGap = 13.dp
    val listSectionGap = 13.dp
    val controlGap = 8.dp
    val chipGap = 8.dp
    val dialSize = 260.dp
    val sheetMaxH = 360.dp
}

/** Type scale aligned with 数学之美: 12 · 13 · 15 · 17 · 21. */
object FiveMinType {
    val pageTitle = 21.sp
    val sheetTitle = 17.sp
    val listTitle = 15.sp
    val listValue = 13.sp
    val body = 15.sp
    val bodyLg = 17.sp
    val caption = 12.sp
    val section = 13.sp
    val tab = 12.sp
    val stat = 21.sp
    val cta = 17.sp
    val hint = 13.sp
}

private fun lightScheme() = lightColorScheme(
    primary = LightPalette.brand,
    onPrimary = Color.White,
    primaryContainer = LightPalette.brandSoft,
    onPrimaryContainer = LightPalette.brandStrong,
    secondary = LightPalette.brandStrong,
    secondaryContainer = LightPalette.brandSoft,
    onSecondaryContainer = LightPalette.brandStrong,
    background = LightPalette.bg,
    onBackground = LightPalette.ink,
    surface = LightPalette.surface,
    onSurface = LightPalette.ink,
    onSurfaceVariant = LightPalette.muted,
    outline = LightPalette.line,
    error = LightPalette.danger,
    tertiary = LightPalette.warn,
    tertiaryContainer = LightPalette.warnSoft,
    onTertiaryContainer = LightPalette.warn,
)

private fun darkScheme() = darkColorScheme(
    primary = DarkPalette.brand,
    onPrimary = Color.White,
    primaryContainer = DarkPalette.brandSoft,
    onPrimaryContainer = DarkPalette.brandStrong,
    secondary = DarkPalette.brandStrong,
    secondaryContainer = DarkPalette.brandSoft,
    onSecondaryContainer = DarkPalette.brandStrong,
    background = DarkPalette.bg,
    onBackground = DarkPalette.ink,
    surface = DarkPalette.surface,
    onSurface = DarkPalette.ink,
    onSurfaceVariant = DarkPalette.muted,
    outline = DarkPalette.line,
    error = DarkPalette.danger,
    tertiary = DarkPalette.warn,
    tertiaryContainer = DarkPalette.warnSoft,
    onTertiaryContainer = DarkPalette.warn,
)

private fun appTypography(ink: Color, muted: Color) = Typography(
    titleLarge = TextStyle(
        fontFamily = FiveMinFontFamily,
        fontWeight = FontWeight.SemiBold,
        fontSize = FiveMinType.pageTitle,
        color = ink,
        lineHeight = 28.sp,
    ),
    titleMedium = TextStyle(
        fontFamily = FiveMinFontFamily,
        fontWeight = FontWeight.Medium,
        fontSize = FiveMinType.sheetTitle,
        color = ink,
        lineHeight = 24.sp,
    ),
    bodyLarge = TextStyle(
        fontFamily = FiveMinFontFamily,
        fontWeight = FontWeight.Normal,
        fontSize = FiveMinType.bodyLg,
        lineHeight = 24.sp,
        color = ink,
    ),
    bodyMedium = TextStyle(
        fontFamily = FiveMinFontFamily,
        fontWeight = FontWeight.Medium,
        fontSize = FiveMinType.body,
        lineHeight = 22.sp,
        color = muted,
    ),
    bodySmall = TextStyle(
        fontFamily = FiveMinFontFamily,
        fontWeight = FontWeight.Medium,
        fontSize = FiveMinType.caption,
        lineHeight = 18.sp,
        color = muted,
    ),
    labelLarge = TextStyle(
        fontFamily = FiveMinFontFamily,
        fontWeight = FontWeight.SemiBold,
        fontSize = FiveMinType.cta,
        color = ink,
    ),
    labelMedium = TextStyle(
        fontFamily = FiveMinFontFamily,
        fontWeight = FontWeight.SemiBold,
        fontSize = FiveMinType.listValue,
        color = muted,
    ),
    labelSmall = TextStyle(
        fontFamily = FiveMinFontFamily,
        fontWeight = FontWeight.Medium,
        fontSize = FiveMinType.tab,
        color = muted,
    ),
)

val FiveMinShapes = androidx.compose.material3.Shapes(
    extraSmall = RoundedCornerShape(FiveMinDimens.spaceXs),
    small = RoundedCornerShape(FiveMinDimens.radiusSm),
    medium = RoundedCornerShape(FiveMinDimens.radiusCard),
    large = RoundedCornerShape(FiveMinDimens.radius),
    extraLarge = RoundedCornerShape(FiveMinDimens.radiusDialog),
)

@Composable
fun FiveMinTheme(content: @Composable () -> Unit) {
    val dark = isSystemInDarkTheme()
    remember(dark) {
        FiveMinColors.apply(dark)
        dark
    }
    val view = LocalView.current
    if (!view.isInEditMode) {
        SideEffect {
            val window = (view.context as Activity).window
            WindowCompat.getInsetsController(window, view).isAppearanceLightStatusBars = !dark
            WindowCompat.getInsetsController(window, view).isAppearanceLightNavigationBars = !dark
        }
    }
    MaterialTheme(
        colorScheme = if (dark) darkScheme() else lightScheme(),
        typography = appTypography(FiveMinColors.ink, FiveMinColors.muted),
        shapes = FiveMinShapes,
        content = content,
    )
}
