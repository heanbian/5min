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
            VStack(alignment: .leading, spacing: FiveMinDimens.spaceMd) {
                articleCard(article)

                if !relatedArticles.isEmpty {
                    relatedBlock
                }
            }
            .padding(.horizontal, FiveMinDimens.padX)
            .padding(.vertical, FiveMinDimens.spaceSm)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
    }

    private func articleCard(_ article: KnowledgeArticleDTO) -> some View {
        VStack(alignment: .leading, spacing: FiveMinDimens.spaceMd) {
            Text(model.t(article.titleKey))
                .font(FiveMinFont.ui(FiveMinDimens.fsHeading, weight: .semibold))
                .foregroundStyle(FiveMinColor.ink)
                .fixedSize(horizontal: false, vertical: true)

            if !article.lede.isEmpty {
                Text(article.lede)
                    .font(FiveMinFont.ui(FiveMinDimens.fsBody))
                    .foregroundStyle(FiveMinColor.text)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, FiveMinDimens.spaceXs)
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(FiveMinColor.line)
                            .frame(height: PlatformDisplay.hairline(scale: 2))
                    }
            }

            ForEach(Array(article.sections.enumerated()), id: \.offset) { _, section in
                VStack(alignment: .leading, spacing: FiveMinDimens.spaceXs) {
                    if !section.heading.isEmpty {
                        Text(section.heading)
                            .font(FiveMinFont.ui(FiveMinDimens.fsTitle, weight: .semibold))
                            .foregroundStyle(FiveMinColor.ink)
                            .padding(.leading, FiveMinDimens.spaceXs)
                            .overlay(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .fill(FiveMinColor.brand)
                                    .frame(width: 3)
                            }
                    }
                    ForEach(Array(section.paragraphs.enumerated()), id: \.offset) { _, para in
                        Text(para)
                            .font(FiveMinFont.ui(FiveMinDimens.fsBody))
                            .foregroundStyle(FiveMinColor.text)
                            .lineSpacing(7)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            VStack(alignment: .leading, spacing: FiveMinDimens.spaceXs) {
                Rectangle()
                    .fill(FiveMinColor.line)
                    .frame(height: PlatformDisplay.hairline(scale: 2))
                Text(model.t("footnote"))
                    .font(FiveMinFont.ui(FiveMinDimens.fsCaption))
                    .foregroundStyle(FiveMinColor.muted)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, FiveMinDimens.spaceTiny)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, FiveMinDimens.padX)
        .padding(.vertical, FiveMinDimens.spaceMd)
        .background(
            RoundedRectangle(cornerRadius: FiveMinDimens.radius, style: .continuous)
                .fill(FiveMinColor.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: FiveMinDimens.radius, style: .continuous)
                .stroke(FiveMinColor.line, lineWidth: PlatformDisplay.hairline(scale: 2))
        )
    }

    private var relatedBlock: some View {
        VStack(alignment: .leading, spacing: FiveMinDimens.spaceXs) {
            Text(model.t("knowledgeRelated"))
                .font(FiveMinFont.ui(13, weight: .semibold))
                .foregroundStyle(FiveMinColor.muted)
                .padding(.horizontal, FiveMinDimens.spaceTiny)

            VStack(spacing: 0) {
                ForEach(Array(relatedArticles.enumerated()), id: \.element.id) { index, related in
                    NavigationLink {
                        KnowledgeDetailView(slug: related.slug)
                    } label: {
                        HStack {
                            Text(model.t(related.titleKey))
                                .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: .medium))
                                .foregroundStyle(FiveMinColor.ink)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: FiveMinDimens.spaceXs)
                            Image(systemName: "chevron.forward")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(FiveMinColor.muted)
                        }
                        .padding(.horizontal, FiveMinDimens.padBody)
                        .padding(.vertical, FiveMinDimens.spaceXs)
                        .frame(minHeight: FiveMinDimens.rowH)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if index < relatedArticles.count - 1 {
                        Divider()
                            .padding(.leading, FiveMinDimens.padBody)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: FiveMinDimens.radius, style: .continuous)
                    .fill(FiveMinColor.surface)
            )
        }
    }
}
