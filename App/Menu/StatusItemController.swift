import AppKit
import NotchOutCore

/// The eye in the menu bar. A click opens the notch menu on the same display.
@MainActor
final class StatusItemController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu: MenuController
    private let display: @MainActor (NSScreen) -> Display

    init(breaks: BreakCoordinator, menu: MenuController, display: @escaping @MainActor (NSScreen) -> Display) {
        self.menu = menu
        self.display = display
        super.init()
        item.button?.target = self
        item.button?.action = #selector(click)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        item.button?.imagePosition = .imageLeading
        breaks.onIconChange = { [weak self] in self?.update($0) }
        update(breaks.icon)
        menu.reopen = { [weak self] in self?.openMenu(page: $0) }
    }

    /// Opens the menu without a click, on the display with the menu bar icon.
    func openMenu(page: MenuPage = .home) {
        guard let screen = item.button?.window?.screen ?? NSScreen.screens.first else { return }
        // Opening the app again must not skip the question of the very first launch.
        let isWaiting = menu.model.isOpen && menu.model.page == .welcome
        menu.open(on: display(screen), page: isWaiting ? .welcome : page)
    }

    /// Draws the open menu again, after a change to the look of the display.
    func refreshMenu() {
        guard menu.model.isOpen else { return }
        let current = NSScreen.screens.map(display).first { $0.id == menu.displayID }
        guard let current else { return menu.close() }
        menu.open(on: current, page: menu.model.page)
    }

    @objc private func click() {
        // With several displays every menu bar has the icon, so go by the pointer.
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.screens.first
        guard let screen else { return }
        menu.toggle(on: display(screen))
    }

    private func update(_ icon: BreakCoordinator.Icon) {
        let symbol = icon.isPaused ? "eye.slash" : "eye"
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Notch Out")
        item.button?.title = icon.timeLeft.map { " " + $0 } ?? ""
    }
}
