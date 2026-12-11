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
            onChange?(values)
        }
    }

    @ObservationIgnored var onChange: (@MainActor (Preferences) -> Void)?
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        values = Preferences(defaults)
    }
}
