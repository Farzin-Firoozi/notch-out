import NotchOutCore
import SwiftUI

struct MenuContent: View {
    @Bindable var breaks: BreakCoordinator
    #if DEBUG
    @Bindable var debug: DebugOptions
    #endif

    var body: some View {
        Text(breaks.status.title)
        switch breaks.status.mode {
        case .working:
            Button("Take a Break Now") { breaks.startBreak() }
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
            Button("Take a Break Now") { breaks.startBreak() }
            tipButton
        }
        Divider()
        Toggle("Sounds", isOn: $breaks.isSoundOn)
        Divider()
        #if DEBUG
        Section("Debug") {
            Text("Held back by: \(breaks.heldBackBy.isEmpty ? "nothing" : breaks.heldBackBy.map(\.rawValue).sorted().joined(separator: ", "))")
            Picker("Display", selection: $debug.preference) {
                ForEach(DisplayPreference.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
        }
        Divider()
        #endif
        Button("Quit Notch Out") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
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
