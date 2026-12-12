import AppKit
import NotchOutCore

/// Shows the line on one display. It never takes keyboard focus, so a click on the nudge cannot
/// interrupt typing in the active app.
final class NotchPanel: OverlayPanel {
    private(set) var layout: NotchLayout
    private let model: NotchModel

    init(layout: NotchLayout, model: NotchModel) {
        self.layout = layout
        self.model = model
        super.init(frame: layout.panelFrame)
        setRootView(NotchRootView(model: model, layout: layout))
    }

    func apply(_ newLayout: NotchLayout) {
        // macOS may have moved the panel itself while its display was away, so check the real frame.
        if frame != newLayout.panelFrame { setFrame(newLayout.panelFrame, display: true) }
        guard newLayout != layout else {
            shadowPanel?.setFrame(ShadowPanel.frame(for: frame), display: true)
            return
        }
        layout = newLayout
        setRootView(NotchRootView(model: model, layout: layout))
        showShadow()
    }

    func showShadow() {
        showShadow(isPill: layout.style == .pill, isOpen: { [model] in model.isOpen }, glow: { [model] in model.glow() })
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
