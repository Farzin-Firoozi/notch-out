import AppKit
import NotchOutCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let breaks: BreakCoordinator

    override init() {
        let tips: TipsProvider
        do {
            tips = TipsProvider(tips: try TipsProvider.bundledTips())
        } catch {
            fatalError("The bundled tips are missing or broken: \(error)")
        }
        #if DEBUG
        breaks = BreakCoordinator(
            settings: AppSettings(), stats: StatsRecorder(), tips: tips,
            notch: NotchController(displays: DebugOptions.displays), system: .live(), adjust: DebugOptions.adjust
        )
        #else
        breaks = BreakCoordinator(
            settings: AppSettings(), stats: StatsRecorder(), tips: tips, notch: NotchController(), system: .live()
        )
        #endif
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        breaks.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        breaks.stats.save()
    }
}
