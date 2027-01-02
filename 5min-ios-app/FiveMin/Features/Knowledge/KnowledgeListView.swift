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
            .listRowBackground(FiveMinColor.brandSoft.opacity(0.85))
            .listRowSeparator(.hidden)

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
                        HStack(spacing: FiveMinDimens.spaceTiny) {
                            Text(model.t(entry.group.titleKey))
                                .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .semibold))
                                .foregroundStyle(FiveMinColor.muted)
                            Text("\(entry.articles.count)")
                                .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .medium))
                                .foregroundStyle(FiveMinColor.muted)
                        }
                        .textCase(nil)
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
        .scrollContentBackground(.hidden)
        .background(
            LinearGradient(
                colors: [FiveMinColor.bg, FiveMinColor.bg2, FiveMinColor.bgBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
        .navigationTitle(model.t("knowledgeTitle"))
        .navigationBarTitleDisplayMode(.large)
    }
}
