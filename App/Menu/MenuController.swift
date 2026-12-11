import AppKit
import NotchOutCore
import Observation
import SwiftUI
import UniformTypeIdentifiers

enum MenuPage { case home, settings }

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
    private(set) var panel: MenuPanel?
    private let breaks: BreakCoordinator
    private var closeTask: Task<Void, Never>?
    private var clickMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    /// The menu bar icon. Its clicks toggle the menu, so they must not also count as clicks outside.
    var iconFrame: @MainActor () -> NSRect? = { nil }

    init(breaks: BreakCoordinator) {
        self.breaks = breaks
    }

    func toggle(on display: Display) {
        if model.isOpen { close() } else { open(on: display) }
    }

    func open(on display: Display, page: MenuPage = .home) {
        closeTask?.cancel()
        closeTask = nil
        panel?.close()
        model.page = page
        // The menu takes the place of the line.
        breaks.isMenuOpen = true

        let layout = NotchLayout(display: display)
        let panel = MenuPanel(display: display, layout: layout)
        panel.onCancel = { [weak self] in self?.close() }
        panel.setRootView(MenuRootView(model: model, breaks: breaks, layout: layout, actions: MenuActions(
            close: { [weak self] in self?.close() },
            chooseApp: { [weak self] in self?.chooseApp(returningTo: display) }
        )))
        self.panel = panel
        // Key without activating the app, so Escape works and the active app stays in front.
        panel.makeKeyAndOrderFront(nil)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.15)) {
            model.isOpen = true
        }
        startWatching()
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

    private func startWatching() {
        stopWatching()
        // Sees only clicks in other apps. Needs no permission, unlike watching the keyboard.
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.iconFrame()?.contains(NSEvent.mouseLocation) != true else { return }
                self.close()
            }
        }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    private func stopWatching() {
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        clickMonitor = nil
        screenObserver = nil
    }

    /// The menu floats above normal windows, so it makes room for the file dialog.
    private func chooseApp(returningTo display: Display) {
        close()
        NSApp.activate()
        let dialog = NSOpenPanel()
        dialog.allowedContentTypes = [.application]
        dialog.directoryURL = URL.applicationDirectory
        dialog.prompt = "Add"
        if dialog.runModal() == .OK, let url = dialog.url, let id = Bundle(url: url)?.bundleIdentifier,
           !breaks.settings.values.meetingApps.contains(id) {
            breaks.settings.values.meetingApps.append(id)
        }
        open(on: display, page: .settings)
    }
}

struct MenuActions {
    var close: @MainActor () -> Void = {}
    var chooseApp: @MainActor () -> Void = {}
}

final class MenuPanel: OverlayPanel {
    static let contentWidth: CGFloat = 520
    private static let height: CGFloat = 520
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
