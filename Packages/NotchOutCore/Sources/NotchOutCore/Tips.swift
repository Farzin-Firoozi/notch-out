import Foundation

public enum TipType: String, Codable, CaseIterable, Sendable {
    case eye, micro, movement
    /// Praise at the end of a break.
    case done
}

public struct Tip: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var type: TipType
    public var emoji: String
    /// `{duration}` stands for the length of the break, which the user can change.
    public var text: String
    /// Shown next to the countdown. Only eye and movement tips have one.
    public var short: String?

    public init(id: String, type: TipType, emoji: String, text: String, short: String? = nil) {
        self.id = id
        self.type = type
        self.emoji = emoji
        self.text = text
        self.short = short
    }

    public func message(duration: TimeInterval) -> String {
        text.replacingOccurrences(of: "{duration}", with: Self.format(duration))
    }

    static func format(_ duration: TimeInterval) -> String {
        let seconds = Int(duration.rounded())
        if seconds < 60 { return "\(seconds)s" }
        return seconds % 60 == 0 ? "\(seconds / 60) min" : "\(seconds / 60) min \(seconds % 60)s"
    }
}

/// Hands out tips in random order. Every tip of a type is used before any repeats, and the same
/// tip never comes twice in a row.
public struct TipsProvider {
    private let tips: [TipType: [Tip]]
    private var queues: [TipType: [Tip]] = [:]
    private var last: [TipType: Tip.ID] = [:]
    private var rng: any RandomNumberGenerator

    public init(tips: [Tip], rng: any RandomNumberGenerator = SystemRandomNumberGenerator()) {
        self.tips = Dictionary(grouping: tips, by: \.type)
        self.rng = rng
    }

    /// The tips shipped with the app.
    public static func bundledTips() throws -> [Tip] {
        guard let url = Bundle.module.url(forResource: "Tips", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode([Tip].self, from: Data(contentsOf: url))
    }

    /// `nil` only when there are no tips of that type.
    public mutating func next(_ type: TipType) -> Tip? {
        if queues[type, default: []].isEmpty {
            var queue = tips[type, default: []].shuffled(using: &rng)
            // Tips are taken from the end.
            if queue.count > 1, queue.last?.id == last[type] { queue.swapAt(0, queue.count - 1) }
            queues[type] = queue
        }
        guard let tip = queues[type]?.popLast() else { return nil }
        last[type] = tip.id
        return tip
    }
}
