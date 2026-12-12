import Foundation

/// A version such as 1.2.3, or a release tag such as v1.2.3.
public struct AppVersion: Comparable, Sendable, CustomStringConvertible {
    public let major, minor, patch: Int

    /// `nil` for anything else, so an odd tag is never offered as an update.
    public init?(_ text: String) {
        let parts = (text.hasPrefix("v") ? text.dropFirst() : text[...]).split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy { ("0"..."9").contains($0) } }) else { return nil }
        let numbers = parts.compactMap { Int($0) }
        guard numbers.count == 3 else { return nil }
        (major, minor, patch) = (numbers[0], numbers[1], numbers[2])
    }

    public var description: String { "\(major).\(minor).\(patch)" }

    public static func < (a: AppVersion, b: AppVersion) -> Bool {
        (a.major, a.minor, a.patch) < (b.major, b.minor, b.patch)
    }
}

/// When to look for a new version without being asked.
public enum UpdateSchedule {
    public static let interval: TimeInterval = 7 * 24 * 60 * 60
    /// The first look waits a day, so there is time to turn it off before anything is sent.
    public static let firstDelay: TimeInterval = 24 * 60 * 60

    public static let retryDelay: TimeInterval = 24 * 60 * 60

    public static func isDue(next: Date, now: Date) -> Bool {
        // A date further away than one interval means the clock was changed.
        now >= next || next.timeIntervalSince(now) > interval
    }
}
