import Foundation

/// What to do with a due nudge while an interruption lasts.
public enum HoldPolicy: String, CaseIterable, Sendable {
    case off, upToTenMinutes, always
}

/// Everything the user can change, stored one value per key so new settings can be added later.
public struct Preferences: Equatable, Sendable {
    public static let eyeMinutesRange = 5...120
    public static let eyeSecondsRange = 10...120
    public static let movementMinutesRange = 15...240
    public static let movementDurationRange = 1...15
    public static let eyeRestRange = 1...30
    public static let movementRestRange = 1...60
    public static let timerMinutesRange = 1...720

    public static let defaultMeetingApps = [
        "us.zoom.xos", "com.microsoft.teams2", "com.microsoft.teams", "com.apple.FaceTime",
    ]

    public var eyeMinutes = 20
    public var eyeSeconds = 20
    public var movementMinutes = 60
    public var movementDurationMinutes = 2
    public var microTips = true
    public var eyeRestMinutes = 5
    public var movementRestMinutes = 10
    /// Count time without input while an app keeps the display awake.
    public var countsPassiveTime = true
    public var typing = HoldPolicy.upToTenMinutes
    public var fullscreen = HoldPolicy.upToTenMinutes
    public var microphone = HoldPolicy.upToTenMinutes
    public var meetingApp = HoldPolicy.upToTenMinutes
    /// Bundle identifiers.
    public var meetingApps = defaultMeetingApps
    public var display = DisplayPreference.builtIn
    /// Use the look for displays without a notch everywhere.
    public var showsAsPill = false
    public var showsTimeInMenuBar = false
    public var sound = true
    public var glow = Glow()
    public var checksForUpdates = true
    /// What the timer in the menu was last set to.
    public var timerMinutes = 25
    /// A click on the notch itself opens the menu.
    public var opensFromNotch = true
    /// A tap on the trackpad when the pointer reaches the notch.
    public var hapticFeedback = true
    /// `nil` follows the Mac, until the user picks one.
    public var language: Language?

    public init() {}

    public init(_ defaults: UserDefaults) {
        self.init()
        func int(_ key: String, _ range: ClosedRange<Int>, _ value: inout Int) {
            guard let stored = defaults.object(forKey: key) as? Int else { return }
            value = min(max(stored, range.lowerBound), range.upperBound)
        }
        func bool(_ key: String, _ value: inout Bool) {
            if let stored = defaults.object(forKey: key) as? Bool { value = stored }
        }
        func choice<T: RawRepresentable>(_ key: String, _ value: inout T) where T.RawValue == String {
            if let stored = defaults.string(forKey: key).flatMap(T.init) { value = stored }
        }
        int("eyeMinutes", Self.eyeMinutesRange, &eyeMinutes)
        int("eyeSeconds", Self.eyeSecondsRange, &eyeSeconds)
        int("movementMinutes", Self.movementMinutesRange, &movementMinutes)
        int("movementDurationMinutes", Self.movementDurationRange, &movementDurationMinutes)
        int("eyeRestMinutes", Self.eyeRestRange, &eyeRestMinutes)
        int("movementRestMinutes", Self.movementRestRange, &movementRestMinutes)
        int("timerMinutes", Self.timerMinutesRange, &timerMinutes)
        int("glowStrength", Glow.strengthRange, &glow.strength)
        int("glowSize", Glow.sizeRange, &glow.size)
        choice("glowColor", &glow.color)
        bool("microTips", &microTips)
        bool("countsPassiveTime", &countsPassiveTime)
        bool("showsAsPill", &showsAsPill)
        bool("showsTimeInMenuBar", &showsTimeInMenuBar)
        bool("soundEnabled", &sound)
        bool("checksForUpdates", &checksForUpdates)
        bool("opensFromNotch", &opensFromNotch)
        bool("hapticFeedback", &hapticFeedback)
        choice("holdTyping", &typing)
        choice("holdFullscreen", &fullscreen)
        choice("holdMicrophone", &microphone)
        choice("holdMeetingApp", &meetingApp)
        choice("display", &display)
        language = defaults.string(forKey: "language").flatMap(Language.init)
        if let stored = defaults.stringArray(forKey: "meetingApps") { meetingApps = stored }
    }

    public func save(to defaults: UserDefaults) {
        let values: [String: Any] = [
            "eyeMinutes": eyeMinutes, "eyeSeconds": eyeSeconds,
            "movementMinutes": movementMinutes, "movementDurationMinutes": movementDurationMinutes,
            "eyeRestMinutes": eyeRestMinutes, "movementRestMinutes": movementRestMinutes,
            "microTips": microTips, "countsPassiveTime": countsPassiveTime,
            "showsAsPill": showsAsPill, "showsTimeInMenuBar": showsTimeInMenuBar, "soundEnabled": sound,
            "holdTyping": typing.rawValue, "holdFullscreen": fullscreen.rawValue,
            "holdMicrophone": microphone.rawValue, "holdMeetingApp": meetingApp.rawValue,
            "glowStrength": glow.strength, "glowSize": glow.size, "glowColor": glow.color.rawValue,
            "display": display.rawValue, "meetingApps": meetingApps, "checksForUpdates": checksForUpdates,
            "timerMinutes": timerMinutes, "opensFromNotch": opensFromNotch, "hapticFeedback": hapticFeedback,
            "language": language?.rawValue ?? "",
        ]
        for (key, value) in values { defaults.set(value, forKey: key) }
    }

    public func policy(for interruption: Interruption) -> HoldPolicy {
        switch interruption {
        case .typing: typing
        case .fullscreen: fullscreen
        case .microphone: microphone
        case .meetingApp: meetingApp
        }
    }

    /// The interruptions that hold a nudge back.
    public var holding: Set<Interruption> {
        Set(Interruption.allCases.filter { policy(for: $0) != .off })
    }

    public var scheduler: SchedulerSettings {
        var settings = SchedulerSettings()
        settings.eyeInterval = TimeInterval(eyeMinutes * 60)
        settings.eyeDuration = TimeInterval(eyeSeconds)
        settings.movementInterval = TimeInterval(movementMinutes * 60)
        settings.movementDuration = TimeInterval(movementDurationMinutes * 60)
        settings.microTips = microTips
        settings.eyeRest = TimeInterval(eyeRestMinutes * 60)
        settings.movementRest = TimeInterval(movementRestMinutes * 60)
        settings.neverDuring = Set(Interruption.allCases.filter { policy(for: $0) == .always })
        return settings
    }
}
