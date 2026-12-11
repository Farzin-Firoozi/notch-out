import Foundation

extension Calendar {
    /// When "until tomorrow" ends: 5 in the morning, so late evenings are not cut off at midnight.
    /// At least four hours away, so it is a real pause even for night owls.
    public func nextMorning(after date: Date) -> Date {
        let earliest = date.addingTimeInterval(4 * 3600)
        return nextDate(after: earliest, matching: DateComponents(hour: 5, minute: 0), matchingPolicy: .nextTime)
            ?? date.addingTimeInterval(12 * 3600)
    }
}
