import NotchOutCore
import SwiftUI

struct MenuHomeView: View {
    let breaks: BreakCoordinator
    let updates: UpdateChecker
    let close: () -> Void
    var hasNotch = NSScreen.screens.contains { Display($0).notchSize != nil }
    @Environment(\.strings) private var t

    var body: some View {
        VStack(spacing: 10) {
            switch breaks.status.mode {
            case .paused: banner(t("Paused, resumes in {time}", ["time": breaks.status.resumesIn ?? ""]))
            case .nudge: banner(t("Time for a break"))
            case .onBreak: banner(t("On a break"))
            case .working:
                HStack(spacing: 10) {
                    TimerCard(title: t("Small break"), symbol: "eye", timer: breaks.status.small) { take(.eye) }
                    TimerCard(title: t("Long break"), symbol: "figure.walk", timer: breaks.status.long) { take(.movement) }
                }
            }
            TimerRow(
                minutes: Bindable(breaks.settings).values.timerMinutes, timer: breaks.status.timer,
                start: { breaks.startTimer(minutes: breaks.settings.values.timerMinutes) }, cancel: breaks.cancelTimer, close: close
            )
            if hasNotch, breaks.settings.values.opensFromNotch { notchRow }
            footer
            if let version = updates.available {
                HStack(spacing: 6) {
                    Text(t("Version {version} is available", ["version": version.description])).appFont(11.5).foregroundStyle(.white.opacity(0.6))
                    Spacer()
                    UpdateButton().buttonStyle(NotchButtonStyle(isProminent: false))
                }
            }
            #if DEBUG
            if !breaks.heldBackBy.isEmpty {
                Text("Debug, held back by: \(breaks.heldBackBy.map(\.rawValue).sorted().joined(separator: ", "))")
                    .appFont(11)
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
            Text(title).appFont(14, .semibold).monospacedDigit()
            Spacer()
            switch breaks.status.mode {
            case .nudge:
                button(t("Start"), isProminent: true) { breaks.startBreak(); close() }
                button(t("Snooze 5 min")) { breaks.snooze(minutes: 5) }
                button(t("15 min")) { breaks.snooze(minutes: 15) }.accessibilityLabel(t("Snooze 15 minutes"))
                button(t("Skip")) { breaks.skip() }
            case .onBreak:
                button(t("End Early")) { breaks.skip() }
            case .paused:
                button(t("Resume"), isProminent: true) { breaks.resume() }
            case .working:
                EmptyView()
            }
        }
        .padding(14)
        .background(.white.opacity(0.09), in: .rect(cornerRadius: 14, style: .continuous))
    }

    /// Keeps the notch out of the way for a while, as in a game with buttons at the top of the screen.
    private var notchRow: some View {
        HStack(spacing: 6) {
            let returnsIn = breaks.status.notchReturnsIn
            let title = returnsIn.map { t("Notch is off, back in {time}", ["time": $0]) } ?? t("Turn off the notch")
            Label(title, systemImage: "cursorarrow.slash")
                .appFont(12, .medium)
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
            if returnsIn != nil {
                button(t("Turn On"), isProminent: true) { breaks.turnOnNotch() }
            } else {
                button(t("30 min")) { breaks.turnOffNotch(for: 30 * 60) }.accessibilityLabel("\(title): \(t("30 min"))")
                button(t("1 hour")) { breaks.turnOffNotch(for: 60 * 60) }.accessibilityLabel("\(title): \(t("1 hour"))")
                button(t("Tomorrow")) { breaks.turnOffNotchUntilTomorrow() }.accessibilityLabel("\(title): \(t("Tomorrow"))")
            }
        }
        .frame(height: 22)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.white.opacity(0.09), in: .rect(cornerRadius: 14, style: .continuous))
    }

    private var footer: some View {
        HStack(spacing: 6) {
            if breaks.status.mode == .working || breaks.status.mode == .paused {
                button(t("Show a Tip")) { breaks.showTip(); close() }
            }
            if breaks.status.mode == .working {
                Text(t("Pause")).appFont(11.5).foregroundStyle(.white.opacity(0.6)).padding(.leading, 6)
                button(t("30 min")) { breaks.pause(for: 30 * 60) }.accessibilityLabel(t("Pause for 30 minutes"))
                button(t("1 hour")) { breaks.pause(for: 60 * 60) }.accessibilityLabel(t("Pause for 1 hour"))
                button(t("Tomorrow")) { breaks.pauseUntilTomorrow() }.accessibilityLabel(t("Pause until tomorrow"))
            }
            Spacer()
            Text(t("{taken} taken, {skipped} skipped", [
                "taken": t.number(breaks.stats.today.completed), "skipped": t.number(breaks.stats.today.skipped),
            ]))
                .help(t("Breaks today"))
                .appFont(11.5)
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
    @Environment(\.strings) private var t

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .appFont(12, .medium)
                .foregroundStyle(.white.opacity(0.7))
                .frame(height: 16)
            HStack {
                Text(timer.isDue ? t("Due") : timer.text)
                    .appFont(24, .semibold, design: .rounded)
                    .monospacedDigit()
                Spacer()
                Button(t("Start"), action: start)
                    .buttonStyle(NotchButtonStyle(isProminent: true))
                    .accessibilityLabel("\(title): \(t("Start"))")
            }
            if timer.isDue {
                Text(t("Waiting for a good moment")).appFont(11).foregroundStyle(.white.opacity(0.6))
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

/// A timer for anything: set the minutes, start it, and it counts down here.
private struct TimerRow: View {
    @Binding var minutes: Int
    let timer: BreakCoordinator.Status.Countdown?
    let start: () -> Void
    let cancel: () -> Void
    let close: () -> Void
    @State private var text = ""
    @FocusState private var isTyping: Bool
    @Environment(\.strings) private var t

    var body: some View {
        HStack(spacing: 8) {
            Label(t("Timer"), systemImage: "timer")
                .appFont(12, .medium)
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
            if let timer {
                ProgressLine(fraction: timer.fraction, width: 120)
                Text(timer.text).appFont(14, .semibold, design: .rounded).monospacedDigit()
                Button(t("Cancel"), action: cancel).buttonStyle(NotchButtonStyle(isProminent: false))
            } else {
                TextField(t("Timer"), text: $text)
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.center)
                    .appFont(13, .semibold)
                    .monospacedDigit()
                    .frame(width: 40, height: 21)
                    .background(.white.opacity(isTyping ? 0.2 : 0.1), in: .rect(cornerRadius: 6))
                    .focused($isTyping)
                    .onSubmit { begin() }
                    .onExitCommand(perform: close)
                    .onChange(of: isTyping) { if !isTyping { commit() } }
                Text(unit).appFont(12).foregroundStyle(.white.opacity(0.7))
                Stepper(t("Timer"), onIncrement: { step(5) }, onDecrement: { step(-5) }).labelsHidden()
                Button(t("Start"), action: begin)
                    .buttonStyle(NotchButtonStyle(isProminent: true))
                    .accessibilityLabel("\(t("Timer")): \(t("Start"))")
            }
        }
        .frame(height: 22)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.white.opacity(0.09), in: .rect(cornerRadius: 14, style: .continuous))
        .onAppear { text = t.number(minutes) }
        .onChange(of: minutes) { text = t.number(minutes) }
    }

    private var unit: String { t("{minutes} min", ["minutes": ""]).trimmingCharacters(in: .whitespaces) }

    /// Takes over what was typed, or puts the last number back.
    private func commit() {
        if let typed = OneOffTimer.minutes(from: text) { minutes = typed }
        text = t.number(minutes)
    }

    /// From what is in the field now, also while it is still being typed.
    private func step(_ change: Int) {
        commit()
        let range = Preferences.timerMinutesRange
        minutes = min(max(minutes + change, range.lowerBound), range.upperBound)
    }

    private func begin() {
        commit()
        start()
    }
}
