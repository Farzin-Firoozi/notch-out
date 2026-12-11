import AppKit
import NotchOutCore
import SwiftUI
import UniformTypeIdentifiers

struct SmartPauseSettings: View {
    @Binding var values: Preferences

    var body: some View {
        Form {
            Section {
                policy("While I'm typing", $values.typing)
                policy("In full screen", $values.fullscreen)
                policy("While the microphone is in use", $values.microphone)
                policy("While a meeting app is in front", $values.meetingApp)
            } header: {
                Text("Hold a break back")
            } footer: {
                Text("Notch Out only checks whether the microphone is on. It never listens.")
                    .foregroundStyle(.secondary)
            }
            Section("Meeting apps") {
                ForEach(values.meetingApps, id: \.self) { id in
                    LabeledContent {
                        Button("Remove") { values.meetingApps.removeAll { $0 == id } }
                    } label: {
                        Text(Self.appName(id))
                    }
                }
                Button("Add App…", action: addApp)
            }
            .disabled(values.meetingApp == .off)
            Section {
                Toggle("Count videos and calls as screen time", isOn: $values.countsPassiveTime)
            } footer: {
                Text("Otherwise time without keyboard or mouse input counts as rest.").foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func policy(_ title: String, _ selection: Binding<HoldPolicy>) -> some View {
        Picker(title, selection: selection) {
            Text("Don't hold back").tag(HoldPolicy.off)
            Text("Up to 10 minutes").tag(HoldPolicy.upToTenMinutes)
            Text("As long as it lasts").tag(HoldPolicy.always)
        }
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL.applicationDirectory
        panel.prompt = "Add"
        guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier,
              !values.meetingApps.contains(id) else { return }
        values.meetingApps.append(id)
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
