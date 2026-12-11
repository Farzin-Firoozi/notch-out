import SwiftUI

@main
struct NotchOutApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Notch Out", systemImage: "eye") {
            #if DEBUG
            NotchPreviewMenu(preview: appDelegate.preview)
            Divider()
            #endif
            Button("Quit Notch Out") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
    }
}
