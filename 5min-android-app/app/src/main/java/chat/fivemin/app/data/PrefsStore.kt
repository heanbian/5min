package chat.fivemin.app.data

import android.content.Context
import androidx.core.content.edit
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

data class CustomScene(
    val id: String,
    val name: String,
    val min: Int,
) {
    companion object {
        const val GROUP_ID = "custom"
        const val ID_PREFIX = "custom_"
        const val MAX_COUNT = 30
        const val MAX_NAME_LENGTH = 24

        fun makeId(): String = "$ID_PREFIX${UUID.randomUUID().toString().lowercase()}"

        fun clampMinutes(value: Int): Int = value.coerceIn(1, 90)

        fun normalizedName(raw: String): String {
            val trimmed = raw.trim()
            return if (trimmed.length <= MAX_NAME_LENGTH) trimmed else trimmed.take(MAX_NAME_LENGTH)
        }
    }
}

/** App settings only; session history lives in [HistoryStore]. */
class PrefsStore(context: Context) {
    private val sp = context.getSharedPreferences("5min_prefs", Context.MODE_PRIVATE)
    private val secure = SecureCredentialStore(context)

    /** P0: overtime insight · stand-up ritual · alert profile. */
    val p0 = P0Features(sp)

    /** Retention: streak milestones · daily nudge · week insight. */
    val retention = RetentionFeatures(sp)

    var locale: String
        get() = sp.getString(KEY_LOCALE, null).orEmpty()
        set(value) {
            sp.edit { putString(KEY_LOCALE, value) }
        }

    var ambient: String
        get() = sp.getString(KEY_AMBIENT, "off") ?: "off"
        set(value) {
            sp.edit { putString(KEY_AMBIENT, value) }
        }

    var finishTone: Boolean
        get() = sp.getBoolean(KEY_FINISH_TONE, true)
        set(value) {
            sp.edit { putBoolean(KEY_FINISH_TONE, value) }
        }

    var finishVibrate: Boolean
        get() = sp.getBoolean(KEY_FINISH_VIBRATE, true)
        set(value) {
            sp.edit { putBoolean(KEY_FINISH_VIBRATE, value) }
        }

    var finishNotify: Boolean
        get() = sp.getBoolean(KEY_FINISH_NOTIFY, true)
        set(value) {
            sp.edit { putBoolean(KEY_FINISH_NOTIFY, value) }
        }

    var storageMode: String
        get() = if (sp.getString(KEY_STORAGE_MODE, MODE_LOCAL) == MODE_CLOUD) MODE_CLOUD else MODE_LOCAL
        set(value) {
            sp.edit {
                putString(KEY_STORAGE_MODE, if (value == MODE_CLOUD) MODE_CLOUD else MODE_LOCAL)
            }
        }

    var deviceId: String
        get() = secure.deviceId
        set(value) {
            secure.deviceId = value
        }

    var deviceSecret: String
        get() = secure.deviceSecret
        set(value) {
            secure.deviceSecret = value
        }

    fun setDeviceCredentials(id: String, secret: String) {
        secure.setCredentials(id, secret)
    }

    /** Drop cloud identity when leaving cloud mode. */
    fun clearDeviceCredentials() {
        secure.clear()
    }

    /** Recovery code: deviceId:deviceSecret */
    fun formatRecoveryCode(): String {
        val id = deviceId
        val secret = deviceSecret
        if (id.isBlank() || secret.isBlank()) return ""
        return "$id:$secret"
    }

    fun parseRecoveryCode(raw: String): Pair<String, String>? {
        val text = raw.trim()
        val idx = text.indexOf(':')
        if (idx <= 0) return null
        val id = text.substring(0, idx).trim()
        val secret = text.substring(idx + 1).trim()
        if (id.isBlank() || secret.length < 32) return null
        if (!id.matches(Regex("^[0-9a-fA-F-]{36}$"))) return null
        if (!secret.matches(Regex("^[0-9a-fA-F]+$"))) return null
        return id to secret
    }

    var privacyAccepted: Boolean
        get() = sp.getBoolean(KEY_PRIVACY, false)
        set(value) {
            sp.edit { putBoolean(KEY_PRIVACY, value) }
        }

    fun customMin(fallback: Int = 5): Int {
        val n = sp.getInt(KEY_CUSTOM_MIN, fallback)
        return if (n < 1) fallback else n.coerceAtMost(90)
    }

    fun setCustomMin(value: Int) {
        sp.edit { putInt(KEY_CUSTOM_MIN, CustomScene.clampMinutes(value)) }
    }

    fun customScenes(): List<CustomScene> {
        val raw = sp.getString(KEY_CUSTOM_SCENES, null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            (0 until arr.length()).mapNotNull { i ->
                val o = arr.getJSONObject(i)
                val id = o.optString("id").ifEmpty { CustomScene.makeId() }
                val name = CustomScene.normalizedName(o.optString("name"))
                if (name.isEmpty()) return@mapNotNull null
                CustomScene(
                    id = id,
                    name = name,
                    min = CustomScene.clampMinutes(o.optInt("min", 5)),
                )
            }.take(CustomScene.MAX_COUNT)
        }.getOrDefault(emptyList())
    }

    fun setCustomScenes(scenes: List<CustomScene>) {
        val cleaned = scenes
            .map { scene ->
                CustomScene(
                    id = scene.id.ifEmpty { CustomScene.makeId() },
                    name = CustomScene.normalizedName(scene.name),
                    min = CustomScene.clampMinutes(scene.min),
                )
            }
            .filter { it.name.isNotEmpty() }
            .take(CustomScene.MAX_COUNT)
        val arr = JSONArray()
        cleaned.forEach { scene ->
            arr.put(
                JSONObject().apply {
                    put("id", scene.id)
                    put("name", scene.name)
                    put("min", scene.min)
                },
            )
        }
        sp.edit { putString(KEY_CUSTOM_SCENES, arr.toString()) }
    }

    // —— Light on-device profiles (prefs + scenes; never cloud secrets) ——

    data class LightProfile(val id: String, val name: String, val snapshot: JSONObject)

    fun listProfiles(): List<LightProfile> {
        val raw = sp.getString(KEY_PROFILES, null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            (0 until arr.length()).mapNotNull { i ->
                val o = arr.optJSONObject(i) ?: return@mapNotNull null
                val id = o.optString("id")
                val name = CustomScene.normalizedName(o.optString("name"))
                if (id.isEmpty() || name.isEmpty()) return@mapNotNull null
                LightProfile(id, name, o.optJSONObject("snapshot") ?: JSONObject())
            }.take(MAX_PROFILES)
        }.getOrDefault(emptyList())
    }

    var activeProfileId: String
        get() = sp.getString(KEY_ACTIVE_PROFILE, "").orEmpty()
        set(value) {
            sp.edit { putString(KEY_ACTIVE_PROFILE, value) }
        }

    private fun captureSnapshot(): JSONObject {
        return JSONObject().apply {
            put("locale", locale)
            put("ambient", ambient)
            put("finishTone", finishTone)
            put("finishVibrate", finishVibrate)
            put("finishNotify", finishNotify)
            put("customMin", customMin())
            put("standRitual", p0.standRitual)
            put("alertProfile", p0.alertProfile)
            put("overtimeInsight", p0.showOvertimeInsight)
            put("nudgeEnabled", retention.nudgeEnabled)
            put("nudgeHour", retention.nudgeHour)
            put("nudgeDays", retention.nudgeDays)
            put("focusQuietEnabled", retention.focusQuietEnabled)
            put("focusQuietStart", retention.focusQuietStart)
            put("focusQuietEnd", retention.focusQuietEnd)
            put(
                "customScenes",
                JSONArray().also { arr ->
                    customScenes().forEach { s ->
                        arr.put(
                            JSONObject().apply {
                                put("id", s.id)
                                put("name", s.name)
                                put("min", s.min)
                            },
                        )
                    }
                },
            )
        }
    }

    private fun applySnapshot(snap: JSONObject) {
        if (snap.has("locale")) locale = snap.optString("locale")
        if (snap.has("ambient")) ambient = snap.optString("ambient", "off")
        if (snap.has("finishTone")) finishTone = snap.optBoolean("finishTone", true)
        if (snap.has("finishVibrate")) finishVibrate = snap.optBoolean("finishVibrate", true)
        if (snap.has("finishNotify")) finishNotify = snap.optBoolean("finishNotify", true)
        if (snap.has("customMin")) setCustomMin(snap.optInt("customMin", 5))
        if (snap.has("standRitual")) p0.standRitual = snap.optString("standRitual")
        if (snap.has("alertProfile")) p0.alertProfile = snap.optString("alertProfile")
        if (snap.has("overtimeInsight")) p0.showOvertimeInsight = snap.optBoolean("overtimeInsight", true)
        if (snap.has("nudgeEnabled")) retention.nudgeEnabled = snap.optBoolean("nudgeEnabled", false)
        if (snap.has("nudgeHour")) retention.nudgeHour = snap.optInt("nudgeHour", 9)
        if (snap.has("nudgeDays")) retention.nudgeDays = snap.optString("nudgeDays")
        if (snap.has("focusQuietEnabled")) retention.focusQuietEnabled = snap.optBoolean("focusQuietEnabled", false)
        if (snap.has("focusQuietStart")) retention.focusQuietStart = snap.optInt("focusQuietStart", 22)
        if (snap.has("focusQuietEnd")) retention.focusQuietEnd = snap.optInt("focusQuietEnd", 7)
        val scenesArr = snap.optJSONArray("customScenes")
        if (scenesArr != null) {
            val scenes = (0 until scenesArr.length()).mapNotNull { i ->
                val o = scenesArr.optJSONObject(i) ?: return@mapNotNull null
                val name = CustomScene.normalizedName(o.optString("name"))
                if (name.isEmpty()) return@mapNotNull null
                CustomScene(
                    id = o.optString("id").ifEmpty { CustomScene.makeId() },
                    name = name,
                    min = CustomScene.clampMinutes(o.optInt("min", 5)),
                )
            }
            setCustomScenes(scenes)
        }
    }

    fun saveActiveProfileSnapshot() {
        val id = activeProfileId
        if (id.isEmpty()) return
        val list = listProfiles().toMutableList()
        val idx = list.indexOfFirst { it.id == id }
        if (idx < 0) return
        list[idx] = list[idx].copy(snapshot = captureSnapshot())
        writeProfiles(list)
    }

    fun addProfile(name: String): LightProfile? {
        val list = listProfiles().toMutableList()
        if (list.size >= MAX_PROFILES) return null
        val cleaned = CustomScene.normalizedName(name)
        if (cleaned.isEmpty()) return null
        saveActiveProfileSnapshot()
        val profile = LightProfile(
            id = "profile_${UUID.randomUUID().toString().lowercase()}",
            name = cleaned,
            snapshot = captureSnapshot(),
        )
        list.add(profile)
        writeProfiles(list)
        activeProfileId = profile.id
        return profile
    }

    fun switchProfile(id: String): Boolean {
        val target = listProfiles().firstOrNull { it.id == id } ?: return false
        saveActiveProfileSnapshot()
        applySnapshot(target.snapshot)
        activeProfileId = id
        return true
    }

    private fun writeProfiles(list: List<LightProfile>) {
        val arr = JSONArray()
        list.take(MAX_PROFILES).forEach { p ->
            arr.put(
                JSONObject().apply {
                    put("id", p.id)
                    put("name", p.name)
                    put("snapshot", p.snapshot)
                },
            )
        }
        sp.edit { putString(KEY_PROFILES, arr.toString()) }
    }

    companion object {
        private const val KEY_LOCALE = "locale"
        private const val KEY_AMBIENT = "ambient"
        private const val KEY_FINISH_TONE = "finish_tone"
        private const val KEY_FINISH_VIBRATE = "finish_vibrate"
        private const val KEY_FINISH_NOTIFY = "finish_notify"
        private const val KEY_PRIVACY = "privacy_accepted"
        private const val KEY_CUSTOM_MIN = "custom_min"
        private const val KEY_CUSTOM_SCENES = "custom_scenes"
        private const val KEY_STORAGE_MODE = "storage_mode"
        private const val KEY_PROFILES = "5min.profiles"
        private const val KEY_ACTIVE_PROFILE = "5min.profiles_active"
        const val MAX_PROFILES = 3
        const val MODE_LOCAL = "local"
        const val MODE_CLOUD = "cloud"
    }
}
