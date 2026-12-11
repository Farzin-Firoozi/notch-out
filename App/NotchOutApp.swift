import SwiftUI

@main
struct NotchOutApp: App {
    var body: some Scene {
        MenuBarExtra("Notch Out", systemImage: "eye") {
            Button("Quit Notch Out") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
    }
}
