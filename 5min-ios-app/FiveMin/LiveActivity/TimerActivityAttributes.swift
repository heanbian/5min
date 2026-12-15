import Foundation

#if !targetEnvironment(macCatalyst)
import ActivityKit

public struct TimerActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var endAt: Date
        public var remainMs: Int64
        public var running: Bool
        public var sceneTitle: String
        /// Optional session summary shown briefly on end.
        public var todayCount: Int?
        public var streakDays: Int?

        public init(
            endAt: Date,
            remainMs: Int64,
            running: Bool,
            sceneTitle: String,
            todayCount: Int? = nil,
            streakDays: Int? = nil
        ) {
            self.endAt = endAt
            self.remainMs = remainMs
            self.running = running
            self.sceneTitle = sceneTitle
            self.todayCount = todayCount
            self.streakDays = streakDays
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
