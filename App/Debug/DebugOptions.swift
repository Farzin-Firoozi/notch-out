#if DEBUG
import AppKit
import NotchOutCore
import Observation

/// Debug-only switches.
/// - `--fast`: eye breaks every 30s, movement breaks every 100s.
/// - `--pill`: the no-notch look on a notched Mac.
@MainActor @Observable
final class DebugOptions {
    @ObservationIgnored private let notch: NotchController
    var preference: DisplayPreference {
        didSet { notch.preference = preference }
    }

    init(notch: NotchController) {
        self.notch = notch
        preference = notch.preference
    }

    static func adjust(_ settings: inout SchedulerSettings) {
        guard CommandLine.arguments.contains("--fast") else { return }
        settings.eyeInterval = 30
        settings.eyeDuration = 10
        settings.movementInterval = 100
        settings.movementDuration = 15
    }

    static func displays() -> [Display] {
        let forcePill = CommandLine.arguments.contains("--pill")
        return NSScreen.screens.map { screen in
            var display = Display(screen)
            if forcePill { display.notchSize = nil }
            return display
        }
    }
}
#endif
