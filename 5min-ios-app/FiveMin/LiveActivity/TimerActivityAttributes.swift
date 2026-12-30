import Foundation

#if os(iOS) && !targetEnvironment(macCatalyst)
import ActivityKit

public struct TimerActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var endAt: Date
        public var remainMs: Int64
        public var running: Bool
        public var sceneTitle: String
        /// Counting up after the planned end (lock-screen overtime).
        public var inOvertime: Bool
        public var overtimeMs: Int64
        /// Optional session summary shown briefly on end.
        public var todayCount: Int?
        public var streakDays: Int?
        /// Short ritual nudge on finish / overtime (lock screen).
        public var ritualHint: String?

        public init(
            endAt: Date,
            remainMs: Int64,
            running: Bool,
            sceneTitle: String,
            inOvertime: Bool = false,
            overtimeMs: Int64 = 0,
            todayCount: Int? = nil,
            streakDays: Int? = nil,
            ritualHint: String? = nil
        ) {
            self.endAt = endAt
            self.remainMs = remainMs
            self.running = running
            self.sceneTitle = sceneTitle
            self.inOvertime = inOvertime
            self.overtimeMs = overtimeMs
            self.todayCount = todayCount
            self.streakDays = streakDays
            self.ritualHint = ritualHint
        }
    }

    public var sceneId: String
    public var sceneTitle: String

    public init(sceneId: String, sceneTitle: String) {
        self.sceneId = sceneId
        self.sceneTitle = sceneTitle
    }
}
#endif
