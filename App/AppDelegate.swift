import AppKit
import NotchOutCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var breaks: BreakCoordinator?
    private var statusItem: StatusItemController?
    private var updates: UpdateChecker?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let tips: [Tip]
        do {
            tips = try TipsProvider.bundledTips()
        } catch {
            fatalError("The bundled tips are missing or broken: \(error)")
        }
        #if DEBUG
        let display = DebugOptions.display
        let adjust = DebugOptions.adjust
        #else
        let display: @MainActor (NSScreen) -> Display = { Display($0) }
        let adjust: @MainActor (inout SchedulerSettings) -> Void = { _ in }
        #endif

        let breaks = BreakCoordinator(
            settings: AppSettings(), stats: StatsRecorder(), tips: tips,
            notch: NotchController(displays: { NSScreen.screens.map(display) }), system: .live(), adjust: adjust
        )
        let updates = UpdateChecker(settings: breaks.settings)
        let statusItem = StatusItemController(
            breaks: breaks, menu: MenuController(breaks: breaks, updates: updates), display: display
        )
        self.breaks = breaks
        self.statusItem = statusItem
        self.updates = updates
        let isFirstLaunch = breaks.settings.shouldOfferLanguages()
        breaks.start()
        updates.start()
        if isFirstLaunch {
            breaks.settings.rememberLanguagesWereOffered()
            statusItem.openMenu(page: .welcome)
        }

        #if DEBUG
        if DebugOptions.asksForStar { breaks.requestStar() }
        if let page = DebugOptions.startPage { statusItem.openMenu(page: page) }
        #endif
    }

    /// Opening the app again shows the menu, for when a crowded menu bar hides the icon.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        statusItem?.openMenu()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        breaks?.stats.save()
    }
}
