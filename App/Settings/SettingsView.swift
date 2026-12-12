import NotchOutCore
import SwiftUI

/// The settings page of the notch menu.
struct MenuSettingsView: View {
    private enum Tab: String, CaseIterable {
        case general = "General", breaks = "Breaks", smartPause = "Smart Pause", stats = "Stats", about = "About"
    }

    @Bindable var settings: AppSettings
    let stats: StatsRecorder
    let updates: UpdateChecker
    let chooseApp: () -> Void
    let openGitHub: () -> Void
    @State private var tab = Tab.general

    var body: some View {
        VStack(spacing: 0) {
            Picker("Section", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            // In line with the cards of the form below.
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 14)
            Group {
                switch tab {
                case .general: GeneralSettings(values: $settings.values)
                case .breaks: BreakSettings(values: $settings.values)
                case .smartPause: SmartPauseSettings(values: $settings.values, chooseApp: chooseApp)
                case .stats: StatsView(stats: stats)
                case .about:
                    AboutView(
                        checksForUpdates: $settings.values.checksForUpdates, updates: updates, openGitHub: openGitHub
                    )
                }
            }
            .scrollContentBackground(.hidden)
            .frame(height: 420)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 12)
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
            GlowSettings(glow: $values.glow)
        }
        .formStyle(.grouped)
        .onAppear { launchAtLogin.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            launchAtLogin.refresh()
        }
    }
}

private struct GlowSettings: View {
    @Binding var glow: Glow

    var body: some View {
        Section("Glow around the notch") {
            PercentSlider("Strength", $glow.strength, Glow.strengthRange, zero: "Off")
            Group {
                PercentSlider("Size", $glow.size, Glow.sizeRange)
                LabeledContent("Color") {
                    HStack(spacing: 8) {
                        ForEach(Glow.Color.allCases, id: \.self, content: swatch)
                    }
                }
            }
            .disabled(glow.strength == 0)
            if glow != Glow() {
                Button("Restore Default Glow") { glow = Glow() }
            }
        }
    }

    private func swatch(_ color: Glow.Color) -> some View {
        Button { glow.color = color } label: {
            Circle()
                .fill(color.swiftUI)
                .frame(width: 16, height: 16)
                .padding(3)
                .overlay { Circle().strokeBorder(.white, lineWidth: glow.color == color ? 1.5 : 0) }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .help(color.rawValue.capitalized)
        .accessibilityLabel(color.rawValue.capitalized)
        .accessibilityAddTraits(glow.color == color ? .isSelected : [])
    }
}

private struct PercentSlider: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let zero: String?

    init(_ title: String, _ value: Binding<Int>, _ range: ClosedRange<Int>, zero: String? = nil) {
        self.title = title
        _value = value
        self.range = range
        self.zero = zero
    }

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 10) {
                Slider(
                    value: Binding(get: { Double(value) }, set: { value = Int($0.rounded()) }),
                    in: Double(range.lowerBound)...Double(range.upperBound)
                ) { Text(title) }
                .labelsHidden()
                .frame(width: 180)
                Text(value == 0 ? zero ?? "0%" : "\(value)%")
                    .monospacedDigit()
                    .frame(width: 42, alignment: .trailing)
            }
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
