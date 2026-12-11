import Foundation
import Testing
@testable import NotchOutCore

@Suite struct MorningTests {
    @Test(arguments: [
        // (day, hour, minute) to the day it ends at 05:00.
        (12, 14, 0, 13), (12, 23, 50, 13), (13, 0, 30, 13), (13, 3, 0, 14),
    ])
    func endsAtFiveInTheMorning(day: Int, hour: Int, minute: Int, endDay: Int) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Dubai")!
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)))
        let end = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: endDay, hour: 5)))
        #expect(calendar.nextMorning(after: start) == end)
    }
}
