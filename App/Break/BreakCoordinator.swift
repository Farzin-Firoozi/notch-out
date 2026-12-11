import AppKit
import NotchOutCore
import Observation

/// Runs the scheduler once a second and shows its state in the notch and the menu.
@MainActor @Observable
final class BreakCoordinator {
    struct Status: Equatable {
        enum Mode: Equatable { case working, nudge, onBreak, paused }
        var mode: Mode = .working
        var title = ""
    }

    private(set) var status = Status()
    var isSoundOn: Bool {
        didSet { UserDefaults.standard.set(isSoundOn, forKey: Self.soundKey) }
    }
    #if DEBUG
    /// Why a due nudge is being held back, to check the smart pause rules by hand.
    private(set) var heldBackBy: Interruption?
    #endif

    private static let soundKey = "soundEnabled"
    @ObservationIgnored private let sounds = SoundPlayer()
    @ObservationIgnored private var scheduler: BreakScheduler
    @ObservationIgnored private let notch: NotchController
    @ObservationIgnored private let monitor = ActivityMonitor()
    @ObservationIgnored private let interruptions = InterruptionGuard()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var shown: NotchContent?

    init(scheduler: BreakScheduler, notch: NotchController) {
        self.scheduler = scheduler
        self.notch = notch
        isSoundOn = UserDefaults.standard.object(forKey: Self.soundKey) as? Bool ?? true
        notch.model.actions = NotchActions(
            start: { [weak self] in self?.startBreak() },
            snooze: { [weak self] minutes in self?.snooze(minutes: minutes) },
            skip: { [weak self] in self?.skip() }
        )
    }

    func start() {
        guard timer == nil else { return }
        monitor.start()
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

    func startBreak() {
        scheduler.startBreak(now: monotonicNow())
        render()
    }

    func showTip() {
        scheduler.showTip(now: monotonicNow())
        render()
    }

    func snooze(minutes: Int) {
        _ = scheduler.snooze(for: TimeInterval(minutes * 60))
        render()
    }

    func skip() {
        _ = scheduler.skip()
        render()
    }

    func pause(for duration: TimeInterval) {
        scheduler.pause(until: monotonicNow() + duration)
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

    private func tick() {
        var reason: Interruption?
        var asked = false
        _ = scheduler.tick(now: monotonicNow(), activity: monitor.current()) {
            asked = true
            reason = interruptions.current()
            return reason
        }
        #if DEBUG
        if asked || scheduler.nextBreakIn > 0 { heldBackBy = reason }
        #endif
        render()
    }

    private func playChime(for content: NotchContent?) {
        guard isSoundOn else { return }
        switch content {
        case .nudge:
            // Overdue nudges can show during a call or film. Those stay silent.
            if interruptions.current() == nil { sounds.play(.nudge) }
        case .countdown: sounds.play(.start)
        case .done: sounds.play(.done)
        case .tip, nil: break
        }
    }

    private func render() {
        let content = NotchContent(scheduler, now: monotonicNow())
        if content != shown {
            if content?.kind != shown?.kind { playChime(for: content) }
            shown = content
            if let content { notch.show(content) } else { notch.hide() }
        }
        let newStatus = Status(scheduler, now: monotonicNow())
        if newStatus != status { status = newStatus }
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
            let left = scheduler.nextBreakIn
            self.init(mode: .working, title: left > 0 ? "Next break in \(Self.clock(left))" : "Break due, waiting for a good moment")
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
