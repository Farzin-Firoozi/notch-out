import NotchOutCore
import SwiftUI

/// The settings page of the notch menu.
struct MenuSettingsView: View {
    private enum Tab: CaseIterable { case general, breaks, smartPause, stats, about }

    @Bindable var settings: AppSettings
    let stats: StatsRecorder
    let updates: UpdateChecker
    let chooseLanguage: () -> Void
    let chooseApp: () -> Void
    let openGitHub: () -> Void
    @State private var tab = Tab.general
    @Environment(\.strings) private var t

    var body: some View {
        VStack(spacing: 0) {
            Picker(t("Settings"), selection: $tab) {
                // AppKit draws segments from the left in every language.
                ForEach(t.language.isRightToLeft ? Tab.allCases.reversed() : Tab.allCases, id: \.self) { Text(title($0)).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            // In line with the cards of the form below.
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 14)
            Group {
                switch tab {
                case .general: GeneralSettings(values: $settings.values, chooseLanguage: chooseLanguage)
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
            .toggleStyle(MenuSwitchStyle())
            .frame(height: 420)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 12)
    }

    private func title(_ tab: Tab) -> String {
        switch tab {
        case .general: t("General")
        case .breaks: t("Breaks")
        case .smartPause: t("Smart Pause")
        case .stats: t("Stats")
        case .about: t("About")
        }
    }
}

struct GeneralSettings: View {
    @Binding var values: Preferences
    let chooseLanguage: () -> Void
    @State private var launchAtLogin = LaunchAtLogin()
    /// Without one, everything is a pill already.
    private let hasNotch = NSScreen.screens.contains { Display($0).notchSize != nil }
    @Environment(\.strings) private var t

    var body: some View {
        Form {
            Section {
                Toggle(t("Launch at login"), isOn: $launchAtLogin.isOn)
                if launchAtLogin.needsApproval {
                    LabeledContent(t("macOS needs your approval")) {
                        Button(t("Open Login Items…")) { launchAtLogin.openSystemSettings() }
                    }
                }
                if let error = launchAtLogin.error {
                    Text(error).foregroundStyle(.red)
                }
            }
            Section {
                Button(action: chooseLanguage) {
                    LabeledContent(t("Language")) {
                        HStack(spacing: 6) {
                            Text(verbatim: "\(t.language.flag) \(t.language.name)")
                            Image(systemName: "chevron.forward").imageScale(.small).accessibilityHidden(true)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            Section {
                Picker(t("Show on"), selection: $values.display) {
                    Text(t("Built-in display")).tag(DisplayPreference.builtIn)
                    Text(t("Main display")).tag(DisplayPreference.main)
                    Text(t("All displays")).tag(DisplayPreference.all)
                }
                if hasNotch {
                    Toggle(t("Show as a pill below the menu bar"), isOn: $values.showsAsPill)
                }
                Toggle(t("Show minutes left in the menu bar"), isOn: $values.showsTimeInMenuBar)
                if hasNotch {
                    Toggle(t("Open with a click on the notch"), isOn: $values.opensFromNotch)
                    if values.opensFromNotch {
                        Toggle(t("Haptic feedback"), isOn: $values.hapticFeedback)
                    }
                }
                Toggle(t("Sounds"), isOn: $values.sound)
            } footer: {
                Text(t("Sounds stay off during calls and in full screen.")).foregroundStyle(.secondary)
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
    @Environment(\.strings) private var t

    var body: some View {
        Section(t("Glow around the notch")) {
            PercentSlider(t("Strength"), $glow.strength, Glow.strengthRange, zero: t("Off"))
            Group {
                PercentSlider(t("Size"), $glow.size, Glow.sizeRange)
                LabeledContent(t("Color")) {
                    HStack(spacing: 8) {
                        ForEach(Glow.Color.allCases, id: \.self, content: swatch)
                    }
                }
            }
            .disabled(glow.strength == 0)
            if glow != Glow() {
                Button(t("Restore Default Glow")) { glow = Glow() }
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
        .help(t(color.rawValue.capitalized))
        .accessibilityLabel(t(color.rawValue.capitalized))
        .accessibilityAddTraits(glow.color == color ? .isSelected : [])
    }
}

private struct PercentSlider: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let zero: String?
    @Environment(\.strings) private var t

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
                Text(zero.flatMap { value == 0 ? $0 : nil } ?? t("{percent}%", ["percent": t.number(value)]))
                    .monospacedDigit()
                    .fixedSize()
                    .frame(minWidth: 42, alignment: .trailing)
            }
        }
    }
}

struct BreakSettings: View {
    @Binding var values: Preferences
    @Environment(\.strings) private var t

    var body: some View {
        Form {
            Section(t("Small break, for your eyes")) {
                AmountRow(t("Every"), $values.eyeMinutes, Preferences.eyeMinutesRange, step: 5, unit: .minutes)
                AmountRow(t("Lasts"), $values.eyeSeconds, Preferences.eyeSecondsRange, step: 5, unit: .seconds)
            }
            Section(t("Long break, to move around")) {
                AmountRow(t("Every"), $values.movementMinutes, Preferences.movementMinutesRange, step: 15, unit: .minutes)
                AmountRow(t("Lasts"), $values.movementDurationMinutes, Preferences.movementDurationRange, step: 1, unit: .minutes)
            }
            Section {
                Toggle(t("Show tips between breaks"), isOn: $values.microTips)
            }
            Section {
                AmountRow(t("Restart the small break timer after"), $values.eyeRestMinutes, Preferences.eyeRestRange, step: 1, unit: .minutes)
                AmountRow(t("Restart the long break timer after"), $values.movementRestMinutes, Preferences.movementRestRange, step: 1, unit: .minutes)
            } header: {
                Text(t("Time away from the Mac"))
            } footer: {
                Text(t("Being away already counts as a rest.")).foregroundStyle(.secondary)
            }
            Section {
                Button(t("Restore Defaults")) { restoreDefaults() }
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
    let unit: Unit
    @Environment(\.strings) private var t

    enum Unit { case minutes, seconds }

    init(_ title: String, _ value: Binding<Int>, _ range: ClosedRange<Int>, step: Int, unit: Unit) {
        self.title = title
        _value = value
        self.range = range
        self.step = step
        self.unit = unit
    }

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 8) {
                Text(amount).monospacedDigit()
                Stepper(title, value: $value, in: range, step: step).labelsHidden()
            }
        }
    }
    private var amount: String {
        switch unit {
        case .minutes: t("{minutes} min", ["minutes": t.number(value)])
        case .seconds: t("{seconds} sec", ["seconds": t.number(value)])
        }
    }
}
