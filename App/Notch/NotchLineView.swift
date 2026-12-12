import SwiftUI

/// One line of text with its controls. Never wraps.
struct NotchLineView: View {
    let content: NotchContent
    let actions: NotchActions

    var body: some View {
        HStack(spacing: 8) {
            switch content {
            case .tip(let emoji, let message), .done(let emoji, let message):
                label(emoji, message)
            case .nudge(let emoji, let message):
                label(emoji, message)
                HStack(spacing: 6) {
                    Button("Start", action: actions.start)
                        .buttonStyle(NotchButtonStyle(isProminent: true))
                    Button("Snooze") { actions.snooze(5) }
                        .buttonStyle(NotchButtonStyle(isProminent: false))
                        .help("Snooze 5 minutes. Right-click for more.")
                        .contextMenu {
                            Button("Snooze 15 Minutes") { actions.snooze(15) }
                            Button("Skip This One") { actions.skip() }
                        }
                }
                .padding(.leading, 6)
            case .countdown(let emoji, let message, let remaining, let total):
                label(emoji, message)
                ProgressLine(fraction: total > 0 ? Double(remaining) / Double(total) : 0)
                Text(Self.time(remaining))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(minWidth: 28, alignment: .trailing)
            }
        }
        .font(.system(size: 12.5, weight: .medium))
        .foregroundStyle(.white)
        .lineLimit(1)
        .padding(.leading, 14)
        .padding(.trailing, trailingPadding)
    }

    /// Buttons are capsules, so they sit closer to the rounded edge than text does.
    private var trailingPadding: CGFloat {
        if case .nudge = content { 7 } else { 14 }
    }

    private func label(_ emoji: String, _ message: String) -> some View {
        HStack(spacing: 7) {
            Text(emoji).accessibilityHidden(true)
            Text(message).fixedSize()
        }
    }

    static func time(_ seconds: Int) -> String {
        seconds < 60 ? "\(seconds)s" : String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

struct ProgressLine: View {
    let fraction: Double
    var width: CGFloat = 72

    var body: some View {
        Capsule()
            .fill(.white.opacity(0.18))
            .frame(width: width, height: 3)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(0.85))
                    .frame(width: width * min(max(fraction, 0), 1), height: 3)
            }
            .accessibilityHidden(true)
    }
}

struct NotchButtonStyle: ButtonStyle {
    let isProminent: Bool
    @State private var isHovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11.5, weight: .semibold))
            // Never shortened to "Snoo…", however little room the row is offered.
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(isProminent ? .black : .white)
            .padding(.horizontal, 10)
            .frame(height: 21)
            .background(isProminent ? .white : .white.opacity(isHovering ? 0.28 : 0.18), in: .capsule)
            .opacity(configuration.isPressed ? 0.7 : (isProminent && isHovering ? 0.88 : 1))
            .contentShape(.capsule)
            .onHover { isHovering = $0 }
    }
}
