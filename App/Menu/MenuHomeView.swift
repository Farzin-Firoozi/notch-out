import NotchOutCore
import SwiftUI

struct MenuHomeView: View {
    let breaks: BreakCoordinator
    let updates: UpdateChecker
    let close: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            if let title = breaks.status.title {
                banner(title)
            } else {
                HStack(spacing: 10) {
                    TimerCard(title: "Small break", symbol: "eye", timer: breaks.status.small) { take(.eye) }
                    TimerCard(title: "Long break", symbol: "figure.walk", timer: breaks.status.long) { take(.movement) }
                }
            }
            footer
            if let version = updates.available {
                HStack(spacing: 6) {
                    Text("Version \(version.description) is available").font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.6))
                    Spacer()
                    UpdateButton().buttonStyle(NotchButtonStyle(isProminent: false))
                }
            }
            #if DEBUG
            if !breaks.heldBackBy.isEmpty {
                Text("Debug, held back by: \(breaks.heldBackBy.map(\.rawValue).sorted().joined(separator: ", "))")
                    .font(.system(size: 11))
            }
            #endif
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 16)
        .foregroundStyle(.white)
    }

    /// The line in the notch shows the break itself, so the menu gets out of the way.
    private func take(_ kind: BreakKind) {
        breaks.startBreak(kind)
        close()
    }

    private func banner(_ title: String) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 14, weight: .semibold)).monospacedDigit()
            Spacer()
            switch breaks.status.mode {
            case .nudge:
                button("Start", isProminent: true) { breaks.startBreak(); close() }
                button("Snooze 5 min") { breaks.snooze(minutes: 5) }
                button("15 min") { breaks.snooze(minutes: 15) }.accessibilityLabel("Snooze 15 minutes")
                button("Skip") { breaks.skip() }
            case .onBreak:
                button("End Early") { breaks.skip() }
            case .paused:
                button("Resume", isProminent: true) { breaks.resume() }
            case .working:
                EmptyView()
            }
        }
        .padding(14)
        .background(.white.opacity(0.09), in: .rect(cornerRadius: 14, style: .continuous))
    }

    private var footer: some View {
        HStack(spacing: 6) {
            if breaks.status.mode == .working || breaks.status.mode == .paused {
                button("Show a Tip") { breaks.showTip(); close() }
            }
            if breaks.status.mode == .working {
                Text("Pause").font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.6)).padding(.leading, 6)
                button("30 min") { breaks.pause(for: 30 * 60) }.accessibilityLabel("Pause for 30 minutes")
                button("1 hour") { breaks.pause(for: 60 * 60) }.accessibilityLabel("Pause for 1 hour")
                button("Tomorrow") { breaks.pauseUntilTomorrow() }.accessibilityLabel("Pause until tomorrow")
            }
            Spacer()
            Text("\(breaks.stats.today.completed) taken, \(breaks.stats.today.skipped) skipped")
                .help("Breaks today")
                .accessibilityLabel("Today: \(breaks.stats.today.completed) breaks taken, \(breaks.stats.today.skipped) skipped")
                .font(.system(size: 11.5))
                .foregroundStyle(.white.opacity(0.6))
                .lineLimit(1)
        }
    }

    private func button(_ title: String, isProminent: Bool = false, action: @escaping () -> Void) -> some View {
        Button(title, action: action).buttonStyle(NotchButtonStyle(isProminent: isProminent))
    }
}

private struct TimerCard: View {
    let title: String
    let symbol: String
    let timer: BreakCoordinator.Status.Countdown
    let start: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))
                .frame(height: 16)
            HStack {
                Text(timer.isDue ? "Due" : timer.text)
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Spacer()
                Button("Start", action: start)
                    .buttonStyle(NotchButtonStyle(isProminent: true))
                    .accessibilityLabel("Start \(title.lowercased())")
            }
            if timer.isDue {
                Text("Waiting for a good moment").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                    .frame(height: 4)
            } else {
                ProgressLine(fraction: timer.fraction, width: 238).frame(height: 4)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.09), in: .rect(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}
