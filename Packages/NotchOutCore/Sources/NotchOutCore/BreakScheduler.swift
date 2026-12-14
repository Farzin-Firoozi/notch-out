import Foundation

public enum BreakKind: String, Codable, Sendable {
    case eye, movement
}

/// A reason to hold a nudge back for now.
public enum Interruption: String, CaseIterable, Codable, Sendable {
    case typing, fullscreen, microphone, meetingApp
}

/// What the user is doing at one tick.
public struct Activity: Equatable, Sendable {
    /// Seconds since the last keyboard or mouse input.
    public var idle: TimeInterval
    /// Locked, asleep, screen saver running, or another user's session in front.
    public var isAway: Bool
    /// An app keeps the display awake, as during a video or call, so no input does not mean no one is watching.
    public var isDisplayKeptAwake: Bool

    public init(idle: TimeInterval = 0, isAway: Bool = false, isDisplayKeptAwake: Bool = false) {
        self.idle = idle
        self.isAway = isAway
        self.isDisplayKeptAwake = isDisplayKeptAwake
    }
}

public struct SchedulerSettings: Equatable, Sendable {
    public var eyeInterval: TimeInterval = 20 * 60
    public var eyeDuration: TimeInterval = 20
    public var movementInterval: TimeInterval = 60 * 60
    public var movementDuration: TimeInterval = 2 * 60
    public var microTips = true
    /// Without input for this long, time stops counting.
    public var idleThreshold: TimeInterval = 60
    /// Resting this long restarts the eye timer.
    public var eyeRest: TimeInterval = 5 * 60
    /// Resting this long restarts the movement timer too.
    public var movementRest: TimeInterval = 10 * 60
    /// Interruptions that hold a nudge back for as long as they last, without the usual limit.
    public var neverDuring: Set<Interruption> = []

    public init() {}

    func interval(_ kind: BreakKind) -> TimeInterval { kind == .eye ? eyeInterval : movementInterval }
    func duration(_ kind: BreakKind) -> TimeInterval { kind == .eye ? eyeDuration : movementDuration }
}

/// Decides when to nudge. A pure state machine: it only knows the times and activity passed in,
/// so tests can run hours of use in an instant.
///
/// Times are seconds on a clock that keeps running during sleep.
public struct BreakScheduler {
    public enum Phase: Equatable, Sendable {
        case working
        case tip(Tip, until: TimeInterval)
        case nudge(BreakKind, Tip, until: TimeInterval)
        case onBreak(BreakKind, Tip, endsAt: TimeInterval, duration: TimeInterval)
        case done(Tip?, until: TimeInterval)
        case starRequest(until: TimeInterval)
    }

    public enum Event: Equatable, Sendable {
        case active(TimeInterval)
        case completed(BreakKind)
        case snoozed(BreakKind)
        case skipped(BreakKind)
        case ignored(BreakKind)
    }

    static let nudgeTimeout: TimeInterval = 8
    public static let tipTimeout: TimeInterval = 6
    static let doneTimeout: TimeInterval = 2
    static let starRequestTimeout: TimeInterval = 12
    static let retryAfterIgnore: TimeInterval = 5 * 60
    static let recheckDelay: TimeInterval = 30
    static let maxDelay: TimeInterval = 10 * 60
    static let minTimeBetweenTips: TimeInterval = 20 * 60
    /// Ticks come every second. A longer gap means the Mac slept, so it counts as rest.
    static let maxTickGap: TimeInterval = 5

    public private(set) var phase: Phase = .working
    public private(set) var pausedUntil: TimeInterval?
    /// Active seconds left until each break is due.
    public private(set) var eyeRemaining: TimeInterval
    public private(set) var movementRemaining: TimeInterval
    public private(set) var settings: SchedulerSettings

    private var tips: TipsProvider
    private var rng: any RandomNumberGenerator
    private var lastTick: TimeInterval?
    private var awayFor: TimeInterval = 0
    /// When the user was last watching without input. Input idle time from before then is not rest.
    private var lastWatching: TimeInterval?
    /// Show the micro tip when this much of the eye interval is left.
    private var tipAt: TimeInterval?
    private var lastTipTime: TimeInterval?
    private var dueSince: TimeInterval?
    private var nextCheck: TimeInterval = 0

    public init(
        settings: SchedulerSettings = SchedulerSettings(),
        tips: TipsProvider,
        rng: any RandomNumberGenerator = SystemRandomNumberGenerator()
    ) {
        self.settings = settings
        self.tips = tips
        self.rng = rng
        eyeRemaining = settings.eyeInterval
        movementRemaining = settings.movementInterval
        planTip()
    }

    /// Active seconds until the next break.
    public var nextBreakIn: TimeInterval { max(0, min(eyeRemaining, movementRemaining)) }

    // MARK: Ticking

    /// - Parameters:
    ///   - isHeld: the user has a menu open over the line. Nothing new is offered, and what is
    ///     already there does not run out.
    ///   - interruptions: everything that speaks against a nudge right now. Only called when one
    ///     is due, as finding out can be costly.
    public mutating func tick(
        now: TimeInterval, activity: Activity, isHeld: Bool = false, interruptions: () -> Set<Interruption> = { [] }
    ) -> [Event] {
        let elapsed = max(0, now - (lastTick ?? now))
        lastTick = now
        if isHeld { extendOffer(by: elapsed) }

        if let pausedUntil {
            guard now >= pausedUntil else {
                // A tip or break asked for during the pause still has to end.
                return finishPhase(now: now)
            }
            resume()
        }

        let slept = elapsed > Self.maxTickGap
        let isAway = activity.isAway || slept
        awayFor = isAway ? awayFor + elapsed : 0

        let wasOnBreak = if case .onBreak = phase { true } else { false }
        // Nobody saw it, so it was not ignored. A break that is still due is offered again on return.
        if isAway, !wasOnBreak { phase = .working }
        var events = finishPhase(now: now)
        // No praise for an empty chair.
        if isAway, case .done = phase { phase = .working }

        if activity.isDisplayKeptAwake, !isAway { lastWatching = now }
        let idle = min(activity.idle, lastWatching.map { now - $0 } ?? .infinity)
        let rest = max(awayFor, idle)
        if rest >= settings.eyeRest { restart(.eye) }
        if rest >= settings.movementRest { restart(.movement) }

        // Time spent on a break is not work.
        if wasOnBreak { return events }
        guard !isAway, idle < settings.idleThreshold else { return events }

        eyeRemaining -= elapsed
        movementRemaining -= elapsed
        if elapsed > 0 { events.append(.active(elapsed)) }

        if phase == .working, !isHeld { offer(now: now, interruptions: interruptions) }
        return events
    }

    private mutating func extendOffer(by time: TimeInterval) {
        switch phase {
        case .nudge(let kind, let tip, let until): phase = .nudge(kind, tip, until: until + time)
        case .tip(let tip, let until): phase = .tip(tip, until: until + time)
        case .starRequest(let until): phase = .starRequest(until: until + time)
        case .working, .onBreak, .done: break
        }
    }

    private mutating func finishPhase(now: TimeInterval) -> [Event] {
        switch phase {
        case .nudge(let kind, _, let until) where now >= until:
            phase = .working
            postpone(kind, by: Self.retryAfterIgnore)
            return [.ignored(kind)]
        case .onBreak(let kind, _, _, _) where remaining(now: now) == 0:
            phase = .done(tips.next(.done), until: now + Self.doneTimeout)
            restart(kind)
            // A walk rests the eyes too.
            if kind == .movement { restart(.eye) }
            return [.completed(kind)]
        case .tip(_, let until) where now >= until, .done(_, let until) where now >= until,
             .starRequest(let until) where now >= until:
            phase = .working
            return []
        default:
            return []
        }
    }

    private mutating func offer(now: TimeInterval, interruptions: () -> Set<Interruption>) {
        let due: BreakKind? = movementRemaining <= 0 ? .movement : eyeRemaining <= 0 ? .eye : nil
        guard let due else {
            dueSince = nil
            offerTip(now: now, interruptions: interruptions)
            return
        }

        let since = dueSince ?? now
        if dueSince == nil {
            dueSince = now
            nextCheck = now
        }
        guard now >= nextCheck else { return }
        let reasons = interruptions()
        let blocking = now - since < Self.maxDelay ? reasons : reasons.intersection(settings.neverDuring)
        guard blocking.isEmpty else {
            // A pause in typing is short, so look for it every tick.
            nextCheck = blocking == [.typing] ? now : now + Self.recheckDelay
            return
        }
        guard let tip = tips.next(due == .eye ? .eye : .movement) else { return }
        dueSince = nil
        phase = .nudge(due, tip, until: now + Self.nudgeTimeout)
    }

    /// Tips are extras: one that would interrupt is dropped, not delayed.
    private mutating func offerTip(now: TimeInterval, interruptions: () -> Set<Interruption>) {
        guard let tipAt, eyeRemaining <= tipAt else { return }
        self.tipAt = nil
        if let lastTipTime, now - lastTipTime < Self.minTimeBetweenTips { return }
        guard settings.microTips, interruptions().isEmpty, let tip = tips.next(.micro) else { return }
        lastTipTime = now
        phase = .tip(tip, until: now + Self.tipTimeout)
    }

    /// Whole seconds left in the current break.
    public func remaining(now: TimeInterval) -> Int {
        guard case .onBreak(_, _, let endsAt, _) = phase else { return 0 }
        return max(0, Int((endsAt - now).rounded()))
    }

    // MARK: User actions

    /// Starts the offered break. Without one, starts the wanted kind, or whichever is due, else an eye break.
    public mutating func startBreak(now: TimeInterval, kind wanted: BreakKind? = nil) {
        let kind: BreakKind
        let tip: Tip
        switch phase {
        case .onBreak: return
        case .nudge(let offered, let offeredTip, _): (kind, tip) = (offered, offeredTip)
        default:
            let due = wanted ?? (movementRemaining <= 0 ? .movement : .eye)
            guard let next = tips.next(due == .movement ? .movement : .eye) else { return }
            (kind, tip) = (due, next)
        }
        pausedUntil = nil
        dueSince = nil
        let duration = settings.duration(kind)
        phase = .onBreak(kind, tip, endsAt: now + duration, duration: duration)
    }

    /// Shows a tip on request, or swaps the one on screen. Ignored during a nudge or break.
    /// - Parameter tip: a random one when `nil`.
    /// - Returns: whether it is shown now.
    @discardableResult
    public mutating func showTip(_ tip: Tip? = nil, for duration: TimeInterval = tipTimeout, now: TimeInterval) -> Bool {
        switch phase {
        case .working, .tip, .done, .starRequest: break
        case .nudge, .onBreak: return false
        }
        guard let shown = tip ?? tips.next(.micro) else { return false }
        // A given line is no tip, so it does not hold back the next one.
        if tip == nil { lastTipTime = now }
        phase = .tip(shown, until: now + duration)
        return true
    }

    /// Asks for a star on GitHub. Only when nothing else is on screen.
    /// - Returns: whether it is shown now.
    public mutating func requestStar(now: TimeInterval) -> Bool {
        guard phase == .working, pausedUntil == nil else { return false }
        phase = .starRequest(until: now + Self.starRequestTimeout)
        return true
    }

    public mutating func closeStarRequest() {
        if case .starRequest = phase { phase = .working }
    }

    public mutating func snooze(for delay: TimeInterval) -> [Event] {
        guard case .nudge(let kind, _, _) = phase else { return [] }
        phase = .working
        postpone(kind, by: delay)
        return [.snoozed(kind)]
    }

    /// Skips the offered break, or ends the running one early.
    public mutating func skip() -> [Event] {
        let kind: BreakKind
        switch phase {
        case .nudge(let offered, _, _): kind = offered
        case .onBreak(let running, _, _, _): kind = running
        default: return []
        }
        phase = .working
        postpone(kind, by: settings.interval(kind))
        return [.skipped(kind)]
    }

    public mutating func pause(until time: TimeInterval) {
        phase = .working
        pausedUntil = time
    }

    /// Starts over with full intervals.
    public mutating func resume() {
        pausedUntil = nil
        restart(.eye)
        restart(.movement)
    }

    /// Keeps the time already worked when an interval changes.
    public mutating func apply(_ new: SchedulerSettings) {
        let old = settings
        settings = new
        // Only then: a snooze can be longer than the interval and must survive other changes.
        if new.eyeInterval != old.eyeInterval {
            eyeRemaining = min(new.eyeInterval, eyeRemaining + new.eyeInterval - old.eyeInterval)
            planTip()
        }
        if new.movementInterval != old.movementInterval {
            movementRemaining = min(new.movementInterval, movementRemaining + new.movementInterval - old.movementInterval)
        }
    }

    // MARK: Timers

    private mutating func restart(_ kind: BreakKind) {
        dueSince = nil
        switch kind {
        case .eye:
            eyeRemaining = settings.eyeInterval
            planTip()
        case .movement:
            movementRemaining = settings.movementInterval
        }
    }

    private mutating func postpone(_ kind: BreakKind, by delay: TimeInterval) {
        dueSince = nil
        switch kind {
        case .eye:
            eyeRemaining = delay
            if delay >= settings.eyeInterval { planTip() }
        case .movement:
            movementRemaining = delay
            // Otherwise an eye break that was due as well would pop up right after "not now".
            eyeRemaining = max(eyeRemaining, min(delay, Self.retryAfterIgnore))
        }
    }

    private mutating func planTip() {
        tipAt = settings.eyeInterval * Double.random(in: 0.3...0.7, using: &rng)
    }
}
