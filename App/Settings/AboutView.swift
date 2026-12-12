import SwiftUI

struct AboutView: View {
    @Binding var checksForUpdates: Bool
    let updates: UpdateChecker

    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96).accessibilityHidden(true)
            Text("Notch Out").font(.title2.bold())
            Text("Look out for your eyes, with Notch Out.")
            Text("Version \(updates.current?.description ?? "?")").foregroundStyle(.secondary)
            Link("GitHub", destination: URL(string: "https://github.com/Farzin-Firoozi/notch-out")!)

            VStack(spacing: 10) {
                update.frame(height: 24)
                Toggle("Check for updates automatically", isOn: $checksForUpdates)
                Text("Asks GitHub once a week. Sends nothing about you or your breaks.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 20)
        }
        .padding(.top, 24)
        .frame(maxWidth: .infinity)
    }

    private var update: some View {
        HStack(spacing: 10) {
            if let version = updates.available {
                Text("Version \(version.description) is available.")
                UpdateButton()
            } else {
                switch updates.state {
                case .idle: EmptyView()
                case .checking: Text("Checking…").foregroundStyle(.secondary)
                case .upToDate: Text("You have the latest version.").foregroundStyle(.secondary)
                case .failed: Text("Could not reach GitHub.").foregroundStyle(.secondary)
                }
                if updates.state != .checking {
                    Button(updates.state == .idle ? "Check for Updates" : "Check Again") { Task { await updates.checkNow() } }
                }
            }
        }
    }
}
