package chat.fivemin.app.data

object AppLocales {
    val supported: List<String> = listOf("zh-CN", "zh-TW", "en")

    /** Previously shipped UI languages; stored values fall back to English. */
    private val retired: Set<String> = setOf("fr", "ru", "es", "ar", "de", "bo", "ja", "ko", "pt", "id")

    fun isSupported(code: String): Boolean = code in supported

    fun isRetired(base: String): Boolean = base in retired

    fun normalize(code: String, fallback: String = "zh-CN"): String {
        val trimmed = code.trim().replace('_', '-')
        if (isSupported(trimmed)) return trimmed
        if (trimmed.isEmpty()) return fallback
        val parts = trimmed.split('-')
        val base = parts.firstOrNull()?.lowercase().orEmpty()
        val region = parts.getOrNull(1)?.uppercase().orEmpty()
        return when {
            base == "zh" && (region == "TW" || region == "HK" || region == "MO" ||
                trimmed.lowercase().contains("hant")) -> "zh-TW"
            base == "zh" -> "zh-CN"
            base == "en" -> "en"
            isRetired(base) -> "en"
            else -> fallback
        }
    }

    fun filter(codes: List<String>): List<String> {
        val hit = supported.filter { it in codes }
        return hit.ifEmpty { supported }
    }
}
