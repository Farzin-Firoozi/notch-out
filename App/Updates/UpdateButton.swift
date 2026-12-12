import AppKit
import SwiftUI

/// Leads to the new version the way this copy was installed: with Homebrew or from the website.
struct UpdateButton: View {
    private let usesHomebrew = UpdateChecker.isInstalledWithHomebrew
    @State private var isCopied = false

    var body: some View {
        if usesHomebrew {
            Button(isCopied ? "Copied, Paste in Terminal" : "Copy Homebrew Command") {
                NSPasteboard.general.clearContents()
                isCopied = NSPasteboard.general.setString(UpdateChecker.homebrewCommand, forType: .string)
            }
            .help(UpdateChecker.homebrewCommand)
        } else {
            Button("Download") { NSWorkspace.shared.open(UpdateChecker.downloadPage) }
        }
    }
}
