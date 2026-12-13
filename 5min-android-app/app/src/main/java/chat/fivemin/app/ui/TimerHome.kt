package chat.fivemin.app.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.VolumeOff
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ListItem
import androidx.compose.material3.ListItemDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.keepScreenOn
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.max
import kotlin.math.min
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import chat.fivemin.app.FiveMinApp
import chat.fivemin.app.R
import chat.fivemin.app.data.RetentionFeatures
import chat.fivemin.app.timer.TimerPhase
import chat.fivemin.app.timer.TimerViewModel
import chat.fivemin.app.ui.knowledge.KnowledgeDetailScreen
import chat.fivemin.app.ui.theme.FiveMinColors
import chat.fivemin.app.ui.theme.FiveMinDimens

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TimerHome(
    vm: TimerViewModel,
    ensureStartPermissions: (onReady: () -> Unit) -> Unit = { it() },
    onOpenMine: () -> Unit = {},
) {
    val state by vm.state.collectAsStateWithLifecycle()
    var sceneOpen by remember { mutableStateOf(false) }
    var ritualUp by remember { mutableStateOf(false) }
    var ritualStretch by remember { mutableStateOf(false) }
    var ritualLeave by remember { mutableStateOf(false) }
    var dailyTipSlug by remember { mutableStateOf<String?>(null) }
    val dailyTip = remember { RetentionFeatures.dailyTipForToday() }
    LaunchedEffect(state.showStandRitual) {
        if (state.showStandRitual) {
            ritualUp = false
            ritualStretch = false
            ritualLeave = false
        }
    }
    val ringColor = when (state.phase) {
        TimerPhase.Warn -> FiveMinColors.warn
        TimerPhase.Done -> FiveMinColors.danger
        else -> FiveMinColors.brand
    }
    val timeColor = when (state.phase) {
        TimerPhase.Warn -> FiveMinColors.warn
        TimerPhase.Done -> FiveMinColors.danger
        else -> Color.Black
    }
    val statusColor = when (state.phase) {
        TimerPhase.Warn -> FiveMinColors.warn
        TimerPhase.Done -> FiveMinColors.danger
        else -> FiveMinColors.muted
    }
    val bgBrush = when (state.phase) {
        TimerPhase.Warn -> Brush.verticalGradient(
            listOf(FiveMinColors.warnSoft, FiveMinColors.warnBottom),
        )
        TimerPhase.Done -> Brush.verticalGradient(
            listOf(FiveMinColors.dangerSoft, FiveMinColors.dangerBottom),
        )
        else -> Brush.verticalGradient(
            listOf(FiveMinColors.bg, FiveMinColors.bg2, FiveMinColors.bgBottom),
        )
    }
    val glowColor = when (state.phase) {
        TimerPhase.Warn -> FiveMinColors.warnGlow
        TimerPhase.Done -> FiveMinColors.dangerGlow
        else -> FiveMinColors.glow
    }

    val title = vm.sceneTitle(state.activeSceneId) ?: vm.t("brandTitle")
    val dialMs = if (state.finished && !state.running) state.overtimeMs else state.remainMs
    val status = when (state.phase) {
        TimerPhase.Done -> if (state.finished) {
            vm.t("statusOvertime", mapOf("n" to vm.format(state.overtimeMs)))
        } else {
            vm.statusDoneText()
        }
        TimerPhase.Warn -> vm.t("statusWarn")
        TimerPhase.Running -> vm.t("statusRunning")
        TimerPhase.Paused -> vm.t("statusPaused")
        TimerPhase.Idle -> vm.t("statusIdle")
    }
    val startLabel = when {
        state.finished && !state.running -> vm.t("again")
        state.running -> vm.t("pause")
        state.remainMs < state.totalMs && state.remainMs > 0 -> vm.t("resume")
        else -> vm.t("start")
    }
    val sceneLabel = vm.sceneLabel(state.activeSceneId) ?: vm.t("scenePlaceholder")
    val scenePlaceholder = state.activeSceneId == null
    val resetEnabled = state.running || state.remainMs < state.totalMs || state.finished
    val setupEnabled = !state.running

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(bgBrush)
            .then(if (state.running) Modifier.keepScreenOn() else Modifier),
    ) {
        // Soft radial glow (matches web body background)
        Canvas(modifier = Modifier.fillMaxSize()) {
            drawCircle(
                brush = Brush.radialGradient(
                    colors = listOf(glowColor.copy(alpha = 0.95f), Color.Transparent),
                    center = Offset(size.width / 2f, size.height * -0.02f),
                    radius = size.minDimension * 0.95f,
                ),
                radius = size.minDimension * 0.95f,
                center = Offset(size.width / 2f, size.height * -0.02f),
            )
        }

        val configuration = LocalConfiguration.current
        val screenW = configuration.screenWidthDp.toFloat()
        val screenH = configuration.screenHeightDp.toFloat()
        val phiDial = min(screenW * 0.618f, FiveMinDimens.dialSize.value)
        val dialSize = max(
            160f,
            min(phiDial, min(screenW - FiveMinDimens.padX.value * 2f, screenH * 0.42f)),
        ).dp
        /** φ panel ≈ width × 0.618 × φ, matching iOS/MP action rhythm */
        val panelMax = min(screenW * 0.618f * 1.618f, 560f).dp
        val showStreakRecover = remember(state.recordsEpoch, state.statsCount) {
            val history = FiveMinApp.instance.history.getHistory()
            FiveMinApp.instance.prefs.retention.canRecoverStreakToday(history)
        }

        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .padding(horizontal = FiveMinDimens.padX, vertical = FiveMinDimens.padY),
        ) {
            // —— topbar（与 web .topbar 等高 36dp、纵向居中）——
            val topbarH = 36.dp
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(topbarH),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Row(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxHeight(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Image(
                        painter = painterResource(R.drawable.logo),
                        contentDescription = vm.t("brandTitle"),
                        modifier = Modifier
                            .size(26.dp),
                        contentScale = ContentScale.Fit,
                    )
                    Text(
                        text = title,
                        color = FiveMinColors.ink,
                        fontSize = 19.sp,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        letterSpacing = 0.1.sp,
                        lineHeight = 36.sp,
                        modifier = Modifier
                            .weight(1f, fill = false)
                            .fillMaxHeight()
                            .wrapContentHeight(Alignment.CenterVertically),
                    )
                }

                IconButton(
                    onClick = onOpenMine,
                    modifier = Modifier.size(topbarH),
                ) {
                    Icon(
                        imageVector = if (state.ambient == "off") {
                            Icons.AutoMirrored.Filled.VolumeOff
                        } else {
                            Icons.AutoMirrored.Filled.VolumeUp
                        },
                        contentDescription = vm.t("tabMine"),
                        tint = if (state.ambient == "off") {
                            FiveMinColors.muted.copy(alpha = 0.45f)
                        } else {
                            FiveMinColors.muted.copy(alpha = 1f)
                        },
                        modifier = Modifier.size(20.dp),
                    )
                }
            }

            Column(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState()),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(FiveMinDimens.spaceSm, Alignment.CenterVertically),
            ) {
            if (state.showNudgeBanner && !state.running) {
                Surface(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(FiveMinDimens.radiusSm),
                    color = FiveMinColors.brandSoft.copy(alpha = 0.85f),
                    border = androidx.compose.foundation.BorderStroke(
                        1.dp,
                        FiveMinColors.brand.copy(alpha = 0.18f),
                    ),
                ) {
                    Column(
                        modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Text(
                            text = vm.t("nudgeBannerTitle"),
                            color = FiveMinColors.ink,
                            fontSize = 14.sp,
                            fontWeight = FontWeight.SemiBold,
                        )
                        Text(
                            text = vm.t("nudgeBannerBody"),
                            color = FiveMinColors.muted,
                            fontSize = 13.sp,
                            lineHeight = 18.sp,
                        )
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(4.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            MaterialTextAction(
                                text = vm.t("nudgeBannerAction"),
                                onClick = {
                                    vm.dismissNudgeBanner()
                                    ensureStartPermissions { vm.toggleStart() }
                                },
                                emphatic = true,
                            )
                            MaterialTextAction(
                                text = vm.t("nudgeBannerDismiss"),
                                onClick = { vm.dismissNudgeBanner() },
                            )
                        }
                    }
                }
            }

            if (state.milestoneToastDays > 0) {
                Surface(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(FiveMinDimens.radiusSm),
                    color = FiveMinColors.brand.copy(alpha = 0.12f),
                    border = androidx.compose.foundation.BorderStroke(
                        1.dp,
                        FiveMinColors.brand.copy(alpha = 0.22f),
                    ),
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 14.dp, vertical = 12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Text(
                            text = vm.t(
                                "milestoneToast",
                                mapOf("n" to state.milestoneToastDays.toString()),
                            ),
                            color = FiveMinColors.brandStrong,
                            fontSize = 14.sp,
                            fontWeight = FontWeight.SemiBold,
                            modifier = Modifier.weight(1f),
                        )
                        MaterialTextAction(
                            text = vm.t("nudgeBannerDismiss"),
                            onClick = { vm.dismissMilestoneToast() },
                        )
                    }
                }
            }

            // Dial + actions as one φ composition
            Column(
                modifier = Modifier
                    .widthIn(max = panelMax)
                    .fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(FiveMinDimens.spaceMd),
            ) {
            // —— stage: dial + cue ——
            Column(
                modifier = Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(FiveMinDimens.stageGap),
            ) {
                val pulsePhase = state.phase == TimerPhase.Warn || state.phase == TimerPhase.Done
                val pulseTransition = rememberInfiniteTransition(label = "dialPulse")
                val dialScale by pulseTransition.animateFloat(
                    initialValue = 1f,
                    targetValue = if (pulsePhase) 1.018f else 1f,
                    animationSpec = infiniteRepeatable(
                        animation = tween(if (state.phase == TimerPhase.Done) 625 else 900),
                        repeatMode = RepeatMode.Reverse,
                    ),
                    label = "dialScale",
                )
                val dialGlow = when (state.phase) {
                    TimerPhase.Warn -> FiveMinColors.warnSoft
                    TimerPhase.Done -> FiveMinColors.dangerSoft
                    else -> FiveMinColors.brandSoft
                }
                Box(
                    modifier = Modifier
                        .size(dialSize)
                        .scale(if (pulsePhase) dialScale else 1f)
                        .clickable(enabled = state.finished) { vm.realert() },
                    contentAlignment = Alignment.Center,
                ) {
                    val progress = state.progress
                    Canvas(modifier = Modifier.fillMaxSize()) {
                        // Soft radial fill — mirrors iOS/MP dial inner glow
                        val glowR = size.minDimension * 0.42f
                        drawCircle(
                            brush = Brush.radialGradient(
                                colors = listOf(
                                    dialGlow.copy(alpha = 0.95f),
                                    dialGlow.copy(alpha = 0f),
                                ),
                                center = Offset(size.width / 2f, size.height * 0.42f),
                                radius = glowR,
                            ),
                            radius = glowR,
                            center = Offset(size.width / 2f, size.height * 0.42f),
                        )
                        // Match web stroke-width 8.5 on viewBox 120
                        val stroke = size.minDimension * (8.5f / 120f)
                        drawArc(
                            color = FiveMinColors.ring,
                            startAngle = -90f,
                            sweepAngle = 360f,
                            useCenter = false,
                            style = Stroke(width = stroke, cap = StrokeCap.Round),
                            size = Size(size.minDimension, size.minDimension),
                            topLeft = Offset.Zero,
                        )
                        drawArc(
                            color = ringColor,
                            startAngle = -90f,
                            sweepAngle = 360f * progress,
                            useCenter = false,
                            style = Stroke(width = stroke, cap = StrokeCap.Round),
                            size = Size(size.minDimension, size.minDimension),
                            topLeft = Offset.Zero,
                        )
                    }
                    DigitalWatchTime(
                        text = vm.format(dialMs),
                        color = timeColor,
                        blinking = state.running,
                    )
                }

                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                    modifier = Modifier.padding(horizontal = 12.dp),
                ) {
                    Text(
                        text = status,
                        color = statusColor,
                        fontSize = 14.sp,
                        fontWeight = if (state.phase == TimerPhase.Done) FontWeight.SemiBold else FontWeight.Medium,
                        textAlign = TextAlign.Center,
                        lineHeight = 21.sp,
                        modifier = Modifier.fillMaxWidth(0.9f),
                    )
                    if (state.statsCount <= 0) {
                        Text(
                            text = "${vm.t("dailyStatsLabel")} · ${vm.t("dailyStatsEmpty")}",
                            color = FiveMinColors.muted,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Medium,
                            textAlign = TextAlign.Center,
                        )
                    } else {
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(
                                text = vm.t("dailyStatsLabel"),
                                color = FiveMinColors.muted,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Medium,
                            )
                            StatsSepDot()
                            Text(
                                text = "${state.statsCount}${vm.t("dailyStatsCountUnit")}",
                                color = FiveMinColors.ink,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold,
                            )
                            StatsSepDot()
                            Text(
                                text = "${vm.statsMinutes()}${vm.t("dailyStatsMinutesUnit")}",
                                color = FiveMinColors.ink,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold,
                            )
                        }
                    }
                    if (showStreakRecover && !state.running) {
                        Text(
                            text = vm.t("streakRecoverHint"),
                            color = FiveMinColors.brandStrong,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Medium,
                            textAlign = TextAlign.Center,
                            modifier = Modifier.padding(horizontal = 4.dp),
                        )
                    }
                }
            }

            Surface(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable { dailyTipSlug = dailyTip.slug },
                shape = RoundedCornerShape(FiveMinDimens.radiusSm),
                color = FiveMinColors.brandSoft.copy(alpha = 0.55f),
                border = BorderStroke(1.dp, FiveMinColors.line.copy(alpha = 0.9f)),
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 14.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Column(
                        modifier = Modifier.weight(1f),
                        verticalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(
                                text = vm.t("dailyTipLabel"),
                                color = FiveMinColors.brandStrong,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Bold,
                            )
                            Text(
                                text = vm.t("dailyTipMore"),
                                color = FiveMinColors.muted,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold,
                            )
                        }
                        Text(
                            text = vm.t(dailyTip.titleKey),
                            color = FiveMinColors.ink,
                            fontSize = 15.sp,
                            fontWeight = FontWeight.SemiBold,
                            lineHeight = 21.sp,
                        )
                    }
                    Text(
                        text = "›",
                        color = FiveMinColors.muted,
                        fontSize = 20.sp,
                        fontWeight = FontWeight.Medium,
                    )
                }
            }

            // —— actions: primary → (spaceSm) → scene → chips ——
            Column(
                modifier = Modifier.fillMaxWidth(),
                verticalArrangement = Arrangement.spacedBy(FiveMinDimens.spaceSm),
            ) {
                Column(
                    modifier = Modifier.fillMaxWidth(),
                    verticalArrangement = Arrangement.spacedBy(FiveMinDimens.controlGap),
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(FiveMinDimens.controlGap),
                    ) {
                        MaterialPrimaryButton(
                            text = startLabel,
                            onClick = {
                                if (state.running) {
                                    vm.toggleStart()
                                } else {
                                    ensureStartPermissions { vm.toggleStart() }
                                }
                            },
                            modifier = Modifier.weight(1f),
                        )
                        MaterialSecondaryButton(
                            text = vm.t("reset"),
                            onClick = { vm.reset() },
                            enabled = resetEnabled,
                            modifier = Modifier.weight(1f),
                        )
                    }

                    if (state.sessionLogged && state.finished && !state.running) {
                        MaterialDangerOutlinedButton(
                            text = vm.t("finishIgnore"),
                            onClick = { vm.ignoreFinish() },
                        )
                    }
                }

                Column(
                    modifier = Modifier.fillMaxWidth(),
                    verticalArrangement = Arrangement.spacedBy(FiveMinDimens.spaceXs),
                ) {
                    MaterialOutlinedTrigger(
                        value = sceneLabel,
                        onClick = {
                            vm.refreshSuggested()
                            sceneOpen = true
                        },
                        enabled = setupEnabled,
                        expanded = sceneOpen,
                        placeholder = scenePlaceholder,
                    )

                    val chipIds = vm.chipSceneIds()
                    if (chipIds.isNotEmpty()) {
                        Surface(
                            modifier = Modifier.fillMaxWidth(),
                            shape = RoundedCornerShape(FiveMinDimens.radiusSm),
                            color = FiveMinColors.brandSoft.copy(alpha = 0.55f),
                            border = BorderStroke(
                                1.dp,
                                FiveMinColors.brand.copy(alpha = 0.10f),
                            ),
                        ) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 6.dp, vertical = 5.dp)
                                    .horizontalScroll(rememberScrollState()),
                                horizontalArrangement = Arrangement.spacedBy(FiveMinDimens.chipGap),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                chipIds.forEach { id ->
                                    val active = id == state.activeSceneId
                                    Surface(
                                        onClick = { if (setupEnabled) vm.selectScene(id) },
                                        enabled = setupEnabled,
                                        shape = RoundedCornerShape(percent = 50),
                                        color = if (active) {
                                            FiveMinColors.brandSoft
                                        } else {
                                            FiveMinColors.surface.copy(alpha = 0.72f)
                                        },
                                        border = BorderStroke(
                                            1.dp,
                                            if (active) {
                                                FiveMinColors.brand.copy(alpha = 0.28f)
                                            } else {
                                                FiveMinColors.line.copy(alpha = 0.7f)
                                            },
                                        ),
                                        modifier = Modifier.height(FiveMinDimens.suggestedChipH),
                                    ) {
                                        Box(
                                            contentAlignment = Alignment.Center,
                                            modifier = Modifier.fillMaxHeight(),
                                        ) {
                                            Text(
                                                text = vm.sceneTitle(id) ?: id,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis,
                                                fontWeight = FontWeight.Medium,
                                                fontSize = 12.sp,
                                                color = if (active) {
                                                    FiveMinColors.brandStrong
                                                } else {
                                                    FiveMinColors.muted
                                                },
                                                modifier = Modifier.padding(horizontal = 11.dp),
                                            )
                                        }
                                    }
                                }
                                Spacer(modifier = Modifier.width(2.dp))
                            }
                        }
                    }
                }
            }
            }
        }
    }

    if (sceneOpen) {
        MaterialFormSheet(
            title = vm.t("scenesLabel"),
            onDismiss = { sceneOpen = false },
        ) {
            LazyColumn(modifier = Modifier.heightIn(max = 420.dp)) {
                vm.pickerGroups().forEach { group ->
                    val itemsInGroup = vm.scenesInGroup(group.id)
                    if (itemsInGroup.isEmpty()) return@forEach
                    item(key = "hdr:${group.id}") {
                        Surface(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(bottom = 2.dp),
                            shape = RoundedCornerShape(8.dp),
                            color = FiveMinColors.brandSoft.copy(alpha = 0.72f),
                            border = androidx.compose.foundation.BorderStroke(
                                1.dp,
                                FiveMinColors.brand.copy(alpha = 0.14f),
                            ),
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                Box(
                                    modifier = Modifier
                                        .width(3.dp)
                                        .height(12.dp)
                                        .background(FiveMinColors.brand, RoundedCornerShape(2.dp)),
                                )
                                Text(
                                    text = vm.t(group.labelKey),
                                    color = FiveMinColors.brandStrong,
                                    fontWeight = FontWeight.Bold,
                                    fontSize = 11.sp,
                                    letterSpacing = 0.8.sp,
                                )
                            }
                        }
                        Spacer(modifier = Modifier.height(4.dp))
                    }
                    // 推荐分组与目录/自定义会复用同一 scene id，key 必须带 group 前缀
                    items(itemsInGroup, key = { "${group.id}:${it.id}" }) { scene ->
                        val active = scene.id == state.activeSceneId
                        ListItem(
                            selected = active,
                            onClick = {
                                vm.selectScene(scene.id)
                                sceneOpen = false
                            },
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(FiveMinDimens.radiusSm)),
                            colors = ListItemDefaults.colors(
                                containerColor = Color.Transparent,
                                selectedContainerColor = FiveMinColors.brandSoft,
                            ),
                        ) {
                            Text(
                                text = vm.sceneLabel(scene.id) ?: scene.id,
                                color = if (active) FiveMinColors.brandStrong else FiveMinColors.ink,
                                fontWeight = if (active) FontWeight.SemiBold else FontWeight.Medium,
                                fontSize = 16.sp,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                    }
                }
            }
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.End,
            ) {
                MaterialTextAction(
                    text = vm.t("confirmLabel"),
                    onClick = { sceneOpen = false },
                    emphatic = true,
                )
            }
        }
    }

    if (state.showStandRitual) {
        val pack = vm.ritualPackForActiveScene()
        val stepChecks = listOf(ritualUp, ritualStretch, ritualLeave)
        val setChecks = listOf(
            { v: Boolean -> ritualUp = v },
            { v: Boolean -> ritualStretch = v },
            { v: Boolean -> ritualLeave = v },
        )
        MaterialAlertContent(
            onDismissRequest = { vm.dismissStandRitual() },
            title = vm.t(pack.titleKey),
            confirmLabel = vm.t("standRitualDone"),
            onConfirm = { vm.dismissStandRitual() },
            dismissLabel = vm.t("standRitualSkip"),
            onDismiss = { vm.dismissStandRitual() },
        ) {
            Column(
                modifier = Modifier
                    .heightIn(max = 280.dp)
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(4.dp),
            ) {
                pack.stepKeys.forEachIndexed { index, key ->
                    RitualCheckRow(
                        label = vm.t(key),
                        checked = stepChecks.getOrElse(index) { false },
                        onCheckedChange = { checked ->
                            setChecks.getOrNull(index)?.invoke(checked)
                        },
                    )
                }
            }
        }
    }

    if (state.showBatteryOptDialog) {
        MaterialAlert(
            onDismissRequest = { vm.dismissBatteryOptDialog(openSettings = false) },
            title = vm.t("batteryOptTitle"),
            text = vm.t("batteryOptBody"),
            confirmLabel = vm.t("batteryOptAction"),
            onConfirm = { vm.dismissBatteryOptDialog(openSettings = true) },
            dismissLabel = vm.t("batteryOptLater"),
            onDismiss = { vm.dismissBatteryOptDialog(openSettings = false) },
        )
    }

    dailyTipSlug?.let { slug ->
        Dialog(
            onDismissRequest = { dailyTipSlug = null },
            properties = DialogProperties(
                usePlatformDefaultWidth = false,
                decorFitsSystemWindows = false,
            ),
        ) {
            Surface(modifier = Modifier.fillMaxSize(), color = FiveMinColors.bg) {
                KnowledgeDetailScreen(
                    vm = vm,
                    slug = slug,
                    onBack = { dailyTipSlug = null },
                    onOpenRelated = { related -> dailyTipSlug = related },
                )
            }
        }
    }
    }
}

@Composable
private fun RitualCheckRow(
    label: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
) {
    ListItem(
        checked = checked,
        onCheckedChange = onCheckedChange,
        modifier = Modifier.fillMaxWidth(),
        leadingContent = {
            Checkbox(
                checked = checked,
                onCheckedChange = null,
                colors = CheckboxDefaults.colors(
                    checkedColor = FiveMinColors.brand,
                    uncheckedColor = FiveMinColors.muted,
                ),
            )
        },
        colors = ListItemDefaults.colors(containerColor = Color.Transparent),
    ) {
        Text(
            text = label,
            color = FiveMinColors.ink,
            fontSize = 15.sp,
            fontWeight = FontWeight.Medium,
            maxLines = 3,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

/** 统计行分隔点：实心圆，品牌色更醒目 */
@Composable
private fun StatsSepDot() {
    Box(
        modifier = Modifier
            .size(4.5.dp)
            .clip(RoundedCornerShape(50))
            .background(FiveMinColors.brandStrong),
    )
}
