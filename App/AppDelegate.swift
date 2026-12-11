import AppKit
import NotchOutCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let breaks: BreakCoordinator
    #if DEBUG
    let debug: DebugOptions
    #endif

    override init() {
        var settings = SchedulerSettings()
        #if DEBUG
        DebugOptions.adjust(&settings)
        let notch = NotchController(displays: DebugOptions.displays)
        debug = DebugOptions(notch: notch)
        #else
        let notch = NotchController()
        #endif

        let tips: [Tip]
        do {
            tips = try TipsProvider.bundledTips()
        } catch {
            fatalError("The bundled tips are missing or broken: \(error)")
        }
        breaks = BreakCoordinator(
            scheduler: BreakScheduler(settings: settings, tips: TipsProvider(tips: tips)), notch: notch, system: .live()
        )
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        breaks.start()
    }
}
