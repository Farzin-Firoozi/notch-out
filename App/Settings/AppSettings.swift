import Foundation
import NotchOutCore
import Observation

/// The user's preferences, saved as soon as they change.
@MainActor @Observable
final class AppSettings {
    var values: Preferences {
        didSet {
            guard values != oldValue else { return }
            values.save(to: defaults)
            if values.language != oldValue.language { strings = Self.strings(for: values) }
            observers.forEach { $0(values) }
        }
    }

    private(set) var strings: Strings

    /// The line asking for a star is shown once, ever.
    @ObservationIgnored var hasAskedForStar: Bool {
        get { defaults.bool(forKey: "hasAskedForStar") }
        set { defaults.set(newValue, forKey: "hasAskedForStar") }
    }

    /// Whether to ask for a language: once, the first time the app is opened. Ask before anything
    /// else starts, because older versions, whose users are not asked, are known by what they left behind.
    func shouldOfferLanguages(statsFile: URL = StatsRecorder.defaultFile) -> Bool {
        !["hasOfferedLanguages", "nextUpdateCheck", "eyeMinutes"].contains { defaults.object(forKey: $0) != nil }
            && !FileManager.default.fileExists(atPath: statsFile.path(percentEncoded: false))
    }

    func rememberLanguagesWereOffered() { defaults.set(true, forKey: "hasOfferedLanguages") }

    @ObservationIgnored private var observers: [@MainActor (Preferences) -> Void] = []
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let values = Preferences(defaults)
        self.values = values
        strings = Self.strings(for: values)
    }

    func onChange(_ observer: @escaping @MainActor (Preferences) -> Void) { observers.append(observer) }

    private static func strings(for values: Preferences) -> Strings { Strings(values.language ?? .best()) }
}
