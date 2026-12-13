package chat.fivemin.app.data

/**
 * Built-in scene template packs → custom scenes. Skips name duplicates.
 */
object ScenePacks {
    data class Pack(val id: String, val labelKey: String, val sceneIds: List<String>)

    val packs = listOf(
        Pack("daily", "sceneGroupDaily", listOf("washHands", "brush", "toilet")),
        Pack("kitchen", "sceneGroupKitchen", listOf("noodles", "microwave", "tea", "coffee")),
        Pack("care", "sceneGroupCare", listOf("skincare", "stretch", "meditation")),
        Pack("chores", "sceneGroupChores", listOf("dishes", "takeTrash", "tidyUp")),
    )

    fun apply(
        packId: String,
        prefs: PrefsStore,
        catalog: SharedCatalog,
        localize: (String) -> String,
    ): Int {
        val pack = packs.firstOrNull { it.id == packId } ?: return 0
        val next = prefs.customScenes().toMutableList()
        val names = next.map { it.name.trim().lowercase() }.toMutableSet()
        var added = 0
        for (sid in pack.sceneIds) {
            if (next.size >= CustomScene.MAX_COUNT) break
            val def = catalog.scenes.firstOrNull { it.id == sid } ?: continue
            val name = CustomScene.normalizedName(localize(def.labelKey))
            if (name.isEmpty()) continue
            val key = name.lowercase()
            if (names.contains(key)) continue
            names.add(key)
            next.add(
                CustomScene(
                    id = CustomScene.makeId(),
                    name = name,
                    min = CustomScene.clampMinutes(def.min),
                ),
            )
            added += 1
        }
        if (added > 0) prefs.setCustomScenes(next)
        return added
    }
}
