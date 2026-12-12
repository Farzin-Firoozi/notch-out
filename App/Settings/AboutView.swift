import NotchOutCore
import SwiftUI

struct AboutView: View {
    @Binding var checksForUpdates: Bool
    let updates: UpdateChecker
    let openGitHub: () -> Void
    @Environment(\.strings) private var t

    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96).accessibilityHidden(true)
            Text(verbatim: "Notch Out").appFont(17, .bold)
            Text(t("Look out for your eyes, with Notch Out."))
            Text(t("Version {version}", ["version": updates.current?.description ?? "?"])).foregroundStyle(.secondary)
            Button(action: openGitHub) {
                HStack(spacing: 5) {
                    Image(systemName: "star.fill").foregroundStyle(Color.star)
                    Text(t("Star on GitHub"))
                }
            }
            .padding(.top, 4)

            VStack(spacing: 10) {
                update.frame(height: 24)
                Toggle(t("Check for updates automatically"), isOn: $checksForUpdates)
                Text(t("Asks GitHub once a week. Sends nothing about you or your breaks."))
                    .appFont(12)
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
                Text(t("Version {version} is available", ["version": version.description]))
                UpdateButton()
            } else {
                switch updates.state {
                case .idle: EmptyView()
                case .checking: Text(t("Checking…")).foregroundStyle(.secondary)
                case .upToDate: Text(t("You have the latest version.")).foregroundStyle(.secondary)
                case .failed: Text(t("Could not check for updates.")).foregroundStyle(.secondary)
                }
                if updates.state != .checking {
                    Button(updates.state == .idle ? t("Check for Updates") : t("Check Again")) { Task { await updates.checkNow() } }
                }
            }
        }
    }
}
