import Foundation

/// A countdown the user starts by hand. It runs apart from the breaks, on a clock that keeps running during sleep.
public struct OneOffTimer: Equatable, Sendable {
    public let duration: TimeInterval
    private let endsAt: TimeInterval

    public init(duration: TimeInterval, now: TimeInterval) {
        self.duration = duration
        endsAt = now + duration
    }

    public func remaining(now: TimeInterval) -> TimeInterval { max(0, endsAt - now) }

    public func isDone(now: TimeInterval) -> Bool { now >= endsAt }

    /// The minutes someone typed, in the digits of any language. `nil` without a number.
    public static func minutes(from text: String) -> Int? {
        let digits = text.compactMap(\.wholeNumberValue).filter { $0 < 10 }
        guard !digits.isEmpty else { return nil }
        // Longer numbers are past the limit anyway, and could overflow.
        let value = digits.prefix(6).reduce(0) { $0 * 10 + $1 }
        return min(max(value, Preferences.timerMinutesRange.lowerBound), Preferences.timerMinutesRange.upperBound)
    }
}
