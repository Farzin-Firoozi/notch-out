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
            onChange?(values)
        }
    }

    private(set) var strings: Strings

    /// The line asking for a star is shown once, ever.
    @ObservationIgnored var hasAskedForStar: Bool {
        get { defaults.bool(forKey: "hasAskedForStar") }
        set { defaults.set(newValue, forKey: "hasAskedForStar") }
    }

    @ObservationIgnored var onChange: (@MainActor (Preferences) -> Void)?
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let values = Preferences(defaults)
        self.values = values
        strings = Self.strings(for: values)
    }

    private static func strings(for values: Preferences) -> Strings { Strings(values.language ?? .best()) }
}
