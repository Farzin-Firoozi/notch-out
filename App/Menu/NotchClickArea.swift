import AppKit
import NotchOutCore
import Observation
import SwiftUI

/// Makes the notch itself clickable. Under the pointer it swells a little and taps the finger on the trackpad.
///
/// It lies above the windows of other notch apps, so a click opens only this menu. Whoever prefers the other app
/// there turns the setting off.
@MainActor
final class NotchClickArea {
    private struct Area {
        let click: NSPanel, swell: NSPanel, hover: NotchHover
    }

    struct Actions {
        var click: @MainActor (Display) -> Void
        /// The menu covers the notch, so there is nothing to hint at.
        var isMenuOpen: @MainActor () -> Bool = { false }
        var wantsTap: @MainActor () -> Bool = { true }
        /// Only felt with a finger on a trackpad that can do it, and only if the user has not turned it off for the Mac.
        var tap: @MainActor () -> Void = {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }

    var panels: [NSPanel] { areas.map(\.click) }
    var hovers: [NotchHover] { areas.map(\.hover) }
    private var areas: [Area] = []
    private let displays: @MainActor () -> [Display]
    private let actions: Actions
    private var observer: NSObjectProtocol?

    var isEnabled = false {
        didSet { if isEnabled != oldValue { update() } }
    }

    init(displays: @escaping @MainActor () -> [Display], actions: Actions) {
        self.displays = displays
        self.actions = actions
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
    }

    private func update() {
        for area in areas {
            area.click.close()
            area.swell.close()
        }
        areas = isEnabled ? displays().compactMap(makeArea) : []
    }

    private func makeArea(_ display: Display) -> Area? {
        guard let notch = display.notchSize else { return nil }
        let frame = CGRect(
            x: (display.frame.midX - notch.width / 2).rounded(), y: display.frame.maxY - notch.height,
            width: notch.width, height: notch.height
        )
        let hover = NotchHover()

        // Larger than the notch, so it must not take the clicks meant for the menu bar around it.
        let margin: CGFloat = 24
        let swell = OverlayPanel(frame: CGRect(
            x: frame.minX - margin, y: frame.minY - margin, width: frame.width + margin * 2, height: frame.height + margin
        ))
        swell.setRootView(NotchSwell(hover: hover, size: notch))
        swell.ignoresMouseEvents = true
        swell.level = .notchClick
        swell.orderFrontRegardless()

        let click = OverlayPanel(frame: frame)
        // Set on purpose: this makes the transparent window take clicks.
        click.ignoresMouseEvents = false
        // Above the line and the menu, which leave this spot empty.
        click.level = .notchClick
        click.contentView = ClickView(
            click: { [actions] in
                hover.isOver = false
                actions.click(display)
            },
            hover: { [actions] isOver in
                let isOver = isOver && !actions.isMenuOpen()
                guard isOver != hover.isOver else { return }
                hover.isOver = isOver
                if isOver, actions.wantsTap() { actions.tap() }
            }
        )
        click.orderFrontRegardless()
        return Area(click: click, swell: swell, hover: hover)
    }
}

@MainActor @Observable
final class NotchHover {
    fileprivate(set) var isOver = false
}

/// A black shape behind the notch that grows past its edges. Invisible otherwise, also in screenshots.
struct NotchSwell: View {
    static let growth = CGSize(width: 8, height: 5)
    private static let flare: CGFloat = 5

    let hover: NotchHover
    let size: CGSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isGrown = hover.isOver && !reduceMotion
        NotchShape(flare: isGrown ? Self.flare : 0, bottomRadius: isGrown ? 11 : 8)
            .fill(.black)
            .frame(
                width: size.width + (isGrown ? (Self.growth.width + Self.flare) * 2 : 0),
                height: size.height + (isGrown ? Self.growth.height : 0)
            )
            .animation(.spring(duration: 0.3, bounce: 0.35), value: isGrown)
            .opacity(isGrown ? 1 : 0)
            // Stays until it has shrunk back behind the notch.
            .animation(isGrown ? nil : .linear(duration: 0.01).delay(0.35), value: isGrown)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private final class ClickView: NSView {
    private let click: @MainActor () -> Void
    private let hover: @MainActor (Bool) -> Void

    init(click: @escaping @MainActor () -> Void, hover: @escaping @MainActor (Bool) -> Void) {
        self.click = click
        self.hover = hover
        super.init(frame: .zero)
        // The app is never active, so the area has to work always.
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self
        ))
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not used") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { click() }
    override func rightMouseDown(with event: NSEvent) { click() }
    override func mouseEntered(with event: NSEvent) { hover(true) }
    override func mouseExited(with event: NSEvent) { hover(false) }
}
