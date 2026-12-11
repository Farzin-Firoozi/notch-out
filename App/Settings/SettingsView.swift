import NotchOutCore
import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings
    let stats: StatsRecorder

    var body: some View {
        TabView {
            GeneralSettings(values: $settings.values)
                .tabItem { Label("General", systemImage: "gearshape") }
            BreakSettings(values: $settings.values)
                .tabItem { Label("Breaks", systemImage: "eye") }
            SmartPauseSettings(values: $settings.values)
                .tabItem { Label("Smart Pause", systemImage: "moon") }
            StatsView(stats: stats)
                .tabItem { Label("Stats", systemImage: "chart.bar") }
            AboutView()
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct GeneralSettings: View {
    @Binding var values: Preferences
    @State private var launchAtLogin = LaunchAtLogin()

    var body: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: $launchAtLogin.isOn)
                if launchAtLogin.needsApproval {
                    LabeledContent("macOS needs your approval") {
                        Button("Open Login Items…") { launchAtLogin.openSystemSettings() }
                    }
                }
                if let error = launchAtLogin.error {
                    Text(error).foregroundStyle(.red)
                }
            }
            Section {
                Picker("Show on", selection: $values.display) {
                    Text("Built-in display").tag(DisplayPreference.builtIn)
                    Text("Main display").tag(DisplayPreference.main)
                    Text("All displays").tag(DisplayPreference.all)
                }
                Toggle("Show minutes left in the menu bar", isOn: $values.showsTimeInMenuBar)
                Toggle("Sounds", isOn: $values.sound)
            } footer: {
                Text("Sounds stay off during calls and in full screen.").foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear { launchAtLogin.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            launchAtLogin.refresh()
        }
    }
}

struct BreakSettings: View {
    @Binding var values: Preferences

    var body: some View {
        Form {
            Section("Small break, for your eyes") {
                AmountRow("Every", $values.eyeMinutes, Preferences.eyeMinutesRange, step: 5, unit: "min")
                AmountRow("Lasts", $values.eyeSeconds, Preferences.eyeSecondsRange, step: 5, unit: "sec")
            }
            Section("Long break, to move around") {
                AmountRow("Every", $values.movementMinutes, Preferences.movementMinutesRange, step: 15, unit: "min")
                AmountRow("Lasts", $values.movementDurationMinutes, Preferences.movementDurationRange, step: 1, unit: "min")
            }
            Section {
                Toggle("Show tips between breaks", isOn: $values.microTips)
            }
            Section {
                AmountRow("Restart the small break timer after", $values.eyeRestMinutes, Preferences.eyeRestRange, step: 1, unit: "min")
                AmountRow("Restart the long break timer after", $values.movementRestMinutes, Preferences.movementRestRange, step: 1, unit: "min")
            } header: {
                Text("Time away from the Mac")
            } footer: {
                Text("Being away already counts as a rest.").foregroundStyle(.secondary)
            }
            Section {
                Button("Restore Defaults") { restoreDefaults() }
            }
        }
        .formStyle(.grouped)
    }

    private func restoreDefaults() {
        let defaults = Preferences()
        var new = values
        new.eyeMinutes = defaults.eyeMinutes
        new.eyeSeconds = defaults.eyeSeconds
        new.movementMinutes = defaults.movementMinutes
        new.movementDurationMinutes = defaults.movementDurationMinutes
        new.microTips = defaults.microTips
        new.eyeRestMinutes = defaults.eyeRestMinutes
        new.movementRestMinutes = defaults.movementRestMinutes
        values = new
    }
}

private struct AmountRow: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int
    let unit: String

    init(_ title: String, _ value: Binding<Int>, _ range: ClosedRange<Int>, step: Int, unit: String) {
        self.title = title
        _value = value
        self.range = range
        self.step = step
        self.unit = unit
    }

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 8) {
                Text("\(value) \(unit)").monospacedDigit()
                Stepper(title, value: $value, in: range, step: step).labelsHidden()
            }
        }
    }
}
