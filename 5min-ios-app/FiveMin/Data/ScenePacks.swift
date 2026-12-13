import Foundation

/// Built-in scene template packs → custom scenes (editable). Skips name duplicates.
enum ScenePacks {
    struct Pack: Identifiable, Equatable {
        let id: String
        let labelKey: String
        let sceneIds: [String]
    }

    static let packs: [Pack] = [
        Pack(id: "daily", labelKey: "sceneGroupDaily", sceneIds: ["washHands", "brush", "toilet"]),
        Pack(id: "kitchen", labelKey: "sceneGroupKitchen", sceneIds: ["noodles", "microwave", "tea", "coffee"]),
        Pack(id: "care", labelKey: "sceneGroupCare", sceneIds: ["skincare", "stretch", "meditation"]),
        Pack(id: "chores", labelKey: "sceneGroupChores", sceneIds: ["dishes", "takeTrash", "tidyUp"]),
    ]

    /// Apply pack using catalog minutes + localized labels. Returns count added.
    @discardableResult
    static func apply(
        packId: String,
        prefs: PrefsStore,
        catalog: SharedCatalog,
        localize: (String) -> String
    ) -> Int {
        guard let pack = packs.first(where: { $0.id == packId }) else { return 0 }
        var next = prefs.customScenes()
        var names = Set(next.map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        var added = 0
        for sid in pack.sceneIds {
            if next.count >= CustomScene.maxCount { break }
            guard let def = catalog.scenes.first(where: { $0.id == sid }) else { continue }
            let name = CustomScene.normalizedName(localize(def.labelKey))
            guard !name.isEmpty else { continue }
            let key = name.lowercased()
            if names.contains(key) { continue }
            names.insert(key)
            next.append(CustomScene(id: CustomScene.makeId(), name: name, min: CustomScene.clampMinutes(def.min)))
            added += 1
        }
        if added > 0 {
            prefs.setCustomScenes(next)
        }
        return added
    }
}
