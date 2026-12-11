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
        menu.iconFrame = { [weak item] in item?.button?.window?.frame }
        breaks.onIconChange = { [weak self] in self?.update($0) }
        update(breaks.icon)
    }

    /// Opens the menu without a click, on the display with the menu bar icon.
    func openMenu(page: MenuPage = .home) {
        guard let screen = item.button?.window?.screen ?? NSScreen.screens.first else { return }
        menu.open(on: display(screen), page: page)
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
        item.button?.title = icon.minutesLeft.map { " \($0)m" } ?? ""
    }
}
