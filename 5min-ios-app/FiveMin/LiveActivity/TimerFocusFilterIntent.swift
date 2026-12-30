import AppIntents
import Foundation

#if os(iOS) && !targetEnvironment(macCatalyst)
/// Sleep / Do Not Disturb: finish alerts become vibrate-only.
struct TimerFocusFilterIntent: SetFocusFilterIntent {
    static var title: LocalizedStringResource = "intent.focusFilter.title"
    static var description = IntentDescription("intent.focusFilter.description")

    /// Default must be off: iOS calls `perform()` with default values when Focus ends.
    @Parameter(title: "intent.focusFilter.vibrateOnly", default: false)
    var vibrateOnly: Bool

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: LocalizedStringResource("intent.focusFilter.title"))
    }

    func perform() async throws -> some IntentResult {
        WidgetShared.focusVibrateOnly = vibrateOnly
        return .result()
    }

    static func suggestedFocusFilters(for context: FocusFilterSuggestionContext) async -> [TimerFocusFilterIntent] {
        let filter = TimerFocusFilterIntent()
        filter.vibrateOnly = true
        return [filter]
    }
}
#endif
