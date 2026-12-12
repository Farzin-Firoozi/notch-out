import AppKit
import NotchOutCore
import SwiftUI

struct SmartPauseSettings: View {
    @Binding var values: Preferences
    let chooseApp: () -> Void
    @Environment(\.strings) private var t

    var body: some View {
        Form {
            Section {
                policy(t("While I'm typing"), $values.typing)
                policy(t("In full screen"), $values.fullscreen)
                policy(t("While the microphone is in use"), $values.microphone)
                policy(t("While a meeting app is in front"), $values.meetingApp)
            } header: {
                Text(t("Hold a break back"))
            } footer: {
                Text(t("Notch Out only checks whether the microphone is on. It never listens."))
                    .foregroundStyle(.secondary)
            }
            Section(t("Meeting apps")) {
                ForEach(values.meetingApps, id: \.self) { id in
                    LabeledContent {
                        Button(t("Remove")) { values.meetingApps.removeAll { $0 == id } }
                    } label: {
                        Text(Self.appName(id))
                    }
                }
                Button(t("Add App…"), action: chooseApp)
            }
            .disabled(values.meetingApp == .off)
            Section {
                Toggle(t("Count videos and calls as screen time"), isOn: $values.countsPassiveTime)
            } footer: {
                Text(t("Otherwise time without keyboard or mouse input counts as rest.")).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func policy(_ title: String, _ selection: Binding<HoldPolicy>) -> some View {
        Picker(title, selection: selection) {
            Text(t("Don't hold back")).tag(HoldPolicy.off)
            Text(t("Up to 10 minutes")).tag(HoldPolicy.upToTenMinutes)
            Text(t("As long as it lasts")).tag(HoldPolicy.always)
        }
    }

    private static func appName(_ id: String) -> String {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
            return url.deletingPathExtension().lastPathComponent
        }
        return knownNames[id] ?? id
    }

    /// For the defaults that are not installed.
    private static let knownNames = [
        "us.zoom.xos": "Zoom", "com.microsoft.teams2": "Microsoft Teams",
        "com.microsoft.teams": "Microsoft Teams (classic)", "com.apple.FaceTime": "FaceTime",
    ]
}
