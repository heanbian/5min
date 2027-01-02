import SwiftUI

struct KnowledgeListView: View {
    @Environment(TimerViewModel.self) private var model

    private var catalog: KnowledgeCatalog { .shared }

    private var groupedArticles: [(group: KnowledgeGroupDTO, articles: [KnowledgeArticleDTO])] {
        catalog.listGroups().map { group in
            let items = group.slugs.compactMap { catalog.article(slug: $0, locale: model.locale) }
            return (group, items)
        }
    }

    var body: some View {
        List {
            Section {
                Text(model.t("knowledgeIntro"))
                    .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                    .foregroundStyle(FiveMinColor.text)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, FiveMinDimens.spaceXs)
            }

            ForEach(groupedArticles, id: \.group.id) { entry in
                if !entry.articles.isEmpty {
                    Section {
                        ForEach(entry.articles) { article in
                            NavigationLink {
                                KnowledgeDetailView(slug: article.slug)
                            } label: {
                                Text(model.t(article.titleKey))
                                    .font(FiveMinFont.ui(FiveMinDimens.fsBody, weight: .medium))
                                    .foregroundStyle(FiveMinColor.ink)
                                    .frame(minHeight: FiveMinDimens.tap, alignment: .leading)
                            }
                        }
                    } header: {
                        Text("\(model.t(entry.group.titleKey)) · \(entry.articles.count)")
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
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
        .listStyle(.insetGrouped)
        .navigationTitle(model.t("knowledgeTitle"))
        .navigationBarTitleDisplayMode(.large)
    }
}
