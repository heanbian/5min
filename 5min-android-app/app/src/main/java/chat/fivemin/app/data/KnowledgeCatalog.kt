package chat.fivemin.app.data

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

data class KnowledgeSection(
    val heading: String,
    val paragraphs: List<String>,
)

data class KnowledgeArticle(
    val slug: String,
    val titleKey: String,
    val lede: String,
    val sections: List<KnowledgeSection>,
)

data class KnowledgeGroup(
    val id: String,
    val titleKey: String,
    val slugs: List<String>,
)

/**
 * Native knowledge catalog: groups + article bodies from assets/shared/knowledge-catalog.json
 */
object KnowledgeCatalog {
    @Volatile
    private var groups: List<KnowledgeGroup> = emptyList()
    @Volatile
    private var articles: Map<String, KnowledgeArticle> = emptyMap()

    fun load(context: Context) {
        if (groups.isNotEmpty()) return
        synchronized(this) {
            if (groups.isNotEmpty()) return
            val raw = context.assets.open("shared/knowledge-catalog.json")
                .bufferedReader()
                .use { it.readText() }
            val root = JSONObject(raw)
            groups = parseGroups(root.getJSONArray("groups"))
            articles = parseArticles(root.getJSONObject("articles"))
        }
    }

    fun listGroups(): List<KnowledgeGroup> = groups

    fun getArticle(slug: String): KnowledgeArticle? = articles[slug]

    fun relatedSlugs(slug: String, limit: Int = 3): List<String> {
        val article = getArticle(slug) ?: return emptyList()
        val group = groups.find { it.slugs.contains(article.slug) }
        val pool = (group?.slugs ?: articles.keys.toList()).filter { it != article.slug }
        return pool.take(limit.coerceAtLeast(0))
    }

    private fun parseGroups(arr: JSONArray): List<KnowledgeGroup> {
        val out = mutableListOf<KnowledgeGroup>()
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            out += KnowledgeGroup(
                id = o.getString("id"),
                titleKey = o.getString("titleKey"),
                slugs = stringList(o.getJSONArray("slugs")),
            )
        }
        return out
    }

    private fun parseArticles(obj: JSONObject): Map<String, KnowledgeArticle> {
        val out = linkedMapOf<String, KnowledgeArticle>()
        val keys = obj.keys()
        while (keys.hasNext()) {
            val key = keys.next()
            val o = obj.getJSONObject(key)
            out[key] = KnowledgeArticle(
                slug = o.getString("slug"),
                titleKey = o.getString("titleKey"),
                lede = o.optString("lede", ""),
                sections = parseSections(o.optJSONArray("sections")),
            )
        }
        return out
    }

    private fun parseSections(arr: JSONArray?): List<KnowledgeSection> {
        if (arr == null) return emptyList()
        val out = mutableListOf<KnowledgeSection>()
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            out += KnowledgeSection(
                heading = o.optString("heading", ""),
                paragraphs = stringList(o.optJSONArray("paragraphs")),
            )
        }
        return out
    }

    private fun stringList(arr: JSONArray?): List<String> {
        if (arr == null) return emptyList()
        return List(arr.length()) { i -> arr.getString(i) }
    }
}