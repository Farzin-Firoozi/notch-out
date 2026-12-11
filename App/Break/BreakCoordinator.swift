import AppKit
import NotchOutCore
import Observation

/// Runs the scheduler once a second and shows its state in the notch and the menu.
@MainActor @Observable
final class BreakCoordinator {
    struct Status: Equatable {
        enum Mode: Equatable { case working, nudge, onBreak, paused }
        var mode: Mode = .working
        /// Shown instead of the two countdowns.
        var title: String?
        var smallBreak = ""
        var longBreak = ""
    }

    /// What the menu bar icon shows. Apart from `Status`, which changes every second, so the icon
    /// is only redrawn when it looks different.
    struct Icon: Equatable {
        var isPaused = false
        /// `nil` when hidden in the settings or not counting down.
        var minutesLeft: Int?
    }

    /// Everything the coordinator learns from or does to the Mac, so tests can stand in for it.
    struct System {
        var now: @MainActor () -> TimeInterval
        var activity: @MainActor () -> Activity
        /// Which of the given interruptions are happening now, given the meeting apps.
        var interruptions: @MainActor (Set<Interruption>, [String]) -> Set<Interruption>
        var play: @MainActor (Chime) -> Void

        @MainActor static func live() -> System {
            let monitor = ActivityMonitor()
            monitor.start()
            let sounds = SoundPlayer()
            let interruptionGuard = InterruptionGuard()
            return System(
                now: monotonicNow, activity: { monitor.current() },
                interruptions: { interruptionGuard.current($0, meetingApps: $1) }, play: { sounds.play($0) }
            )
        }
    }

    private(set) var status = Status()
    private(set) var icon = Icon()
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
    @ObservationIgnored private var shown: NotchContent?

    /// - Parameter adjust: lets debug builds shorten the intervals.
    init(
        settings: AppSettings, stats: StatsRecorder, tips: TipsProvider, notch: NotchController, system: System,
        adjust: @escaping @MainActor (inout SchedulerSettings) -> Void = { _ in }
    ) {
        func schedulerSettings(_ values: Preferences) -> SchedulerSettings {
            var result = values.scheduler
            adjust(&result)
            return result
        }
        self.settings = settings
        self.stats = stats
        scheduler = BreakScheduler(settings: schedulerSettings(settings.values), tips: tips)
        self.notch = notch
        self.system = system
        notch.preference = settings.values.display
        notch.model.actions = NotchActions(
            start: { [weak self] in self?.startBreak() },
            snooze: { [weak self] minutes in self?.snooze(minutes: minutes) },
            skip: { [weak self] in self?.skip() }
        )
        settings.onChange = { [weak self] values in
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
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) else { return }
        pause(for: tomorrow.timeIntervalSinceNow)
    }

    func resume() {
        scheduler.resume()
        render()
    }

    // MARK: Updating

    func tick() {
        var reasons: Set<Interruption>?
        let values = settings.values
        var activity = system.activity()
        if !values.countsPassiveTime { activity.isDisplayKeptAwake = false }
        let events = scheduler.tick(now: system.now(), activity: activity) {
            let found = system.interruptions(values.holding, values.meetingApps)
            reasons = found
            return found
        }
        stats.record(events)
        #if DEBUG
        let held = reasons ?? (scheduler.nextBreakIn > 0 ? [] : heldBackBy)
        if held != heldBackBy { heldBackBy = held }
        #endif
        render()
    }

    private func playChime(for content: NotchContent?) {
        let chime: Chime? = switch content {
        case .nudge: .nudge
        case .done: .success
        case .tip: .tip
        case .countdown, nil: nil
        }
        guard settings.values.sound, let chime else { return }
        // Nudges can show during a call or film, and a break can be taken in one. Stay silent,
        // even when the user chose not to hold nudges back.
        if system.interruptions([.fullscreen, .microphone, .meetingApp], settings.values.meetingApps).isEmpty {
            system.play(chime)
        }
    }

    private func render() {
        let content = NotchContent(scheduler, now: system.now())
        if content != shown {
            // A countdown changes every second, so compare kinds. Every new tip gets its chime.
            let isNewTip = if case .tip = content { true } else { false }
            if isNewTip || content?.kind != shown?.kind { playChime(for: content) }
            shown = content
            if let content { notch.show(content) } else { notch.hide() }
        }
        let newStatus = Status(scheduler, now: system.now())
        if newStatus != status { status = newStatus }
        let showsTime = settings.values.showsTimeInMenuBar && newStatus.mode == .working
        let newIcon = Icon(
            isPaused: newStatus.mode == .paused,
            minutesLeft: showsTime ? Int((scheduler.nextBreakIn / 60).rounded(.up)) : nil
        )
        if newIcon != icon { icon = newIcon }
    }
}

extension NotchContent {
    /// `nil` when the notch should be closed.
    init?(_ scheduler: BreakScheduler, now: TimeInterval) {
        switch scheduler.phase {
        case .working:
            return nil
        case .tip(let tip, _):
            self = .tip(emoji: tip.emoji, message: tip.text)
        case .nudge(let kind, let tip, _):
            let duration = kind == .eye ? scheduler.settings.eyeDuration : scheduler.settings.movementDuration
            self = .nudge(emoji: tip.emoji, message: tip.message(duration: duration))
        case .onBreak(_, let tip, _, let duration):
            self = .countdown(
                emoji: tip.emoji, message: tip.short ?? tip.text,
                remaining: scheduler.remaining(now: now), total: Int(duration)
            )
        case .done(let tip, _):
            self = .done(emoji: tip?.emoji ?? "✓", message: tip?.text ?? "Nice")
        }
    }
}

extension BreakCoordinator.Status {
    init(_ scheduler: BreakScheduler, now: TimeInterval) {
        if let pausedUntil = scheduler.pausedUntil {
            self.init(mode: .paused, title: "Paused, resumes in \(Self.clock(pausedUntil - now))")
            return
        }
        switch scheduler.phase {
        case .nudge:
            self.init(mode: .nudge, title: "Time for a break")
        case .onBreak:
            self.init(mode: .onBreak, title: "On a break")
        case .working, .tip, .done:
            self.init(
                mode: .working,
                smallBreak: "Small break \(Self.due(scheduler.eyeRemaining))",
                longBreak: "Long break \(Self.due(scheduler.movementRemaining))"
            )
        }
    }

    private static func due(_ left: TimeInterval) -> String {
        left > 0 ? "in \(clock(left))" : "due, waiting for a good moment"
    }

    static func clock(_ time: TimeInterval) -> String {
        let seconds = max(0, Int(time.rounded(.up)))
        let (hours, minutes) = (seconds / 3600, seconds / 60 % 60)
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds % 60)
            : String(format: "%02d:%02d", minutes, seconds % 60)
    }
}
