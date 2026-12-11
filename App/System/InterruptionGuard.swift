import AppKit
import CoreAudio
import NotchOutCore

/// Finds out whether this is a bad moment for a nudge. Needs no permissions.
@MainActor
struct InterruptionGuard {
    var enabled: Set<Interruption> = Set(Interruption.allCases)
    var meetingApps: Set<String> = defaultMeetingApps

    static let defaultMeetingApps: Set<String> = [
        "us.zoom.xos", "com.microsoft.teams2", "com.microsoft.teams", "com.apple.FaceTime",
    ]
    private static let typingPause: TimeInterval = 3

    func current() -> Interruption? {
        // Cheapest first.
        Interruption.allCases.first { enabled.contains($0) && isActive($0) }
    }

    private func isActive(_ interruption: Interruption) -> Bool {
        switch interruption {
        case .typing:
            CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < Self.typingPause
        case .fullscreen: Self.isFrontmostAppFullscreen()
        case .microphone: Self.isMicrophoneInUse()
        case .meetingApp:
            NSWorkspace.shared.frontmostApplication?.bundleIdentifier.map(meetingApps.contains) ?? false
        }
    }

    private static func isFrontmostAppFullscreen() -> Bool {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier,
              let windows = CGWindowListCopyWindowInfo(
                  [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
              ) as? [[String: Any]] else { return false }
        let displays = NSScreen.screens.map { screen in
            let display = Display(screen)
            return (bounds: CGDisplayBounds(display.id), notch: display.notchSize?.height ?? 0)
        }
        return windows.contains { window in
            guard window[kCGWindowOwnerPID as String] as? pid_t == pid,
                  window[kCGWindowLayer as String] as? Int == 0,
                  let dictionary = window[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dictionary) else { return false }
            return displays.contains { Fullscreen.covers(window: bounds, display: $0.bounds, notchHeight: $0.notch) }
        }
    }

    /// Only asks whether the default input is running. Never opens the microphone.
    private static func isMicrophoneInUse() -> Bool {
        guard let device: AudioDeviceID = property(
            kAudioHardwarePropertyDefaultInputDevice, of: AudioObjectID(kAudioObjectSystemObject)
        ), device != kAudioObjectUnknown else { return false }
        let running: UInt32? = property(kAudioDevicePropertyDeviceIsRunningSomewhere, of: device)
        return running ?? 0 != 0
    }

    private static func property(_ selector: AudioObjectPropertySelector, of object: AudioObjectID) -> UInt32? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain
        )
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value : nil
    }
}
