/// The one line the notch can show.
enum NotchContent: Equatable {
    case tip(emoji: String, message: String)
    case nudge(emoji: String, message: String)
    case countdown(emoji: String, message: String, remaining: Int, total: Int)
    case done(emoji: String, message: String)
    case starRequest

    /// Content of the same kind updates in place; a different kind cross-fades.
    var kind: Int {
        switch self {
        case .nudge: 0
        case .countdown: 1
        case .done: 2
        case .tip: 3
        case .starRequest: 4
        }
    }
}

struct NotchActions {
    var start: @MainActor () -> Void = {}
    var snooze: @MainActor (_ minutes: Int) -> Void = { _ in }
    var skip: @MainActor () -> Void = {}
    var openGitHub: @MainActor () -> Void = {}
    var closeStarRequest: @MainActor () -> Void = {}
}
