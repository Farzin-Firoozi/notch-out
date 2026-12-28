import AppKit
import NotchOutCore
import Observation

/// Runs the scheduler once a second and shows its state in the notch and the menu.
@MainActor @Observable
final class BreakCoordinator {
    struct Status: Equatable {
        enum Mode: Equatable { case working, nudge, onBreak, paused }
        var mode: Mode = .working
        /// While paused, the time left.
        var resumesIn: String?
        var small = Countdown()
        var long = Countdown()
        /// The timer the user started, if any.
        var timer: Countdown?
        /// While the notch is turned off, the time left.
        var notchReturnsIn: String?

        struct Countdown: Equatable {
            var text = ""
            /// How much of the interval has passed.
            var fraction = 0.0
            var isDue = false
        }
    }

    /// What the menu bar icon shows. Apart from `Status`, which changes every second, so the icon
    /// is only redrawn when it looks different.
    struct Icon: Equatable {
        var isPaused = false
        /// `nil` when hidden in the settings or not counting down.
        var timeLeft: String?
    }

    /// Everything the coordinator learns from or does to the Mac, so tests can stand in for it.
    struct System {
        var now: @MainActor () -> TimeInterval
        var activity: @MainActor () -> Activity
        /// Which of the given interruptions are happening now, given the meeting apps.
        var interruptions: @MainActor (Set<Interruption>, [String]) -> Set<Interruption>
        var play: @MainActor (Chime) -> Void
        var open: @MainActor (URL) -> Void

        @MainActor static func live() -> System {
            let monitor = ActivityMonitor()
            monitor.start()
            let sounds = SoundPlayer()
            let interruptionGuard = InterruptionGuard()
            return System(
                now: monotonicNow, activity: { monitor.current() },
                interruptions: { interruptionGuard.current($0, meetingApps: $1) }, play: { sounds.play($0) },
                open: { NSWorkspace.shared.open($0) }
            )
        }
    }

    static let gitHubPage = URL(string: "https://github.com/Farzin-Firoozi/notch-out")!
    /// Taken breaks before the app asks for a star, so only people who use it are asked.
    static let breaksBeforeStarRequest = 10
    static let greetingTimeout: TimeInterval = 4
    /// Longer than a tip, because the user is waiting for it.
    static let timerDoneTimeout: TimeInterval = 15
    /// How long after a break it may still ask.
    private static let starRequestWindow: TimeInterval = 5 * 60
    /// Input this recent means someone is there. Longer than the pause that ends typing, shorter than any break.
    private static let presentIdle: TimeInterval = 8

    private(set) var status = Status()
    private(set) var icon = Icon() {
        didSet { onIconChange?(icon) }
    }
    @ObservationIgnored var onIconChange: (@MainActor (Icon) -> Void)?
    /// The user turned the notch off for a while, so it takes no clicks and does not swell. Breaks go on.
    @ObservationIgnored private(set) var isNotchOff = false {
        didSet { if isNotchOff != oldValue { onNotchOffChange?(isNotchOff) } }
    }
    @ObservationIgnored var onNotchOffChange: (@MainActor (Bool) -> Void)?
    /// The menu covers the line, so the line waits until the menu closes.
    @ObservationIgnored var isMenuOpen = false {
        didSet { if isMenuOpen != oldValue { render() } }
    }
    let settings: AppSettings
    let stats: StatsRecorder
    #if DEBUG
    /// Why a due nudge is being held back, to check the smart pause rules by hand.
    private(set) var heldBackBy: Set<Interruption> = []
    #endif

    @ObservationIgnored private var scheduler: BreakScheduler
    @ObservationIgnored private let notch: NotchController
    @ObservationIgnored private let system: System
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var oneOffTimer: OneOffTimer?
    @ObservationIgnored private var notchOffTimer: OneOffTimer?
    /// It is done and was announced, but nobody seemed to be there.
    @ObservationIgnored private var hasTimerRung = false
    /// Keeps App Nap from stretching the timer, which would look like sleep. The Mac may still sleep.
    @ObservationIgnored private var noAppNap: NSObjectProtocol?
    @ObservationIgnored private var menuObservers: [NSObjectProtocol] = []
    /// Set while the right-click menu of the Snooze button is up.
    @ObservationIgnored private var isContextMenuOpen = false
    @ObservationIgnored private var lastCompletion: TimeInterval?
    /// The line as it should be, and as it is on screen.
    @ObservationIgnored private var current: NotchContent?
    @ObservationIgnored private(set) var shown: NotchContent?

    /// - Parameter adjust: lets debug builds shorten the intervals.
    init(
        settings: AppSettings, stats: StatsRecorder, tips: [Tip], notch: NotchController, system: System,
        adjust: @escaping @MainActor (inout SchedulerSettings) -> Void = { _ in }
    ) {
        func schedulerSettings(_ values: Preferences) -> SchedulerSettings {
            var result = values.scheduler
            adjust(&result)
            return result
        }
        self.settings = settings
        self.stats = stats
        scheduler = BreakScheduler(settings: schedulerSettings(settings.values), tips: TipsProvider(tips: tips))
        self.notch = notch
        self.system = system
        notch.preference = settings.values.display
        notch.model.strings = { settings.strings }
        notch.model.glow = { settings.values.glow }
        notch.model.actions = NotchActions(
            start: { [weak self] in self?.startBreak() },
            snooze: { [weak self] minutes in self?.snooze(minutes: minutes) },
            skip: { [weak self] in self?.skip() },
            openGitHub: { [weak self] in self?.openGitHub() },
            closeStarRequest: { [weak self] in self?.closeStarRequest() }
        )
        settings.onChange { [weak self] values in
            guard let self else { return }
            scheduler.apply(schedulerSettings(values))
            if self.notch.preference != values.display { self.notch.preference = values.display }
            render()
        }
    }

    func start() {
        guard timer == nil else { return }
        notch.start()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 0.1
        // Common modes keep it running while the menu is open.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        noAppNap = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "Counting screen time"
        )
        for (name, isOpen) in [(NSMenu.didBeginTrackingNotification, true), (NSMenu.didEndTrackingNotification, false)] {
            menuObservers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.isContextMenuOpen = isOpen }
            })
        }
        tick()
    }

    // MARK: Actions

    /// Starts the offered break, or the given kind when none is offered.
    func startBreak(_ kind: BreakKind? = nil) {
        scheduler.startBreak(now: system.now(), kind: kind)
        render()
    }

    func showTip() {
        scheduler.showTip(now: system.now())
        render()
    }

    /// Says hello in the language that was just chosen.
    func greet() {
        let text = settings.strings("Hello! I'll look out for your eyes")
        scheduler.showTip(Tip(id: "hello", type: .micro, emoji: "👋", text: text), for: Self.greetingTimeout, now: system.now())
        render()
    }

    func startTimer(minutes: Int) {
        oneOffTimer = OneOffTimer(duration: TimeInterval(minutes * 60), now: system.now())
        hasTimerRung = false
        render()
    }

    func cancelTimer() {
        oneOffTimer = nil
        render()
    }

    func snooze(minutes: Int) {
        stats.record(scheduler.snooze(for: TimeInterval(minutes * 60)))
        render()
    }

    func skip() {
        stats.record(scheduler.skip())
        render()
    }

    func pause(for duration: TimeInterval) {
        scheduler.pause(until: system.now() + duration)
        render()
    }

    func pauseUntilTomorrow() {
        pause(for: Calendar.current.nextMorning(after: .now).timeIntervalSinceNow)
    }

    func resume() {
        scheduler.resume()
        render()
    }

    func turnOffNotch(for duration: TimeInterval) {
        notchOffTimer = OneOffTimer(duration: duration, now: system.now())
        render()
    }

    func turnOffNotchUntilTomorrow() {
        turnOffNotch(for: Calendar.current.nextMorning(after: .now).timeIntervalSinceNow)
    }

    func turnOnNotch() {
        notchOffTimer = nil
        render()
    }

    func openGitHub() {
        // Whoever has been there does not need to be asked.
        settings.hasAskedForStar = true
        system.open(Self.gitHubPage)
        closeStarRequest()
    }

    func closeStarRequest() {
        scheduler.closeStarRequest()
        render()
    }

    /// Shows the line asking for a star. Remembered at once, so it never comes back.
    func requestStar() {
        guard scheduler.requestStar(now: system.now()) else { return }
        settings.hasAskedForStar = true
        render()
    }

    // MARK: Updating

    func tick() {
        var reasons: Set<Interruption>?
        let values = settings.values
        var activity = system.activity()
        if !values.countsPassiveTime { activity.isDisplayKeptAwake = false }
        let events = scheduler.tick(now: system.now(), activity: activity, isHeld: isMenuOpen || isContextMenuOpen) {
            let found = system.interruptions(values.holding, values.meetingApps)
            reasons = found
            return found
        }
        stats.record(events)
        announceTimer(activity)
        requestStarIfEarned(events, idle: activity.isAway ? .infinity : activity.idle)
        #if DEBUG
        let held = reasons ?? (scheduler.nextBreakIn > 0 ? [] : heldBackBy)
        if held != heldBackBy { heldBackBy = held }
        #endif
        render()
    }

    /// The user asked for it, so smart pause does not hold it back. It only waits for another line or break
    /// to end, the menu to close, or the screen to be unlocked. It rings on time even if nobody touches the Mac,
    /// as they may hear it, and shows once more when they are back.
    private func announceTimer(_ activity: Activity) {
        guard let oneOffTimer, oneOffTimer.isDone(now: system.now()) else { return }
        guard !activity.isAway, !isMenuOpen, !isContextMenuOpen, !isAskingForStar else { return }
        let isSeen = activity.idle < Self.presentIdle || activity.isDisplayKeptAwake
        guard isSeen || !hasTimerRung else { return }
        let text = settings.strings("Your {duration} timer is done", ["duration": settings.strings.duration(oneOffTimer.duration)])
        let line = Tip(id: "timer", type: .micro, emoji: "⏰", text: text)
        guard scheduler.showTip(line, for: Self.timerDoneTimeout, now: system.now()) else { return }
        hasTimerRung = true
        if isSeen { self.oneOffTimer = nil }
    }

    private var isAskingForStar: Bool { if case .starRequest = scheduler.phase { true } else { false } }

    /// Soon after a break, once the user is back and nothing would be interrupted. Otherwise the
    /// next break gives another chance.
    private func requestStarIfEarned(_ events: [BreakScheduler.Event], idle: TimeInterval) {
        if events.contains(where: { if case .completed = $0 { true } else { false } }) { lastCompletion = system.now() }
        guard let lastCompletion else { return }
        guard !settings.hasAskedForStar, stats.totalCompleted >= Self.breaksBeforeStarRequest,
              system.now() - lastCompletion < Self.starRequestWindow
        else { return self.lastCompletion = nil }
        guard idle < Self.presentIdle, scheduler.phase == .working, !isMenuOpen, !isContextMenuOpen,
              system.interruptions(Set(Interruption.allCases), settings.values.meetingApps).isEmpty
        else { return }
        requestStar()
    }

    private func playChime(for content: NotchContent?) {
        let chime: Chime? = switch content {
        case .nudge: .nudge
        case .done: .success
        case .tip: .tip
        case .countdown, .starRequest, nil: nil
        }
        guard settings.values.sound, let chime else { return }
        // Nudges can show during a call or film, and a break can be taken in one. Stay silent,
        // even when the user chose not to hold nudges back.
        if system.interruptions([.fullscreen, .microphone, .meetingApp], settings.values.meetingApps).isEmpty {
            system.play(chime)
        }
    }

    private func render() {
        let strings = settings.strings
        let content = NotchContent(scheduler, now: system.now(), strings: strings)
        if content != current {
            // A countdown changes every second, so compare kinds. Every new tip gets its chime.
            let isNewTip = if case .tip = content { true } else { false }
            if isNewTip || content?.kind != current?.kind { playChime(for: content) }
            current = content
        }
        let visible = isMenuOpen ? nil : content
        if visible != shown {
            shown = visible
            if let visible { notch.show(visible) } else { notch.hide() }
        }
        var newStatus = Status(scheduler, now: system.now(), strings: strings)
        newStatus.timer = oneOffTimer.map {
            .init(left: $0.remaining(now: system.now()), of: $0.duration, strings: strings)
        }
        if let timer = notchOffTimer, timer.isDone(now: system.now()) { notchOffTimer = nil }
        newStatus.notchReturnsIn = notchOffTimer.map { strings.digits(Status.clock($0.remaining(now: system.now()))) }
        isNotchOff = notchOffTimer != nil
        if newStatus != status { status = newStatus }
        let showsTime = settings.values.showsTimeInMenuBar && newStatus.mode == .working
        let newIcon = Icon(
            isPaused: newStatus.mode == .paused,
            timeLeft: showsTime
                ? strings("{minutes}m", ["minutes": strings.number(Int((scheduler.nextBreakIn / 60).rounded(.up)))]) : nil
        )
        if newIcon != icon { icon = newIcon }
    }
}

extension NotchContent {
    /// `nil` when the notch should be closed. The scheduler keeps its tips in English.
    init?(_ scheduler: BreakScheduler, now: TimeInterval, strings: Strings) {
        switch scheduler.phase {
        case .working:
            return nil
        case .tip(let english, _):
            let tip = strings.tip(english)
            self = .tip(emoji: tip.emoji, message: tip.text)
        case .nudge(let kind, let english, _):
            let tip = strings.tip(english)
            let duration = kind == .eye ? scheduler.settings.eyeDuration : scheduler.settings.movementDuration
            self = .nudge(emoji: tip.emoji, message: tip.message(duration: strings.duration(duration)))
        case .onBreak(_, let english, _, let duration):
            let tip = strings.tip(english)
            self = .countdown(
                emoji: tip.emoji, message: tip.short ?? tip.text,
                remaining: scheduler.remaining(now: now), total: Int(duration)
            )
        case .done(let english, _):
            let tip = english.map(strings.tip)
            self = .done(emoji: tip?.emoji ?? "✓", message: tip?.text ?? "")
        case .starRequest:
            self = .starRequest
        }
    }
}

extension BreakCoordinator.Status {
    init(_ scheduler: BreakScheduler, now: TimeInterval, strings: Strings) {
        if let pausedUntil = scheduler.pausedUntil {
            self.init(mode: .paused, resumesIn: strings.digits(Self.clock(pausedUntil - now)))
            return
        }
        switch scheduler.phase {
        case .nudge:
            self.init(mode: .nudge)
        case .onBreak:
            self.init(mode: .onBreak)
        case .working, .tip, .done, .starRequest:
            self.init(
                mode: .working,
                small: Countdown(left: scheduler.eyeRemaining, of: scheduler.settings.eyeInterval, strings: strings),
                long: Countdown(
                    left: scheduler.movementRemaining, of: scheduler.settings.movementInterval, strings: strings
                )
            )
        }
    }

    static func clock(_ time: TimeInterval) -> String {
        let seconds = max(0, Int(time.rounded(.up)))
        let (hours, minutes) = (seconds / 3600, seconds / 60 % 60)
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds % 60)
            : String(format: "%02d:%02d", minutes, seconds % 60)
    }
}

extension BreakCoordinator.Status.Countdown {
    init(left: TimeInterval, of interval: TimeInterval, strings: Strings) {
        self.init(
            text: strings.digits(BreakCoordinator.Status.clock(left)),
            fraction: interval > 0 ? min(max(1 - left / interval, 0), 1) : 0,
            isDue: left <= 0
        )
    }
}
