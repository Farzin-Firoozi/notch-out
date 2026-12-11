import SwiftUI

@main
struct NotchOutApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Notch Out", systemImage: "eye") {
            #if DEBUG
            MenuContent(breaks: appDelegate.breaks, debug: appDelegate.debug)
            #else
            MenuContent(breaks: appDelegate.breaks)
            #endif
        }
    }
}
