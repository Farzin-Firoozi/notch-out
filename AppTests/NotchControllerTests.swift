import AppKit
import NotchOutCore
import Testing

@MainActor
@Suite(.serialized) struct NotchControllerTests {
    private final class Displays {
        var list: [Display]
        init(_ list: [Display]) { self.list = list }
    }

    private static let laptop = Display(
        id: 1, frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        notchSize: CGSize(width: 185, height: 32), menuBarHeight: 33, isBuiltIn: true
    )
    private static let external = Display(
        id: 2, frame: CGRect(x: 1512, y: 0, width: 1920, height: 1080),
        notchSize: nil, menuBarHeight: 24, isBuiltIn: false
    )
    private static let nudge = NotchContent.nudge(emoji: "👀", message: "Look far away")

    private static let done = NotchContent.done(emoji: "✨", message: "Nice")

    private let displays = Displays([laptop, external])

    private func makeController(_ preference: DisplayPreference = .builtIn) -> NotchController {
        let controller = NotchController(displays: { [displays] in displays.list }, reduceMotion: { false })
        controller.preference = preference
        return controller
    }

    private func waitForClose() async throws {
        try await Task.sleep(for: NotchController.closeDuration + .milliseconds(250))
    }

    private func closeNow(_ controller: NotchController) async throws {
        controller.hide()
        let start = ContinuousClock.now
        while !controller.panels.isEmpty, ContinuousClock.now - start < .seconds(5) {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(controller.panels.isEmpty)
    }

    @Test func showingTwiceKeepsOnePanel() async throws {
        let controller = makeController()
        controller.show(Self.nudge)
        let panel = try #require(controller.panels[1])
        controller.show(Self.done)
        #expect(controller.panels.count == 1)
        #expect(controller.panels[1] === panel)
        #expect(panel.isVisible)
        try await closeNow(controller)
        #expect(!panel.isVisible)
    }

    @Test func showingDuringCloseKeepsThePanelOpen() async throws {
        let controller = makeController()
        controller.show(Self.nudge)
        controller.hide()
        controller.show(Self.done)
        try await waitForClose()
        #expect(controller.model.isOpen)
        #expect(controller.model.content == Self.done)
        #expect(controller.panels[1]?.isVisible == true)
        try await closeNow(controller)
    }

    @Test func displayChangeWhileHiddenOpensNothing() {
        let controller = makeController(.all)
        displays.list = [Self.external]
        controller.reconcile()
        #expect(controller.panels.isEmpty)
    }

    @Test func panelsFollowDisplays() async throws {
        let controller = makeController(.all)
        controller.show(Self.nudge)
        #expect(Set(controller.panels.keys) == [1, 2])
        let laptopPanel = try #require(controller.panels[1])

        displays.list = [Self.external]
        controller.reconcile()
        #expect(Set(controller.panels.keys) == [2])
        #expect(!laptopPanel.isVisible)

        var moved = Self.external
        moved.frame.origin = .zero
        displays.list = [moved, Self.laptop]
        controller.reconcile()
        #expect(Set(controller.panels.keys) == [1, 2])
        #expect(controller.panels[2]?.frame == NotchLayout(display: moved).panelFrame)
        try await closeNow(controller)
    }

    @Test func putsBackAPanelThatMacOSMoved() async throws {
        let controller = makeController()
        controller.show(Self.nudge)
        let panel = try #require(controller.panels[1])
        panel.setFrameOrigin(NSPoint(x: 5, y: 5))
        controller.reconcile()
        #expect(panel.frame == NotchLayout(display: Self.laptop).panelFrame)
        try await closeNow(controller)
    }

    @Test func survivesHavingNoDisplaysForAMoment() async throws {
        let controller = makeController()
        controller.show(Self.nudge)
        displays.list = []
        controller.reconcile()
        #expect(controller.panels.isEmpty)
        displays.list = [Self.laptop]
        controller.reconcile()
        #expect(controller.panels.count == 1)
        try await closeNow(controller)
    }

    @Test func theShadowLetsClicksThroughAndGoesWithThePanel() async throws {
        let controller = makeController()
        controller.show(Self.nudge)
        let panel = try #require(controller.panels[1])
        let shadow = try #require(panel.shadowPanel)
        #expect(shadow.isVisible)
        #expect(shadow.ignoresMouseEvents)
        #expect(!shadow.canBecomeKey)
        #expect(shadow.frame.maxY == panel.frame.maxY)
        #expect(shadow.frame.midX == panel.frame.midX)

        var moved = Self.laptop
        moved.frame.origin.x = 300
        displays.list = [moved]
        controller.reconcile()
        #expect(!shadow.isVisible)
        #expect(panel.shadowPanel?.frame.midX == moved.frame.midX)
        let newShadow = panel.shadowPanel
        try await closeNow(controller)
        #expect(newShadow?.isVisible == false)
    }

    @Test func panelNeverTakesFocus() async throws {
        let controller = makeController()
        controller.show(Self.nudge)
        let panel = try #require(controller.panels[1])
        #expect(!panel.canBecomeKey)
        #expect(!panel.canBecomeMain)
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(panel.contentView?.acceptsFirstMouse(for: nil) == true)
        try await closeNow(controller)
    }

    /// Clicks along the line of content, the way a user would without focusing the panel first.
    @Test func buttonsWorkWithoutFocus() async throws {
        let controller = makeController()
        var started = 0
        var snoozed = 0
        controller.model.actions = NotchActions(start: { started += 1 }, snooze: { _ in snoozed += 1 })
        controller.show(Self.nudge)
        try await Task.sleep(for: .seconds(1))

        let panel = try #require(controller.panels[1])
        let y = panel.frame.height - panel.layout.rowOffset - NotchLayout.rowHeight / 2
        for x in stride(from: 0, to: panel.frame.width, by: 12) {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try #require(NSEvent.mouseEvent(
                    with: type, location: NSPoint(x: x, y: y), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1
                ))
                panel.sendEvent(event)
            }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(started > 0)
        #expect(snoozed > 0)
        #expect(!panel.isKeyWindow)
        try await closeNow(controller)
    }
}
