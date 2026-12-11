import SwiftUI

@main
struct NotchOutApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent(breaks: appDelegate.breaks)
        } label: {
            MenuBarLabel(breaks: appDelegate.breaks)
        }
        Settings {
            SettingsView(settings: appDelegate.breaks.settings, stats: appDelegate.breaks.stats)
        }
    }
}

private struct MenuBarLabel: View {
    let breaks: BreakCoordinator
    #if DEBUG
    @Environment(\.openSettings) private var openSettings
    #endif

    var body: some View {
        HStack {
            Image(systemName: breaks.icon.isPaused ? "eye.slash" : "eye")
                .accessibilityLabel("Notch Out")
            if let minutes = breaks.icon.minutesLeft {
                Text("\(minutes)m")
            }
        }
        #if DEBUG
        .task {
            guard CommandLine.arguments.contains("--settings") else { return }
            openSettings.inFront()
        }
        #endif
    }
}
