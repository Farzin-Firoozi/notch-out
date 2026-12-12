import AppKit
import NotchOutCore
import SwiftUI

/// A transparent panel at the top of a display, above the menu bar, that never activates the app.
class OverlayPanel: NSPanel {
    let surface = SurfaceState()
    private(set) var shadowPanel: ShadowPanel?

    init(frame: CGRect) {
        super.init(
            contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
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
    }

    func setRootView(_ view: some View) {
        let host = OverlayHostingView(rootView: view.environment(surface))
        host.sizingOptions = []
        // The content is meant to sit behind and below the camera housing.
        host.safeAreaRegions = []
        contentView = host
        host.layoutSubtreeIfNeeded()
    }

    /// Puts the shadow on screen right below this panel, which has to be visible already.
    func showShadow(isPill: Bool, isOpen: @escaping () -> Bool, glow: @escaping () -> Glow) {
        hideShadow()
        let shadow = ShadowPanel(below: self, surface: surface, isPill: isPill, isOpen: isOpen, glow: glow)
        addChildWindow(shadow, ordered: .below)
        shadowPanel = shadow
    }

    private func hideShadow() {
        guard let shadowPanel else { return }
        removeChildWindow(shadowPanel)
        shadowPanel.close()
        self.shadowPanel = nil
    }

    override func close() {
        hideShadow()
        super.close()
    }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

private final class OverlayHostingView<Content: View>: NSHostingView<Content> {
    /// The app is never active, so without this the first click would be swallowed.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
