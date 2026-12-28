import AppKit
import NotchOutCore
import SwiftUI
import Testing

@MainActor
@Suite(.serialized) struct MenuControllerTests {
    private static let laptop = Display(
        id: 1, frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        notchSize: CGSize(width: 185, height: 32), menuBarHeight: 33, isBuiltIn: true
    )
    private let file = FileManager.default.temporaryDirectory.appending(path: "NotchOutMenu-\(UUID()).json")

    private func make(_ language: Language = .english) throws -> (BreakCoordinator, NotchController, MenuController) {
        let defaults = UserDefaults(suiteName: "NotchOutMenuTests")!
        defaults.removePersistentDomain(forName: "NotchOutMenuTests")
        let notch = NotchController(displays: { [Self.laptop] }, reduceMotion: { false })
        let settings = AppSettings(defaults: defaults)
        settings.values.language = language
        let breaks = BreakCoordinator(
            settings: settings, stats: StatsRecorder(file: file),
            tips: try TipsProvider.bundledTips(), notch: notch,
            system: .init(now: { 1000 }, activity: { Activity() }, interruptions: { _, _ in [] }, play: { _ in }, open: { _ in })
        )
        let updates = UpdateChecker(settings: breaks.settings, defaults: defaults, latestTag: { throw URLError(.notConnectedToInternet) })
        let menu = MenuController(breaks: breaks, updates: updates)
        menu.isAppActive = { false }
        return (breaks, notch, menu)
    }

    private func waitForClose(_ menu: MenuController) async throws {
        let start = ContinuousClock.now
        while menu.panel != nil, ContinuousClock.now - start < .seconds(5) { try await Task.sleep(for: .milliseconds(20)) }
        #expect(menu.panel == nil)
    }

    @Test func togglesAndClosesWithEscape() async throws {
        let (_, _, menu) = try make()
        menu.toggle(on: Self.laptop)
        #expect(menu.model.isOpen)
        #expect(menu.panel?.isVisible == true)
        menu.toggle(on: Self.laptop)
        #expect(!menu.model.isOpen)
        try await waitForClose(menu)

        menu.open(on: Self.laptop)
        menu.panel?.cancelOperation(nil)
        #expect(!menu.model.isOpen)
        try await waitForClose(menu)
    }

    @Test func theNotchRowIsHiddenEveryTimeTheMenuOpens() async throws {
        let (_, _, menu) = try make()
        menu.open(on: Self.laptop)
        #expect(!menu.model.showsNotchRow)
        menu.model.toggleNotchRow()
        #expect(menu.model.showsNotchRow)
        menu.open(on: Self.laptop)
        #expect(!menu.model.showsNotchRow)
        menu.close()
        try await waitForClose(menu)
    }

    @Test func onlyAClickOnTheMinutesTakesTheKeyboard() async throws {
        let (breaks, _, menu) = try make()
        menu.open(on: Self.laptop)
        try await Task.sleep(for: .milliseconds(700))
        let panel = try #require(menu.panel)
        #expect(!panel.isKeyWindow)
        #expect(!(panel.firstResponder is NSText))

        let field = try #require(panel.contentView.flatMap(Self.findField))
        let spot = field.convert(CGPoint(x: field.bounds.midX, y: field.bounds.midY), to: nil)
        try Self.click(spot, in: panel)
        #expect(panel.isKeyWindow)
        let editor = try #require(panel.firstResponder as? NSTextView)
        editor.selectAll(nil)
        editor.insertText("7", replacementRange: editor.selectedRange())
        editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        try await Task.sleep(for: .milliseconds(200))
        #expect(breaks.settings.values.timerMinutes == 7)
        #expect(breaks.status.timer?.text == "07:00")
        menu.close()
        try await waitForClose(menu)
    }

    @Test func escapeClosesWhileTyping() async throws {
        let (_, _, menu) = try make()
        menu.open(on: Self.laptop)
        try await Task.sleep(for: .milliseconds(700))
        let panel = try #require(menu.panel)
        let field = try #require(panel.contentView.flatMap(Self.findField))
        try Self.click(field.convert(CGPoint(x: field.bounds.midX, y: field.bounds.midY), to: nil), in: panel)
        try #require(panel.firstResponder as? NSText).doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        try await waitForClose(menu)
    }

    private static func click(_ spot: CGPoint, in window: NSWindow) throws {
        func event(_ type: NSEvent.EventType) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(
                with: type, location: spot, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ))
        }
        // Waiting in the queue for controls that follow the mouse until it is let go.
        NSApp.postEvent(try event(.leftMouseUp), atStart: false)
        window.sendEvent(try event(.leftMouseDown))
        if let up = NSApp.nextEvent(matching: .leftMouseUp, until: nil, inMode: .default, dequeue: true) { window.sendEvent(up) }
    }

    @Test func switchingToAnotherAppClosesIt() async throws {
        let (_, _, menu) = try make()
        menu.open(on: Self.laptop)
        menu.appActivated(NSWorkspace.shared.frontmostApplication?.processIdentifier)
        menu.appActivated(ProcessInfo.processInfo.processIdentifier)
        #expect(menu.model.isOpen)
        menu.appActivated(-1)
        #expect(!menu.model.isOpen)
        try await waitForClose(menu)
    }

    @Test func losingTheKeyboardClosesItAndTheSameClickDoesNotReopenIt() async throws {
        let (_, _, menu) = try make()
        menu.open(on: Self.laptop)
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: menu.panel)
        #expect(!menu.model.isOpen)
        menu.toggle(on: Self.laptop)
        #expect(!menu.model.isOpen)
        try await waitForClose(menu)
        menu.toggle(on: Self.laptop)
        #expect(menu.model.isOpen)
        menu.close()
        try await waitForClose(menu)
    }

    @Test func reopeningWhileClosingKeepsItOpen() async throws {
        let (_, _, menu) = try make()
        menu.open(on: Self.laptop)
        menu.close()
        menu.open(on: Self.laptop, page: .settings)
        try await Task.sleep(for: .milliseconds(700))
        #expect(menu.panel?.isVisible == true)
        #expect(menu.model.page == .settings)
        menu.close()
        try await waitForClose(menu)
    }

    @Test func theLineWaitsForTheMenuToClose() async throws {
        let (breaks, notch, menu) = try make()
        menu.open(on: Self.laptop)
        breaks.startBreak(.eye)
        #expect(!notch.model.isOpen)
        menu.close()
        #expect(notch.model.isOpen)
        breaks.skip()
        #expect(!notch.model.isOpen)
        try await waitForClose(menu)
    }

    @Test(arguments: Language.allCases) func settingsTabsFitInsideTheMenu(_ language: Language) async throws {
        let (_, _, menu) = try make(language)
        menu.open(on: Self.laptop, page: .settings)
        try await Task.sleep(for: .milliseconds(700))
        let panel = try #require(menu.panel)
        let tabs = try #require(panel.contentView.flatMap(Self.findTabs))
        let frame = tabs.convert(tabs.bounds, to: nil)
        #expect(tabs.fittingSize.width <= frame.width, "\(language.rawValue)")
        let edge = (panel.frame.width - MenuPanel.contentWidth) / 2
        #expect(frame.minX >= edge + 30)
        #expect(frame.maxX <= panel.frame.width - edge - 30)
        menu.close()
        try await waitForClose(menu)
    }

    @Test(arguments: Language.allCases) func languagePillsFitInsideTheMenu(_ language: Language) {
        #expect(MenuLanguagesView.rows.flatMap(\.self) == Language.allCases)
        let view = NSHostingView(rootView: MenuLanguagesView(selected: language) { _ in }.localized(Strings(language)).fixedSize())
        // The page has the width of the menu minus its padding.
        #expect(view.fittingSize.width <= MenuPanel.contentWidth - 40, "\(language.rawValue)")
    }

    @Test func theWelcomePageWaitsForAnAnswer() async throws {
        let (_, _, menu) = try make()
        menu.open(on: Self.laptop, page: .welcome)
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: menu.panel)
        #expect(menu.model.isOpen)
        menu.model.go(to: .home)
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: menu.panel)
        #expect(!menu.model.isOpen)
        try await waitForClose(menu)

        menu.open(on: Self.laptop, page: .welcome)
        menu.panel?.cancelOperation(nil)
        #expect(!menu.model.isOpen)
        try await waitForClose(menu)
    }

    @Test func theWelcomePageFollowsTheDisplays() async throws {
        let (_, _, menu) = try make()
        var reopened: [MenuPage] = []
        menu.reopen = { reopened.append($0) }
        menu.open(on: Self.laptop, page: .welcome)
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        #expect(reopened == [.welcome])
        menu.open(on: Self.laptop)
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        #expect(reopened == [.welcome])
        #expect(!menu.model.isOpen)
        try await waitForClose(menu)
    }

    @Test func openingTheAppAgainKeepsTheWelcomePage() async throws {
        let (breaks, _, menu) = try make()
        let statusItem = StatusItemController(breaks: breaks, menu: menu, display: { _ in Self.laptop })
        statusItem.openMenu(page: .welcome)
        statusItem.openMenu()
        #expect(menu.model.page == .welcome)
        menu.close()
        try await waitForClose(menu)
        statusItem.openMenu()
        #expect(menu.model.page == .home)
        menu.close()
        try await waitForClose(menu)
    }

    @Test func theMenuTakesTheKeyboardOfItsOwnApp() async throws {
        let (_, _, menu) = try make()
        menu.isAppActive = { true }
        menu.open(on: Self.laptop)
        #expect(menu.panel?.isKeyWindow == true)
        menu.close()
        try await waitForClose(menu)
    }

    @Test func theOpenMenuTurnsIntoAPill() async throws {
        @MainActor final class Look { var isPill = false }
        let look = Look()
        let (breaks, _, menu) = try make()
        let statusItem = StatusItemController(breaks: breaks, menu: menu, display: { screen in
            var display = Self.laptop
            display.id = Display(screen).id
            return display.shown(asPill: look.isPill)
        })
        statusItem.refreshMenu()
        #expect(!menu.model.isOpen)
        statusItem.openMenu(page: .settings)
        let height = try #require(menu.panel?.frame.height)
        look.isPill = true
        statusItem.refreshMenu()
        #expect(menu.model.isOpen)
        #expect(menu.model.page == .settings)
        // The pill starts below the menu bar, with a gap.
        #expect(menu.panel?.frame.height == height + 1 + NotchLayout.pillGap)
        menu.close()
        try await waitForClose(menu)
    }

    @Test(arguments: ["nextUpdateCheck", "eyeMinutes", nil]) func offersLanguagesOnlyToNewUsers(leftBehind key: String?) throws {
        let defaults = UserDefaults(suiteName: "NotchOutMenuTests")!
        defaults.removePersistentDomain(forName: "NotchOutMenuTests")
        if let key { defaults.set(1, forKey: key) }
        let settings = AppSettings(defaults: defaults)
        #expect(settings.shouldOfferLanguages(statsFile: file) == (key == nil))
        // Version 1.0 with its settings untouched left only its stats.
        try Data().write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(!settings.shouldOfferLanguages(statsFile: file))
        try FileManager.default.removeItem(at: file)
        settings.rememberLanguagesWereOffered()
        #expect(!AppSettings(defaults: defaults).shouldOfferLanguages(statsFile: file))
    }

    @Test func theNotchIsClickableOnlyWhereThereIsOneAndWhenWanted() throws {
        var plain = Self.laptop
        plain.notchSize = nil
        var clicked: [Display] = []
        let area = NotchClickArea(displays: { [Self.laptop, plain] }, actions: .init(click: { clicked.append($0) }))
        #expect(area.panels.isEmpty)
        area.isEnabled = true
        let panel = try #require(area.panels.first)
        #expect(area.panels.count == 1)
        #expect(panel.frame == CGRect(x: 664, y: 950, width: 185, height: 32))
        #expect(!panel.canBecomeKey)
        // Boring Notch lies at 27, and the notch has to close the menu too.
        #expect(panel.level.rawValue == 28)
        #expect(NSWindow.Level.notchMenu < panel.level)
        let event = try #require(NSEvent.mouseEvent(
            with: .leftMouseDown, location: CGPoint(x: 90, y: 16), modifierFlags: [], timestamp: 0,
            windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
        panel.sendEvent(event)
        #expect(clicked == [Self.laptop])
        area.isEnabled = false
        #expect(area.panels.isEmpty)
    }

    @Test func hoveringTapsOnceAndNotWhileTheMenuIsOpen() throws {
        @MainActor final class Log { var taps = 0, isMenuOpen = false, wantsTap = true }
        let log = Log()
        let area = NotchClickArea(
            displays: { [Self.laptop] }, actions: .init(
                click: { _ in }, isMenuOpen: { log.isMenuOpen }, wantsTap: { log.wantsTap }, tap: { log.taps += 1 }
            )
        )
        area.isEnabled = true
        defer { area.isEnabled = false }
        let view = try #require(area.panels.first?.contentView), hover = try #require(area.hovers.first)
        #expect(view.trackingAreas.count == 1)
        let event = NSEvent()
        view.mouseEntered(with: event)
        view.mouseEntered(with: event)
        #expect(hover.isOver)
        #expect(log.taps == 1)
        view.mouseExited(with: event)
        #expect(!hover.isOver)
        log.wantsTap = false
        view.mouseEntered(with: event)
        #expect(hover.isOver)
        #expect(log.taps == 1)
        view.mouseExited(with: event)
        log.isMenuOpen = true
        view.mouseEntered(with: event)
        #expect(!hover.isOver)
        #expect(log.taps == 1)
    }

    private static func findField(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable { return field }
        return view.subviews.lazy.compactMap(findField).first
    }

    private static func findTabs(in view: NSView) -> NSSegmentedControl? {
        (view as? NSSegmentedControl) ?? view.subviews.lazy.compactMap(findTabs).first
    }
}
