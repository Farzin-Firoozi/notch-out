import AppKit
import NotchOutCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var breaks: BreakCoordinator?
    private var statusItem: StatusItemController?
    private var updates: UpdateChecker?
    private var notchClicks: NotchClickArea?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let tips: [Tip]
        do {
            tips = try TipsProvider.bundledTips()
        } catch {
            fatalError("The bundled tips are missing or broken: \(error)")
        }
        #if DEBUG
        let realDisplay = DebugOptions.display
        let adjust = DebugOptions.adjust
        #else
        let realDisplay: @MainActor (NSScreen) -> Display = { Display($0) }
        let adjust: @MainActor (inout SchedulerSettings) -> Void = { _ in }
        #endif

        let settings = AppSettings()
        let display: @MainActor (NSScreen) -> Display = { realDisplay($0).shown(asPill: settings.values.showsAsPill) }
        let notch = NotchController(displays: { NSScreen.screens.map(display) })
        let breaks = BreakCoordinator(
            settings: settings, stats: StatsRecorder(), tips: tips, notch: notch, system: .live(), adjust: adjust
        )
        let updates = UpdateChecker(settings: breaks.settings)
        let menu = MenuController(breaks: breaks, updates: updates)
        let statusItem = StatusItemController(breaks: breaks, menu: menu, display: display)
        let notchClicks = NotchClickArea(
            // The notch itself stays clickable, also when the menu opens as a pill below it.
            displays: { NSScreen.screens.map(realDisplay) },
            actions: .init(
                click: { [weak menu] in menu?.toggle(on: $0.shown(asPill: settings.values.showsAsPill)) }, isMenuOpen: { [weak menu] in menu?.model.isOpen ?? false },
                wantsTap: { [settings = breaks.settings] in settings.values.hapticFeedback }
            )
        )
        let updateNotchClicks: @MainActor () -> Void = { [weak notchClicks, weak breaks] in
            guard let breaks else { return }
            notchClicks?.isEnabled = breaks.settings.values.opensFromNotch && !breaks.isNotchOff
        }
        updateNotchClicks()
        settings.onChange { _ in updateNotchClicks() }
        breaks.onNotchOffChange = { _ in updateNotchClicks() }
        var isPill = settings.values.showsAsPill
        settings.onChange { [weak statusItem] values in
            guard values.showsAsPill != isPill else { return }
            isPill = values.showsAsPill
            notch.reconcile()
            // After the click on the switch, which is part of the menu being replaced.
            Task { statusItem?.refreshMenu() }
        }
        self.breaks = breaks
        self.statusItem = statusItem
        self.updates = updates
        self.notchClicks = notchClicks
        let isFirstLaunch = breaks.settings.shouldOfferLanguages()
        breaks.start()
        updates.start()
        if isFirstLaunch {
            breaks.settings.rememberLanguagesWereOffered()
            #if !DEBUG
            // Reminders only help while the app runs. macOS tells the user, and the settings can turn it off.
            // Not from the Downloads folder, where the app will not stay.
            if Bundle.main.bundleURL.deletingLastPathComponent().lastPathComponent == "Applications" {
                LaunchAtLogin().isOn = true
            }
            #endif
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
