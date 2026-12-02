package chat.fivemin.app.ui.knowledge

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ListItem
import androidx.compose.material3.ListItemDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import chat.fivemin.app.data.KnowledgeCatalog
import chat.fivemin.app.timer.TimerViewModel
import chat.fivemin.app.ui.theme.FiveMinColors
import chat.fivemin.app.ui.theme.FiveMinDimens

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun KnowledgeDetailScreen(
    vm: TimerViewModel,
    slug: String,
    onBack: () -> Unit,
    onOpenRelated: (String) -> Unit,
) {
    val context = LocalContext.current
    val article = remember(slug) { KnowledgeCatalog.getArticle(slug) }
    val related = remember(slug) {
        KnowledgeCatalog.relatedSlugs(slug, 3).mapNotNull { KnowledgeCatalog.getArticle(it) }
    }

    LaunchedEffect(slug, article) {
        if (article == null) {
            Toast.makeText(context, vm.t("docNotFound"), Toast.LENGTH_SHORT).show()
            onBack()
        }
    }

    if (article == null) return

    val title = vm.t(article.titleKey)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(
                Brush.verticalGradient(
                    listOf(FiveMinColors.bg, FiveMinColors.bg2, FiveMinColors.bgBottom),
                ),
            ),
    ) {
        TopAppBar(
            title = {
                Text(
                    text = title,
                    color = FiveMinColors.ink,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            },
            navigationIcon = {
                IconButton(onClick = onBack) {
                    Icon(
                        imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                        contentDescription = vm.t("cancelLabel"),
                        tint = FiveMinColors.ink,
                    )
                }
            },
            colors = TopAppBarDefaults.topAppBarColors(
                containerColor = FiveMinColors.surface.copy(alpha = 0.92f),
                titleContentColor = FiveMinColors.ink,
            ),
            modifier = Modifier.statusBarsPadding(),
        )
        HorizontalDivider(color = FiveMinColors.line.copy(alpha = 0.85f), thickness = 1.dp)

        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(
                    start = FiveMinDimens.padBody,
                    end = FiveMinDimens.padBody,
                    top = FiveMinDimens.padBody,
                    bottom = 24.dp,
                ),
            verticalArrangement = Arrangement.spacedBy(FiveMinDimens.listSectionGap),
        ) {
            Column(
                modifier = Modifier.padding(horizontal = 4.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(
                    text = title,
                    color = FiveMinColors.ink,
                    fontSize = 20.sp,
                    fontWeight = FontWeight.SemiBold,
                    lineHeight = 28.sp,
                )
                if (article.lede.isNotBlank()) {
                    Text(
                        text = article.lede,
                        color = FiveMinColors.ink,
                        fontSize = 15.sp,
                        lineHeight = 23.sp,
                        fontWeight = FontWeight.Medium,
                    )
                }
                article.sections.forEach { section ->
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        if (section.heading.isNotBlank()) {
                            Text(
                                text = section.heading,
                                color = FiveMinColors.ink,
                                fontSize = 16.sp,
                                fontWeight = FontWeight.SemiBold,
                                lineHeight = 24.sp,
                            )
                        }
                        section.paragraphs.forEach { para ->
                            Text(
                                text = para,
                                color = FiveMinColors.ink,
                                fontSize = 15.sp,
                                lineHeight = 23.sp,
                            )
                        }
                    }
                }
                Text(
                    text = vm.t("footnote"),
                    color = FiveMinColors.muted,
                    fontSize = 12.sp,
                    lineHeight = 18.sp,
                )
            }

            if (related.isNotEmpty()) {
                Text(
                    text = vm.t("knowledgeRelated"),
                    color = FiveMinColors.muted,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Medium,
                    modifier = Modifier.padding(start = 4.dp),
                )
                Card(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(FiveMinDimens.radiusCard),
                    colors = CardDefaults.cardColors(
                        containerColor = FiveMinColors.surface.copy(alpha = 0.96f),
                    ),
                    elevation = CardDefaults.cardElevation(defaultElevation = 0.dp),
                    border = androidx.compose.foundation.BorderStroke(
                        1.dp,
                        FiveMinColors.line.copy(alpha = 0.72f),
                    ),
                ) {
                    related.forEachIndexed { index, item ->
                        ListItem(
                            onClick = { onOpenRelated(item.slug) },
                            modifier = Modifier.fillMaxWidth(),
                            trailingContent = {
                                Icon(
                                    imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                                    contentDescription = null,
                                    tint = FiveMinColors.muted,
                                )
                            },
                            colors = ListItemDefaults.colors(containerColor = Color.Transparent),
                        ) {
                            Text(
                                text = vm.t(item.titleKey),
                                color = FiveMinColors.ink,
                                fontSize = 15.sp,
                                fontWeight = FontWeight.Medium,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                        if (index < related.lastIndex) {
                            HorizontalDivider(
                                color = FiveMinColors.line,
                                modifier = Modifier.padding(start = FiveMinDimens.padBody),
                            )
                        }
                    }
                }
            }
        }
    }
}