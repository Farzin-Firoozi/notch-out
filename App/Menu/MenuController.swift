import AppKit
import NotchOutCore
import Observation
import SwiftUI
import UniformTypeIdentifiers

enum MenuPage {
    case home, settings
    /// The languages to choose from: once on the very first launch, and from the settings.
    case welcome, languages
}

@MainActor @Observable
final class MenuModel {
    fileprivate(set) var isOpen = false
    fileprivate(set) var page = MenuPage.home

    func go(to page: MenuPage) {
        withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .spring(duration: 0.35, bounce: 0.1)) {
            self.page = page
        }
    }
}

/// Opens the notch into a menu on the display whose menu bar icon was clicked.
@MainActor
final class MenuController {
    let model = MenuModel()
    /// Opens the page again on a display that is still there.
    var reopen: (@MainActor (MenuPage) -> Void)?
    private(set) var panel: MenuPanel?
    private let breaks: BreakCoordinator
    private let updates: UpdateChecker
    private var closeTask: Task<Void, Never>?
    private var clickMonitor: Any?
    private var observers: [NSObjectProtocol] = []
    private var lastOutsideClose: ContinuousClock.Instant?

    init(breaks: BreakCoordinator, updates: UpdateChecker) {
        self.breaks = breaks
        self.updates = updates
    }

    func toggle(on display: Display) {
        if model.isOpen {
            close()
        } else if let lastOutsideClose, ContinuousClock.now - lastOutsideClose < .milliseconds(300) {
            // This very click on the icon already closed the menu as a click outside it.
        } else {
            open(on: display)
        }
    }

    func open(on display: Display, page: MenuPage = .home) {
        closeTask?.cancel()
        closeTask = nil
        stopWatching()
        panel?.close()
        model.page = page
        // The menu takes the place of the line.
        breaks.isMenuOpen = true

        let layout = NotchLayout(display: display)
        let panel = MenuPanel(display: display, layout: layout)
        panel.onCancel = { [weak self] in self?.close() }
        panel.setRootView(MenuRootView(model: model, breaks: breaks, updates: updates, layout: layout, actions: MenuActions(
            close: { [weak self] in self?.close() },
            chooseApp: { [weak self] in self?.chooseApp(returningTo: display) }
        )))
        self.panel = panel
        // Key without activating the app, so Escape works and the active app stays in front.
        panel.makeKeyAndOrderFront(nil)
        panel.showShadow(
            isPill: layout.style == .pill, isOpen: { [model] in model.isOpen },
            glow: { [settings = breaks.settings] in settings.values.glow }
        )
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.15)) {
            model.isOpen = true
        }
        startWatching(panel)
    }

    func close() {
        guard model.isOpen else { return }
        stopWatching()
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0)) {
            model.isOpen = false
        }
        closeTask = Task { [weak self] in
            try? await Task.sleep(for: NotchController.closeDuration)
            guard !Task.isCancelled else { return }
            self?.panel?.close()
            self?.panel = nil
            self?.closeTask = nil
        }
        // After the panel has started to close, so a waiting line grows out of it.
        breaks.isMenuOpen = false
    }

    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private func closeFromOutside() {
        // The very first page waits for an answer. Opening the app often moves the focus right after.
        guard model.isOpen, model.page != .welcome else { return }
        lastOutsideClose = .now
        close()
    }

    private func startWatching(_ panel: MenuPanel) {
        // Sees only clicks in other apps. Needs no permission, unlike watching the keyboard.
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.closeFromOutside()
            }
        }
        observers = [
            // Losing the keyboard means another app took over, as with Cmd-Tab.
            NotificationCenter.default.addObserver(
                forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.closeFromOutside() }
            },
            NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.screensChanged() }
            },
        ]
    }

    private func screensChanged() {
        if model.page == .welcome, let reopen { reopen(.welcome) } else { close() }
    }

    private func stopWatching() {
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        observers.forEach(NotificationCenter.default.removeObserver)
        clickMonitor = nil
        observers = []
    }

    /// The menu floats above normal windows, so it makes room for the file dialog.
    private func chooseApp(returningTo display: Display) {
        close()
        let previousApp = NSWorkspace.shared.frontmostApplication
        NSApp.activate()
        let dialog = NSOpenPanel()
        dialog.allowedContentTypes = [.application]
        dialog.directoryURL = URL.applicationDirectory
        dialog.prompt = breaks.settings.strings("Add")
        if dialog.runModal() == .OK, let url = dialog.url, let id = Bundle(url: url)?.bundleIdentifier,
           !breaks.settings.values.meetingApps.contains(id) {
            breaks.settings.values.meetingApps.append(id)
        }
        // Otherwise typing would go nowhere once the menu closes.
        if let previousApp, previousApp != .current { previousApp.activate() }
        open(on: display, page: .settings)
    }
}

struct MenuActions {
    var close: @MainActor () -> Void = {}
    var chooseApp: @MainActor () -> Void = {}
}

final class MenuPanel: OverlayPanel {
    /// Wide enough for the settings tabs at their natural width. Any narrower and they can push the page past the edges.
    static let contentWidth: CGFloat = 584
    private static let height: CGFloat = 580
    /// Room for the flared corners and the spring overshoot.
    private static let margin: CGFloat = 40

    var onCancel: (@MainActor () -> Void)?

    init(display: Display, layout: NotchLayout) {
        let width = Self.contentWidth + Self.margin * 2
        let height = layout.rowOffset + Self.height
        super.init(frame: CGRect(
            x: (display.frame.midX - width / 2).rounded(), y: display.frame.maxY - height, width: width, height: height
        ))
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { onCancel?() }
}
