import Foundation

struct KnowledgeSectionDTO: Codable, Hashable {
    let heading: String
    let paragraphs: [String]
}

struct KnowledgeArticleDTO: Codable, Hashable, Identifiable {
    let slug: String
    let titleKey: String
    let lede: String
    let sections: [KnowledgeSectionDTO]

    var id: String { slug }
}

struct KnowledgeGroupDTO: Codable, Identifiable, Hashable {
    let id: String
    let titleKey: String
    let slugs: [String]
}

private struct KnowledgeCatalogFile: Codable {
    let groups: [KnowledgeGroupDTO]
    let articles: [String: KnowledgeArticleDTO]
}

/// Native 如厕小知识 — loads `shared/knowledge-catalog.json` (habit reminders only; no external links).
final class KnowledgeCatalog {
    static let shared = KnowledgeCatalog()

    private let groups: [KnowledgeGroupDTO]
    private let articles: [String: KnowledgeArticleDTO]

    private init() {
        let url = Bundle.main.url(
            forResource: "knowledge-catalog",
            withExtension: "json",
            subdirectory: "shared"
        )
        guard let url,
              let data = try? Data(contentsOf: url),
              let root = try? JSONDecoder().decode(KnowledgeCatalogFile.self, from: data)
        else {
            self.groups = []
            self.articles = [:]
            return
        }
        self.groups = root.groups
        self.articles = root.articles
    }

    func listGroups() -> [KnowledgeGroupDTO] {
        groups
    }

    func article(slug: String) -> KnowledgeArticleDTO? {
        let id = slug.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else { return nil }
        return articles[id]
    }

    func relatedSlugs(slug: String, limit: Int = 3) -> [String] {
        guard let article = article(slug: slug) else { return [] }
        let cap = max(0, limit)
        guard cap > 0 else { return [] }
        let pool: [String]
        if let group = groups.first(where: { $0.slugs.contains(article.slug) }) {
            pool = group.slugs.filter { $0 != article.slug }
        } else {
            pool = articles.keys.filter { $0 != article.slug }.sorted()
        }
        return Array(pool.prefix(cap))
    }
}