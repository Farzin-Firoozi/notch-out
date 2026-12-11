import Foundation
import Testing
@testable import NotchOutCore

@Suite final class StatsTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "NotchOutStats-\(UUID())")
    private var file: URL { folder.appending(path: "nested/stats.json") }
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Dubai")!
        return calendar
    }()
    /// 23:00 on 12 December 2026 in Dubai.
    private let evening = Date(timeIntervalSince1970: 1_797_102_000)

    deinit { try? FileManager.default.removeItem(at: folder) }

    private func makeStore() -> StatsStore { StatsStore(file: file, calendar: calendar) }

    @Test func countsEachKindOfEventAndReloads() throws {
        var store = makeStore()
        try store.record(
            [.active(1), .completed(.eye), .completed(.movement), .skipped(.eye), .snoozed(.eye), .ignored(.eye)], at: evening
        )
        for today in [store.day(evening), makeStore().day(evening)] {
            #expect(today.completed == 2)
            #expect(today.skipped == 1)
            #expect(today.snoozed == 1)
            #expect(today.ignored == 1)
            #expect(today.activeSeconds == 1)
        }
    }

    @Test func daysChangeAtLocalMidnight() throws {
        var store = makeStore()
        try store.record([.completed(.eye)], at: evening)
        let nextMorning = evening.addingTimeInterval(2 * 3600)
        #expect(store.day(nextMorning) == DayStats())
        let week = store.recent(7, from: nextMorning)
        #expect(week.map(\.stats.completed) == [0, 1, 0, 0, 0, 0, 0])
    }

    @Test func activeTimeIsWrittenOnceAMinuteAndOnQuit() throws {
        var store = makeStore()
        for second in 0..<59 { try store.record([.active(1)], at: evening.addingTimeInterval(Double(second))) }
        #expect(makeStore().day(evening).activeSeconds == 1)
        try store.save()
        #expect(makeStore().day(evening).activeSeconds == 59)
    }

    @Test func anUnreadableFileIsKeptAside() throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: file)
        var store = makeStore()
        #expect(store.days.isEmpty)
        try store.record([.completed(.eye)], at: evening)
        let backup = file.deletingLastPathComponent().appending(path: "stats.unreadable.json")
        #expect(try String(contentsOf: backup, encoding: .utf8) == "broken")
        #expect(makeStore().day(evening).completed == 1)
    }

    @Test func oldDaysAreDropped() throws {
        var store = makeStore()
        for day in 0..<400 {
            try store.record([.completed(.eye)], at: evening.addingTimeInterval(Double(day) * 86400))
        }
        #expect(store.days.count == StatsStore.daysKept)
        #expect(store.day(evening) == DayStats())
    }
}
