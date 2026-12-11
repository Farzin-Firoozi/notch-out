import AppKit
import NotchOutCore
import SwiftUI

/// A transparent panel at the top of one display. It never takes keyboard focus, so a click on
/// the nudge cannot interrupt typing in the active app.
final class NotchPanel: NSPanel {
    private(set) var layout: NotchLayout
    private let model: NotchModel

    init(layout: NotchLayout, model: NotchModel) {
        self.layout = layout
        self.model = model
        super.init(
            contentRect: layout.panelFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        animationBehavior = .none
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        // `ignoresMouseEvents` is left alone on purpose: setting it, even to false, turns off
        // the click-through of transparent areas.
        installContent()
    }

    func apply(_ newLayout: NotchLayout) {
        // macOS may have moved the panel itself while its display was away, so check the real frame.
        if frame != newLayout.panelFrame { setFrame(newLayout.panelFrame, display: true) }
        guard newLayout != layout else { return }
        layout = newLayout
        installContent()
    }

    private func installContent() {
        let host = NotchHostingView(rootView: NotchRootView(model: model, layout: layout))
        host.sizingOptions = []
        // The content is meant to sit behind and below the camera housing.
        host.safeAreaRegions = []
        contentView = host
        host.layoutSubtreeIfNeeded()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

private final class NotchHostingView: NSHostingView<NotchRootView> {
    /// The panel is never key, so without this the first click would be swallowed.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
