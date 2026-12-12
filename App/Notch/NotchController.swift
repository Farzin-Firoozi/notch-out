import AppKit
import NotchOutCore
import Observation
import SwiftUI

/// What every panel draws. Shared, so all displays stay in step.
@MainActor @Observable
final class NotchModel {
    fileprivate(set) var content: NotchContent?
    fileprivate(set) var isOpen = false
    var actions = NotchActions()
    @ObservationIgnored var strings: @MainActor () -> Strings = { Strings(.english) }
    @ObservationIgnored var glow: @MainActor () -> Glow = { Glow() }
}

/// Shows, updates and hides the line on the chosen displays.
@MainActor
final class NotchController {
    let model = NotchModel()
    var preference: DisplayPreference = .builtIn {
        didSet { reconcile() }
    }

    private(set) var panels: [Display.ID: NotchPanel] = [:]
    private let displays: @MainActor () -> [Display]
    private let reduceMotion: @MainActor () -> Bool
    private var closeTask: Task<Void, Never>?
    private var screenObserver: NSObjectProtocol?

    static let closeDuration: Duration = .milliseconds(400)

    init(
        displays: @escaping @MainActor () -> [Display] = { NSScreen.screens.map(Display.init) },
        reduceMotion: @escaping @MainActor () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    ) {
        self.displays = displays
        self.reduceMotion = reduceMotion
    }

    /// Follows displays being connected, removed or rearranged.
    func start() {
        guard screenObserver == nil else { return }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.reconcile() }
        }
    }

    /// Opens the notch, or swaps the line if it is already open.
    func show(_ content: NotchContent) {
        closeTask?.cancel()
        closeTask = nil

        if panels.isEmpty {
            model.content = content
            createAndUpdatePanels()
        }
        if reduceMotion() {
            // Swap the line at once, so the surface never slides to a new width; only fade in.
            model.content = content
            withAnimation(.easeInOut(duration: 0.2)) { model.isOpen = true }
            return
        }
        let sameKind = model.content?.kind == content.kind
        let animation: Animation = if model.isOpen, sameKind {
            .linear(duration: 0.3)
        } else {
            .spring(duration: 0.45, bounce: 0.18)
        }
        withAnimation(animation) {
            model.content = content
            model.isOpen = true
        }
    }

    func hide() {
        guard model.isOpen else { return }
        withAnimation(reduceMotion() ? .easeInOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0)) {
            model.isOpen = false
        }
        closeTask = Task { [weak self] in
            try? await Task.sleep(for: Self.closeDuration)
            guard !Task.isCancelled else { return }
            self?.removeAllPanels()
        }
    }

    /// Matches the panels to the current displays. Does nothing while hidden, when there are none.
    func reconcile() {
        guard !panels.isEmpty || model.isOpen else { return }
        createAndUpdatePanels()
    }

    private func createAndUpdatePanels() {
        let wanted = preference.resolve(displays())
        let wantedIDs = Set(wanted.map(\.id))
        for (id, panel) in panels where !wantedIDs.contains(id) {
            panel.close()
            panels[id] = nil
        }
        for display in wanted {
            let layout = NotchLayout(display: display)
            if let panel = panels[display.id] {
                panel.apply(layout)
            } else {
                let panel = NotchPanel(layout: layout, model: model)
                panels[display.id] = panel
                panel.orderFrontRegardless()
                panel.showShadow()
            }
        }
    }

    private func removeAllPanels() {
        panels.values.forEach { $0.close() }
        panels.removeAll()
        model.content = nil
        closeTask = nil
    }
}

extension Display {
    @MainActor
    init(_ screen: NSScreen) {
        let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        let id = number?.uint32Value ?? 0
        var notch: CGSize?
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea, right.minX > left.maxX {
            notch = CGSize(width: right.minX - left.maxX, height: screen.safeAreaInsets.top)
        }
        self.init(
            id: id,
            frame: screen.frame,
            notchSize: notch,
            menuBarHeight: screen.frame.maxY - screen.visibleFrame.maxY,
            isBuiltIn: CGDisplayIsBuiltin(id) != 0
        )
    }
}
