import SwiftUI

struct KnowledgeDetailView: View {
    @Environment(TimerViewModel.self) private var model

    let slug: String

    private var catalog: KnowledgeCatalog { .shared }

    private var article: KnowledgeArticleDTO? {
        catalog.article(slug: slug, locale: model.locale)
    }

    private var relatedArticles: [KnowledgeArticleDTO] {
        catalog.relatedSlugs(slug: slug, locale: model.locale, limit: 3)
            .compactMap { catalog.article(slug: $0, locale: model.locale) }
    }

    var body: some View {
        Group {
            if let article {
                articleScroll(article)
            } else {
                ContentUnavailableView {
                    Label(model.t("docNotFound"), systemImage: "book.closed")
                } description: {
                    Text(model.t("footnote"))
                }
            }
        }
        .background(
            LinearGradient(
                colors: [FiveMinColor.bg, FiveMinColor.bg2, FiveMinColor.bgBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
        .navigationTitle(article.map { model.t($0.titleKey) } ?? model.t("knowledgeTitle"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func articleScroll(_ article: KnowledgeArticleDTO) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                articleCard(article)

                if !relatedArticles.isEmpty {
                    relatedBlock
                }
            }
            .padding(.horizontal, FiveMinDimens.padX)
            .padding(.vertical, 16)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
    }

    private func articleCard(_ article: KnowledgeArticleDTO) -> some View {
            VStack(alignment: .leading, spacing: 20) {
            Text(model.t(article.titleKey))
                .font(FiveMinFont.ui(22, weight: .semibold))
                .foregroundStyle(FiveMinColor.ink)
                .fixedSize(horizontal: false, vertical: true)

            if !article.lede.isEmpty {
                Text(article.lede)
                    .font(FiveMinFont.ui(15))
                    .foregroundStyle(FiveMinColor.muted)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 8)
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(FiveMinColor.line.opacity(0.7))
                            .frame(height: 1)
                    }
            }

            ForEach(Array(article.sections.enumerated()), id: \.offset) { _, section in
                VStack(alignment: .leading, spacing: 10) {
                    if !section.heading.isEmpty {
                        Text(section.heading)
                            .font(FiveMinFont.ui(16, weight: .semibold))
                            .foregroundStyle(FiveMinColor.ink)
                            .padding(.leading, 10)
                            .overlay(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .fill(FiveMinColor.brand)
                                    .frame(width: 3)
                            }
                    }
                    ForEach(Array(section.paragraphs.enumerated()), id: \.offset) { _, para in
                        Text(para)
                            .font(FiveMinFont.ui(15))
                            .foregroundStyle(FiveMinColor.ink.opacity(0.92))
                            .lineSpacing(6)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                Rectangle()
                    .fill(FiveMinColor.line.opacity(0.7))
                    .frame(height: 1)
                Text(model.t("footnote"))
                    .font(FiveMinFont.ui(12))
                    .foregroundStyle(FiveMinColor.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, FiveMinDimens.padX)
        .padding(.vertical, FiveMinDimens.sectionGap)
        .background(
            RoundedRectangle(cornerRadius: FiveMinDimens.radiusCard, style: .continuous)
                .fill(FiveMinColor.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: FiveMinDimens.radiusCard, style: .continuous)
                .stroke(FiveMinColor.line.opacity(0.72), lineWidth: 1)
        )
    }

    private var relatedBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.t("knowledgeRelated"))
                .font(FiveMinFont.ui(13, weight: .medium))
                .foregroundStyle(FiveMinColor.muted)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(relatedArticles.enumerated()), id: \.element.id) { index, related in
                    NavigationLink {
                        KnowledgeDetailView(slug: related.slug)
                    } label: {
                        HStack {
                            Text(model.t(related.titleKey))
                                .font(FiveMinFont.ui(15))
                                .foregroundStyle(FiveMinColor.ink)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right")
                                .font(FiveMinFont.ui(13, weight: .semibold))
                                .foregroundStyle(FiveMinColor.muted.opacity(0.55))
                        }
                        .padding(.horizontal, FiveMinDimens.padBody)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if index < relatedArticles.count - 1 {
                        Divider()
                            .padding(.leading, 16)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: FiveMinDimens.radiusCard, style: .continuous)
                    .fill(FiveMinColor.surface)
            )
        }
    }
}
