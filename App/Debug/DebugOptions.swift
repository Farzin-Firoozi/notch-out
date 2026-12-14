#if DEBUG
import AppKit
import NotchOutCore

/// Debug-only launch arguments.
/// - `--fast`: small breaks every 30s, long breaks every 100s.
/// - `--pill`: the no-notch look on a notched Mac.
/// - `--star`: asks for a star right away, even if it did before.
/// - `--menu`, `--settings`, `--welcome`: open the notch menu right away.
@MainActor
enum DebugOptions {
    private static func has(_ flag: String) -> Bool { CommandLine.arguments.contains(flag) }

    static var startPage: MenuPage? {
        has("--settings") ? .settings : has("--welcome") ? .welcome : has("--menu") ? .home : nil
    }

    static var asksForStar: Bool { has("--star") }

    static func adjust(_ settings: inout SchedulerSettings) {
        guard has("--fast") else { return }
        settings.eyeInterval = 30
        settings.eyeDuration = 10
        settings.movementInterval = 100
        settings.movementDuration = 15
    }

    static func display(_ screen: NSScreen) -> Display {
        var display = Display(screen)
        if has("--pill") { display.notchSize = nil }
        return display
    }
}
#endif
