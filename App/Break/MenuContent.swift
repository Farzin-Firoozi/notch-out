import NotchOutCore
import SwiftUI

struct MenuContent: View {
    let breaks: BreakCoordinator
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        if let title = breaks.status.title {
            Text(title)
        } else {
            Text(breaks.status.smallBreak)
            Text(breaks.status.longBreak)
        }
        switch breaks.status.mode {
        case .working:
            breakButtons
            tipButton
            pauseMenu
        case .nudge:
            Button("Start Break") { breaks.startBreak() }
            Button("Snooze 5 Minutes") { breaks.snooze(minutes: 5) }
            Button("Snooze 15 Minutes") { breaks.snooze(minutes: 15) }
            Button("Skip This One") { breaks.skip() }
        case .onBreak:
            Button("End Break Early") { breaks.skip() }
        case .paused:
            Button("Resume") { breaks.resume() }
            breakButtons
            tipButton
        }
        Divider()
        Text("Today: \(taken), \(breaks.stats.today.skipped) skipped")
        Divider()
        Toggle("Sounds", isOn: Bindable(breaks.settings).values.sound)
        Button("Settings…") { openSettings.inFront() }
            .keyboardShortcut(",")
        Divider()
        #if DEBUG
        Section("Debug") {
            Text("Held back by: \(breaks.heldBackBy.isEmpty ? "nothing" : breaks.heldBackBy.map(\.rawValue).sorted().joined(separator: ", "))")
        }
        Divider()
        #endif
        Button("Quit Notch Out") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    @ViewBuilder private var breakButtons: some View {
        Button("Take a Small Break") { breaks.startBreak(.eye) }
        Button("Take a Long Break") { breaks.startBreak(.movement) }
    }

    private var taken: String {
        let count = breaks.stats.today.completed
        return count == 1 ? "1 break taken" : "\(count) breaks taken"
    }

    private var tipButton: some View {
        Button("Show a Tip") { breaks.showTip() }
    }

    private var pauseMenu: some View {
        Menu("Pause") {
            Button("For 30 Minutes") { breaks.pause(for: 30 * 60) }
            Button("For 1 Hour") { breaks.pause(for: 60 * 60) }
            Button("Until Tomorrow") { breaks.pauseUntilTomorrow() }
        }
    }
}

extension OpenSettingsAction {
    /// A menu bar app is not active by itself, so its window would open behind the others.
    @MainActor
    func inFront() {
        NSApp.activate()
        self()
        // The window exists only after SwiftUI has handled the request.
        DispatchQueue.main.async {
            let window = NSApp.windows.first { $0.identifier?.rawValue.contains("Settings") == true }
            window?.makeKeyAndOrderFront(nil)
            window?.orderFrontRegardless()
        }
    }
}
