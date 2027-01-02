import SwiftUI

/// Timer digits in SF Rounded, matching the iOS Clock countdown.
struct DigitalWatchTime: View {
    let text: String
    let color: Color
    /// Running colon blink, about one second.
    var blinking: Bool = false

    var body: some View {
        TimelineView(.animation(minimumInterval: blinking ? 0.5 : 60, paused: !blinking)) { context in
            let colonLit = !blinking || Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0
            let parts = splitTime(text)
            GeometryReader { geo in
                let fontSize = min(geo.size.width * 0.42, geo.size.height * 0.92, 96)
                HStack(spacing: 0) {
                    Text(parts.minutes)
                    Text(":")
                        .opacity(colonLit ? 1 : 0.28)
                    Text(parts.seconds)
                }
                .font(.system(size: max(fontSize, 22), weight: .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(color)
                .minimumScaleFactor(0.4)
                .lineLimit(1)
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .accessibilityHidden(true)
    }

    private func splitTime(_ raw: String) -> (minutes: String, seconds: String) {
        let parts = raw.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        if parts.count == 2 {
            return (String(parts[0]), String(parts[1]))
        }
        return (raw, "")
    }
}
