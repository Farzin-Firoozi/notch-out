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
        return (breaks, notch, MenuController(breaks: breaks, updates: updates))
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

    private static func findTabs(in view: NSView) -> NSSegmentedControl? {
        (view as? NSSegmentedControl) ?? view.subviews.lazy.compactMap(findTabs).first
    }
}
