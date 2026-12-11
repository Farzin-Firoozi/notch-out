/// The one line the notch can show.
enum NotchContent: Equatable {
    case nudge(emoji: String, message: String)
    case countdown(emoji: String, message: String, remaining: Int, total: Int)
    case done

    /// Content of the same kind updates in place; a different kind cross-fades.
    var kind: Int {
        switch self {
        case .nudge: 0
        case .countdown: 1
        case .done: 2
        }
    }
}

struct NotchActions {
    var start: @MainActor () -> Void = {}
    var snooze: @MainActor () -> Void = {}
}
