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
                articleList(article)
            } else {
                ContentUnavailableView {
                    Label(model.t("docNotFound"), systemImage: "book.closed")
                } description: {
                    Text(model.t("footnote"))
                }
            }
        }
        .navigationTitle(article.map { model.t($0.titleKey) } ?? model.t("knowledgeTitle"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func articleList(_ article: KnowledgeArticleDTO) -> some View {
        List {
            Section {
                Text(model.t(article.titleKey))
                    .font(FiveMinFont.ui(FiveMinDimens.fsHeading, weight: .semibold))
                    .foregroundStyle(FiveMinColor.ink)
                    .fixedSize(horizontal: false, vertical: true)

                if !article.lede.isEmpty {
                    Text(article.lede)
                        .font(FiveMinFont.ui(FiveMinDimens.fsBody))
                        .foregroundStyle(FiveMinColor.text)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ForEach(Array(article.sections.enumerated()), id: \.offset) { _, section in
                Section {
                    ForEach(Array(section.paragraphs.enumerated()), id: \.offset) { _, para in
                        Text(para)
                            .font(FiveMinFont.ui(FiveMinDimens.fsBody))
                            .foregroundStyle(FiveMinColor.text)
                            .lineSpacing(5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } header: {
                    if !section.heading.isEmpty {
                        Text(section.heading)
                    }
                }
            }

            Section {
                Text(model.t("footnote"))
                    .font(FiveMinFont.ui(FiveMinDimens.fsCaption))
                    .foregroundStyle(FiveMinColor.muted)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !relatedArticles.isEmpty {
                Section {
                    ForEach(relatedArticles) { related in
                        NavigationLink {
                            KnowledgeDetailView(slug: related.slug)
                        } label: {
                            Text(model.t(related.titleKey))
                                .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                                .foregroundStyle(FiveMinColor.ink)
                                .fiveMinListRow()
                        }
                    }
                } header: {
                    Text(model.t("knowledgeRelated"))
                }
            }
        }
        .fiveMinGroupedList()
    }
}
