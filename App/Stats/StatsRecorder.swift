import Foundation
import NotchOutCore
import Observation
import os

@MainActor @Observable
final class StatsRecorder {
    /// Only changes with breaks, not every active second, so the menu is not redrawn for nothing.
    private(set) var today = DayStats()
    @ObservationIgnored private var store: StatsStore
    @ObservationIgnored private let date: @MainActor () -> Date
    private static let log = Logger(subsystem: "io.github.farzin-firoozi.NotchOut", category: "stats")

    static let defaultFile = URL.applicationSupportDirectory.appending(path: "NotchOut/stats.json")

    init(file: URL = defaultFile, date: @escaping @MainActor () -> Date = { .now }) {
        store = StatsStore(file: file)
        self.date = date
        refresh()
    }

    func record(_ events: [BreakScheduler.Event]) {
        attempt { try store.record(events, at: date()) }
        refresh()
    }

    func save() {
        attempt { try store.save() }
    }

    var totalCompleted: Int { store.totalCompleted }

    func recentWeek() -> [(date: Date, stats: DayStats)] { store.recent(7, from: date()) }

    /// Also called without events, so the numbers start over at midnight.
    private func refresh() {
        var new = store.day(date())
        new.activeSeconds = (new.activeSeconds / 60).rounded(.down) * 60
        if new != today { today = new }
    }

    /// Losing a number is not worth bothering the user about.
    private func attempt(_ work: () throws -> Void) {
        do { try work() } catch { Self.log.error("Could not save stats: \(error.localizedDescription)") }
    }
}
