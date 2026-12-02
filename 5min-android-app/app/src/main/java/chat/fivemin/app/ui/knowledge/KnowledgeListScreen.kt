package chat.fivemin.app.ui.knowledge

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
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
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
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
fun KnowledgeListScreen(
    vm: TimerViewModel,
    onBack: () -> Unit,
    onOpenArticle: (String) -> Unit,
) {
    val groups = remember {
        KnowledgeCatalog.listGroups().map { group ->
            group to group.slugs.mapNotNull { slug ->
                KnowledgeCatalog.getArticle(slug)
            }
        }
    }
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
                    text = vm.t("knowledgeTitle"),
                    color = FiveMinColors.ink,
                    fontWeight = FontWeight.SemiBold,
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
            Text(
                text = vm.t("knowledgeIntro"),
                color = FiveMinColors.muted,
                fontSize = 14.sp,
                lineHeight = 21.sp,
                modifier = Modifier.padding(horizontal = 4.dp),
            )

            groups.forEach { (group, articles) ->
                if (articles.isEmpty()) return@forEach
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(start = 4.dp, end = 4.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text(
                        text = vm.t(group.titleKey),
                        color = FiveMinColors.muted,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.weight(1f),
                    )
                    Text(
                        text = articles.size.toString(),
                        color = FiveMinColors.muted,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                    )
                }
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
                    articles.forEachIndexed { index, article ->
                        ListItem(
                            onClick = { onOpenArticle(article.slug) },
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
                                text = vm.t(article.titleKey),
                                color = FiveMinColors.ink,
                                fontSize = 15.sp,
                                fontWeight = FontWeight.Medium,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                        if (index < articles.lastIndex) {
                            HorizontalDivider(
                                color = FiveMinColors.line,
                                modifier = Modifier.padding(start = FiveMinDimens.padBody),
                            )
                        }
                    }
                }
            }

            Text(
                text = vm.t("footnote"),
                color = FiveMinColors.muted,
                fontSize = 12.sp,
                lineHeight = 18.sp,
                modifier = Modifier.padding(horizontal = 4.dp, vertical = 8.dp),
            )
        }
    }
}