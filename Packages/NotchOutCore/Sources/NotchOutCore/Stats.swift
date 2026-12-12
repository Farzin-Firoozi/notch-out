import Foundation

public struct DayStats: Codable, Equatable, Sendable {
    public var completed = 0
    public var skipped = 0
    public var snoozed = 0
    public var ignored = 0
    public var activeSeconds: TimeInterval = 0

    public init() {}

    mutating func record(_ event: BreakScheduler.Event) {
        switch event {
        case .active(let seconds): activeSeconds += seconds
        case .completed: completed += 1
        case .skipped: skipped += 1
        case .snoozed: snoozed += 1
        case .ignored: ignored += 1
        }
    }
}

/// Daily numbers, keyed by local calendar day. Kept in one small JSON file on this Mac.
public struct StatsStore {
    static let daysKept = 366
    /// Active time changes every second, so it is written at most this often.
    static let saveInterval: TimeInterval = 60

    public private(set) var days: [String: DayStats] = [:]
    private let file: URL
    private let calendar: Calendar
    private var lastSave: Date?
    private var isDirty = false

    public init(file: URL, calendar: Calendar = .autoupdatingCurrent) {
        self.file = file
        self.calendar = calendar
        guard let data = try? Data(contentsOf: file) else { return }
        do {
            days = try JSONDecoder().decode([String: DayStats].self, from: data)
        } catch {
            // Keep the unreadable file instead of writing over it.
            let backup = file.deletingPathExtension().appendingPathExtension("unreadable.json")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.moveItem(at: file, to: backup)
        }
    }

    public mutating func record(_ events: [BreakScheduler.Event], at date: Date) throws {
        guard !events.isEmpty else { return }
        for event in events { days[key(date), default: DayStats()].record(event) }
        isDirty = true
        let onlyActiveTime = events.allSatisfy { if case .active = $0 { true } else { false } }
        if onlyActiveTime, let lastSave, abs(date.timeIntervalSince(lastSave)) < Self.saveInterval { return }
        // Set first, so a full disk is not retried every second.
        lastSave = date
        try save()
    }

    public mutating func save() throws {
        guard isDirty else { return }
        if days.count > Self.daysKept {
            for key in days.keys.sorted().dropLast(Self.daysKept) { days[key] = nil }
        }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(days).write(to: file, options: .atomic)
        isDirty = false
    }

    public func day(_ date: Date) -> DayStats { days[key(date)] ?? DayStats() }

    public var totalCompleted: Int { days.values.reduce(0) { $0 + $1.completed } }

    /// The last days, newest first, including days without any use.
    public func recent(_ count: Int, from date: Date) -> [(date: Date, stats: DayStats)] {
        (0..<count).compactMap { calendar.date(byAdding: .day, value: -$0, to: date) }.map { ($0, day($0)) }
    }

    private func key(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
