import AppKit
import IOKit.pwr_mgt
import NotchOutCore

/// Reports whether the user is at the Mac. Needs no permissions.
@MainActor
final class ActivityMonitor {
    private enum AwayReason { case locked, asleep, displaysAsleep, screenSaver, otherSession }

    private var awayReasons: Set<AwayReason> = []
    private var lastLeft: TimeInterval = 0
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    private static let anyInput = CGEventType(rawValue: ~0)!
    /// Input more recent than this proves the user is here, so the assertions need no look.
    private static let passiveAfter: TimeInterval = 30

    func start() {
        guard observers.isEmpty else { return }
        // Notifications only report changes, and the app can launch while the screen is locked.
        if !Self.isSessionInUse() { awayReasons.insert(.locked) }

        let distributed = DistributedNotificationCenter.default()
        observe(distributed, "com.apple.screenIsLocked", .locked, true)
        observe(distributed, "com.apple.screenIsUnlocked", .locked, false)
        observe(distributed, "com.apple.screensaver.didstart", .screenSaver, true)
        observe(distributed, "com.apple.screensaver.didstop", .screenSaver, false)

        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.willSleepNotification.rawValue, .asleep, true)
        observe(workspace, NSWorkspace.didWakeNotification.rawValue, .asleep, false)
        observe(workspace, NSWorkspace.screensDidSleepNotification.rawValue, .displaysAsleep, true)
        observe(workspace, NSWorkspace.screensDidWakeNotification.rawValue, .displaysAsleep, false)
        observe(workspace, NSWorkspace.sessionDidResignActiveNotification.rawValue, .otherSession, true)
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification.rawValue, .otherSession, false)
    }

    func current() -> Activity {
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: Self.anyInput)
        // If a "back again" notification ever goes missing, fresh input clears it up. The input has
        // to be newer than the leaving, such as the pointer moving into a hot corner.
        if !awayReasons.isEmpty, idle < 2, monotonicNow() - idle > lastLeft + 1, Self.isSessionInUse() {
            awayReasons.removeAll()
        }
        let isAway = !awayReasons.isEmpty
        return Activity(
            idle: idle,
            isAway: isAway,
            isDisplayKeptAwake: !isAway && idle > Self.passiveAfter && Self.isDisplayKeptAwake()
        )
    }

    private func observe(_ center: NotificationCenter, _ name: String, _ reason: AwayReason, _ isAway: Bool) {
        let token = center.addObserver(forName: Notification.Name(name), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if isAway {
                    self.awayReasons.insert(reason)
                    self.lastLeft = monotonicNow()
                } else {
                    self.awayReasons.remove(reason)
                }
            }
        }
        observers.append((center, token))
    }

    /// Unlocked and in front of any other user's session.
    private static func isSessionInUse() -> Bool {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
        return session["CGSSessionScreenIsLocked"] as? Bool != true
            && session[kCGSessionOnConsoleKey as String] as? Bool == true
    }

    /// Video players and call apps hold a power assertion that stops the display from sleeping.
    static func isDisplayKeptAwake() -> Bool {
        var result: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&result) == kIOReturnSuccess,
              let byProcess = result?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return false }
        let types: Set = ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"]
        return byProcess.values.joined().contains { assertion in
            (assertion["AssertType"] as? String).map(types.contains) ?? false
        }
    }
}

/// Seconds on a clock that keeps running during sleep and ignores changes to the system time.
func monotonicNow() -> TimeInterval {
    TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC)) / 1_000_000_000
}
