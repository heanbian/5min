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

/// Native 如厕小知识 — loads `shared/knowledge-catalog.json` (+ `.en` for non-Chinese).
/// Habit reminders only; no external links.
final class KnowledgeCatalog {
    static let shared = KnowledgeCatalog()

    private let groups: [KnowledgeGroupDTO]
    private let articlesZh: [String: KnowledgeArticleDTO]
    private let articlesEn: [String: KnowledgeArticleDTO]

    private init() {
        let zh = Self.loadFile(named: "knowledge-catalog")
        let en = Self.loadFile(named: "knowledge-catalog.en")
        self.groups = zh?.groups ?? en?.groups ?? []
        self.articlesZh = zh?.articles ?? [:]
        self.articlesEn = en?.articles ?? zh?.articles ?? [:]
    }

    private static func loadFile(named name: String) -> KnowledgeCatalogFile? {
        let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "shared")
            ?? Bundle.main.url(forResource: name, withExtension: "json")
        guard let url,
              let data = try? Data(contentsOf: url),
              let root = try? JSONDecoder().decode(KnowledgeCatalogFile.self, from: data)
        else { return nil }
        return root
    }

    func listGroups() -> [KnowledgeGroupDTO] {
        groups
    }

    /// Resolve article body by app locale: Chinese packs use zh catalog; others use English.
    func article(slug: String, locale: String) -> KnowledgeArticleDTO? {
        let id = slug.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else { return nil }
        let pack = articles(for: locale)
        return pack[id]
    }

    func article(slug: String) -> KnowledgeArticleDTO? {
        article(slug: slug, locale: AppLocales.normalize(""))
    }

    private func articles(for locale: String) -> [String: KnowledgeArticleDTO] {
        let code = AppLocales.normalize(locale)
        if code.hasPrefix("zh") {
            return articlesZh.isEmpty ? articlesEn : articlesZh
        }
        return articlesEn.isEmpty ? articlesZh : articlesEn
    }

    func relatedSlugs(slug: String, locale: String, limit: Int = 3) -> [String] {
        guard article(slug: slug, locale: locale) != nil else { return [] }
        let cap = max(0, limit)
        guard cap > 0 else { return [] }
        let pack = articles(for: locale)
        let pool: [String]
        if let group = groups.first(where: { $0.slugs.contains(slug) }) {
            pool = group.slugs.filter { $0 != slug && pack[$0] != nil }
        } else {
            pool = pack.keys.filter { $0 != slug }.sorted()
        }
        return Array(pool.prefix(cap))
    }
}
