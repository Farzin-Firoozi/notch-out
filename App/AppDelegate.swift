import AppKit
import NotchOutCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let notch: NotchController
    #if DEBUG
    let preview: NotchPreview
    #endif

    override init() {
        #if DEBUG
        // `--pill` shows the no-notch look on a notched Mac.
        let forcePill = CommandLine.arguments.contains("--pill")
        notch = NotchController(displays: {
            NSScreen.screens.map { screen in
                var display = Display(screen)
                if forcePill { display.notchSize = nil }
                return display
            }
        })
        preview = NotchPreview(controller: notch)
        #else
        notch = NotchController()
        #endif
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        notch.start()
        #if DEBUG
        if CommandLine.arguments.contains("--preview") { preview.nudge() }
        #endif
    }
}
