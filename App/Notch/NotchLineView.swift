import NotchOutCore
import SwiftUI

/// One line of text with its controls. Never wraps.
struct NotchLineView: View {
    let content: NotchContent
    let actions: NotchActions
    @Environment(\.strings) private var t

    var body: some View {
        HStack(spacing: 8) {
            switch content {
            case .tip(let emoji, let message), .done(let emoji, let message):
                label(emoji, message)
            case .nudge(let emoji, let message):
                label(emoji, message)
                HStack(spacing: 6) {
                    Button(t("Start"), action: actions.start)
                        .buttonStyle(NotchButtonStyle(isProminent: true))
                    Button(t("Snooze")) { actions.snooze(5) }
                        .buttonStyle(NotchButtonStyle(isProminent: false))
                        .help(t("Snooze 5 minutes. Right-click for more."))
                        .contextMenu {
                            Button(t("Snooze 15 Minutes")) { actions.snooze(15) }
                            Button(t("Skip This One")) { actions.skip() }
                        }
                }
                .padding(.leading, 6)
            case .starRequest:
                HStack(spacing: 7) {
                    Image(systemName: "star.fill").foregroundStyle(Color.star).accessibilityHidden(true)
                    Text(t("Enjoying Notch Out?")).fixedSize()
                }
                HStack(spacing: 6) {
                    Button(t("Star on GitHub"), action: actions.openGitHub)
                        .buttonStyle(NotchButtonStyle(isProminent: true, tint: .star))
                    Button(t("No Thanks"), action: actions.closeStarRequest)
                        .buttonStyle(NotchButtonStyle(isProminent: false))
                }
                .padding(.leading, 6)
            case .countdown(let emoji, let message, let remaining, let total):
                label(emoji, message)
                ProgressLine(fraction: total > 0 ? Double(remaining) / Double(total) : 0)
                Text(Self.time(remaining, t))
                    .monospacedDigit()
                    .fixedSize()
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(minWidth: 28, alignment: .trailing)
                Button(t("Finish"), action: actions.skip)
                    .buttonStyle(NotchButtonStyle(isProminent: false))
                    .padding(.leading, 2)
            }
        }
        .appFont(12.5, .medium)
        .foregroundStyle(.white)
        .lineLimit(1)
        .padding(.leading, 14)
        .padding(.trailing, trailingPadding)
    }

    /// Buttons are capsules, so they sit closer to the rounded edge than text does.
    private var trailingPadding: CGFloat {
        switch content {
        case .nudge, .countdown, .starRequest: 7
        case .tip, .done: 14
        }
    }

    private func label(_ emoji: String, _ message: String) -> some View {
        HStack(spacing: 7) {
            Text(emoji).fixedSize().accessibilityHidden(true)
            Text(message).fixedSize()
        }
    }

    static func time(_ seconds: Int, _ t: Strings) -> String {
        seconds < 60 ? t("{seconds}s", ["seconds": t.number(seconds)]) : t.digits(String(format: "%d:%02d", seconds / 60, seconds % 60))
    }
}

extension Color {
    static let star = Color(red: 1, green: 0.8, blue: 0.2)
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
    /// The fill of a prominent button.
    var tint = Color.white
    var height: CGFloat = 21
    @State private var isHovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .appFont(11.5, .semibold)
            // Never shortened to "Snoo…", however little room the row is offered.
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(isProminent ? .black : .white)
            .padding(.horizontal, 10)
            .frame(height: height)
            .background(isProminent ? tint : .white.opacity(isHovering ? 0.28 : 0.18), in: .capsule)
            .opacity(configuration.isPressed ? 0.7 : (isProminent && isHovering ? 0.88 : 1))
            .contentShape(.capsule)
            .onHover { isHovering = $0 }
    }
}
