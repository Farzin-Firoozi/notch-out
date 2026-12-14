import Foundation
import Testing
@testable import NotchOutCore

/// Runs the scheduler one second at a time on a fake clock.
private final class Simulation {
    var scheduler: BreakScheduler
    var now: TimeInterval = 1000
    var events: [BreakScheduler.Event] = []
    var interruptions: Set<Interruption> = []
    var checks = 0

    init(_ configure: (inout SchedulerSettings) -> Void = { _ in }) throws {
        var settings = SchedulerSettings()
        settings.microTips = false
        configure(&settings)
        scheduler = BreakScheduler(settings: settings, tips: TipsProvider(tips: try TipsProvider.bundledTips()))
        _ = scheduler.tick(now: now, activity: Activity())
    }

    func run(_ seconds: Int, _ activity: Activity = Activity()) {
        for _ in 0..<seconds { step(1, activity) }
    }

    var isHeld = false

    func step(_ seconds: TimeInterval, _ activity: Activity = Activity()) {
        now += seconds
        var asked = 0
        let reasons = interruptions
        events += scheduler.tick(now: now, activity: activity, isHeld: isHeld) { asked += 1; return reasons }.filter {
            if case .active = $0 { false } else { true }
        }
        checks += asked
    }

    /// Runs until a nudge shows and returns how long that took.
    func runToNudge(limit: Int = 8000) -> Int? {
        for second in 1...limit {
            run(1)
            if nudge != nil { return second }
        }
        return nil
    }

    var nudge: BreakKind? {
        if case .nudge(let kind, _, _) = scheduler.phase { kind } else { nil }
    }

    var isWorking: Bool { scheduler.phase == .working }
}

private let minute = 60

@Suite struct BreakSchedulerTests {
    @Test func nudgesAfterTwentyActiveMinutes() throws {
        let sim = try Simulation()
        sim.run(20 * minute - 1)
        #expect(sim.isWorking)
        sim.run(1)
        #expect(sim.nudge == .eye)
    }

    @Test func fullBreakFlow() throws {
        let sim = try Simulation()
        _ = sim.runToNudge()
        sim.scheduler.startBreak(now: sim.now)
        #expect(sim.scheduler.remaining(now: sim.now) == 20)
        sim.run(19, Activity(idle: 19))
        #expect(sim.scheduler.remaining(now: sim.now) == 1)
        sim.run(1)
        #expect(sim.events == [.completed(.eye)])
        guard case .done = sim.scheduler.phase else { Issue.record("expected done"); return }
        sim.run(2)
        #expect(sim.isWorking)
        #expect(sim.scheduler.eyeRemaining > 19 * 60)
    }

    @Test func ignoredNudgeComesBackAfterFiveMinutes() throws {
        let sim = try Simulation()
        _ = sim.runToNudge()
        sim.run(8)
        #expect(sim.events == [.ignored(.eye)])
        #expect(sim.isWorking)
        let wait = try #require(sim.runToNudge())
        #expect(abs(wait - 5 * minute) <= 1)
    }

    @Test(arguments: [5, 15]) func snooze(minutes: Int) throws {
        let sim = try Simulation()
        _ = sim.runToNudge()
        #expect(sim.scheduler.snooze(for: TimeInterval(minutes * 60)) == [.snoozed(.eye)])
        #expect(sim.isWorking)
        #expect(sim.runToNudge() == minutes * minute)
    }

    @Test func skipRestartsTheTimer() throws {
        let sim = try Simulation()
        _ = sim.runToNudge()
        #expect(sim.scheduler.skip() == [.skipped(.eye)])
        #expect(sim.runToNudge() == 20 * minute)
    }

    @Test func actionsWithoutANudgeDoNothing() throws {
        let sim = try Simulation()
        #expect(sim.scheduler.snooze(for: 300).isEmpty)
        #expect(sim.scheduler.skip().isEmpty)
    }

    // MARK: Collisions

    @Test func movementWinsACollisionAndRestartsBoth() throws {
        let sim = try Simulation { $0.eyeInterval = 600; $0.movementInterval = 600 }
        _ = sim.runToNudge()
        #expect(sim.nudge == .movement)
        sim.scheduler.startBreak(now: sim.now)
        sim.run(120)
        #expect(sim.events == [.completed(.movement)])
        #expect(sim.scheduler.eyeRemaining == 600)
        #expect(sim.scheduler.movementRemaining == 600)
    }

    @Test(arguments: ["snooze", "skip", "ignore"])
    func dismissingMovementDoesNotPopUpTheEyeBreakRightAway(how: String) throws {
        let sim = try Simulation { $0.eyeInterval = 600; $0.movementInterval = 600 }
        _ = sim.runToNudge()
        switch how {
        case "snooze": _ = sim.scheduler.snooze(for: 300)
        case "skip": _ = sim.scheduler.skip()
        default: sim.run(8)
        }
        let wait = try #require(sim.runToNudge())
        #expect(wait >= 299)
    }

    // MARK: Active time

    @Test func idleTimeDoesNotCount() throws {
        let sim = try Simulation()
        sim.run(10 * minute)
        let before = sim.scheduler.eyeRemaining
        sim.run(2 * minute, Activity(idle: 100))
        #expect(sim.scheduler.eyeRemaining == before)
    }

    @Test func fiveMinutesIdleRestartsOnlyTheEyeTimer() throws {
        let sim = try Simulation()
        sim.run(15 * minute)
        sim.run(1, Activity(idle: 300))
        #expect(sim.scheduler.eyeRemaining == 20 * 60)
        #expect(sim.scheduler.movementRemaining == 45 * 60)
        sim.run(1, Activity(idle: 600))
        #expect(sim.scheduler.movementRemaining == 60 * 60)
    }

    @Test func watchingAVideoCountsAsActive() throws {
        let sim = try Simulation()
        sim.run(20 * minute, Activity(idle: 2000, isDisplayKeptAwake: true))
        #expect(sim.nudge == .eye)
    }

    @Test func theEndOfAVideoIsNotRest() throws {
        let sim = try Simulation()
        sim.run(5 * minute)
        for second in 1...(12 * minute) {
            sim.run(1, Activity(idle: TimeInterval(second), isDisplayKeptAwake: second > 30))
        }
        // The video ends by itself, with no input for 12 minutes.
        sim.run(1, Activity(idle: TimeInterval(12 * minute + 1)))
        #expect(sim.scheduler.eyeRemaining < 3 * 60)
        #expect(sim.scheduler.movementRemaining < 43 * 60)
        // Staying away from then on is rest as usual.
        for second in 2...(5 * minute) { sim.run(1, Activity(idle: TimeInterval(12 * minute + second))) }
        #expect(sim.scheduler.eyeRemaining == 20 * 60)
    }

    @Test func sleepingDuringANudgeIsNotIgnoringIt() throws {
        let sim = try Simulation()
        _ = sim.runToNudge()
        sim.step(120)
        #expect(sim.isWorking)
        #expect(sim.events.isEmpty)
        sim.run(1)
        #expect(sim.nudge == .eye)
    }

    @Test func sleepingDuringABreakCompletesItQuietly() throws {
        let sim = try Simulation()
        sim.scheduler.startBreak(now: sim.now)
        sim.step(3600)
        #expect(sim.events == [.completed(.eye)])
        #expect(sim.isWorking)
    }

    @Test func lockingCountsAsRestEvenWithTheDisplayKeptAwake() throws {
        let sim = try Simulation()
        sim.run(15 * minute)
        sim.run(4 * minute, Activity(isAway: true, isDisplayKeptAwake: true))
        #expect(sim.scheduler.eyeRemaining == 5 * 60)
        sim.run(1 * minute, Activity(isAway: true, isDisplayKeptAwake: true))
        #expect(sim.scheduler.eyeRemaining == 20 * 60)
    }

    @Test func sleepCountsAsRestNotWork() throws {
        let sim = try Simulation()
        sim.run(19 * minute)
        sim.step(120)
        #expect(sim.isWorking)
        #expect(sim.scheduler.eyeRemaining == 60)
        sim.step(8 * 3600)
        #expect(sim.scheduler.eyeRemaining == 20 * 60)
        #expect(sim.scheduler.movementRemaining == 60 * 60)
    }

    @Test func lockingHidesTheNudgeAndOffersItAgainAfterAShortAbsence() throws {
        let sim = try Simulation()
        _ = sim.runToNudge()
        sim.run(30, Activity(isAway: true))
        #expect(sim.isWorking)
        #expect(sim.events.isEmpty)
        sim.run(1)
        #expect(sim.nudge == .eye)
    }

    @Test func aBreakFinishesWhileTheScreenIsLocked() throws {
        let sim = try Simulation { $0.movementInterval = 600 }
        _ = sim.runToNudge()
        sim.scheduler.startBreak(now: sim.now)
        sim.run(130, Activity(isAway: true))
        #expect(sim.events == [.completed(.movement)])
        #expect(sim.isWorking)
    }

    // MARK: Interruptions

    @Test func waitsForAPauseInTyping() throws {
        let sim = try Simulation()
        sim.interruptions = [.typing]
        sim.run(21 * minute)
        #expect(sim.isWorking)
        sim.interruptions = []
        sim.run(1)
        #expect(sim.nudge == .eye)
    }

    @Test func costlyChecksRunEveryThirtySecondsAndOnlyWhenDue() throws {
        let sim = try Simulation()
        sim.interruptions = [.fullscreen]
        sim.run(20 * minute - 1)
        #expect(sim.checks == 0)
        sim.run(5 * minute)
        #expect(sim.checks == 10)
    }

    @Test func givesUpWaitingAfterTenMinutes() throws {
        let sim = try Simulation()
        sim.interruptions = [.microphone]
        #expect(sim.runToNudge() == 30 * minute)
    }

    @Test func neverDuringHasNoLimit() throws {
        let sim = try Simulation { $0.neverDuring = [.microphone] }
        sim.interruptions = [.microphone]
        #expect(sim.runToNudge(limit: 3 * 3600) == nil)
        sim.interruptions = []
        #expect(try #require(sim.runToNudge()) <= 30)
    }

    @Test func typingDoesNotLiftNeverDuring() throws {
        let sim = try Simulation { $0.neverDuring = [.microphone] }
        sim.interruptions = [.typing, .microphone]
        #expect(sim.runToNudge(limit: 2 * 3600) == nil)
    }

    @Test func takingABreakNowPrefersADueMovementBreak() throws {
        let sim = try Simulation { $0.movementInterval = 600 }
        sim.interruptions = [.fullscreen]
        sim.run(11 * minute)
        #expect(sim.isWorking)
        sim.scheduler.startBreak(now: sim.now)
        guard case .onBreak(.movement, _, _, _) = sim.scheduler.phase else { Issue.record("expected movement"); return }
    }

    // MARK: Micro tips

    @Test func atMostOneTipPerTwentyMinutes() throws {
        let sim = try Simulation { $0.microTips = true }
        var shown: [TimeInterval] = []
        var wasTip = false
        for _ in 0..<(6 * 3600) {
            sim.run(1)
            if case .tip = sim.scheduler.phase {
                if !wasTip { shown.append(sim.now) }
                wasTip = true
            } else { wasTip = false }
            if sim.nudge != nil { sim.scheduler.startBreak(now: sim.now) }
        }
        #expect(shown.count > 5)
        #expect(zip(shown, shown.dropFirst()).allSatisfy { $1 - $0 >= 20 * 60 })
    }

    @Test func anInterruptingTipIsDropped() throws {
        let sim = try Simulation { $0.microTips = true }
        sim.interruptions = [.fullscreen]
        sim.run(19 * minute)
        sim.interruptions = []
        sim.run(minute - 1)
        #expect(sim.isWorking)
    }

    @Test func aTipCanBeAskedForAtAnyTimeAndSwapped() throws {
        let sim = try Simulation()
        sim.scheduler.showTip(now: sim.now)
        guard case .tip(let first, _) = sim.scheduler.phase else { Issue.record("expected a tip"); return }
        sim.scheduler.showTip(now: sim.now)
        guard case .tip(let second, _) = sim.scheduler.phase else { Issue.record("expected a tip"); return }
        #expect(first.id != second.id)
        sim.run(6)
        #expect(sim.isWorking)
    }

    @Test func aGivenLineDoesNotHoldBackTheNextTip() throws {
        let sim = try Simulation { $0.microTips = true }
        sim.scheduler.showTip(Tip(id: "hello", type: .micro, emoji: "", text: ""), now: sim.now)
        var tips: Set<String> = []
        for _ in 0..<Int(15 * minute) {
            sim.run(1)
            if case .tip(let tip, _) = sim.scheduler.phase { tips.insert(tip.id) }
        }
        #expect(tips.subtracting(["hello"]).count == 1)
    }

    @Test func aTipDuringAPauseEndsAndThePauseGoesOn() throws {
        let sim = try Simulation()
        sim.scheduler.pause(until: sim.now + 1800)
        sim.scheduler.showTip(now: sim.now)
        sim.run(6)
        #expect(sim.isWorking)
        #expect(sim.scheduler.pausedUntil != nil)
    }

    @Test func askingForATipDoesNotReplaceANudge() throws {
        let sim = try Simulation()
        _ = sim.runToNudge()
        sim.scheduler.showTip(now: sim.now)
        #expect(sim.nudge == .eye)
    }

    // MARK: Pause and manual breaks

    @Test func theStarRequestEndsByItselfAndReplacesNothing() throws {
        let simulation = try Simulation()
        let isShown = simulation.scheduler.requestStar(now: simulation.now)
        #expect(isShown)
        simulation.run(11)
        #expect(simulation.scheduler.phase != .working)
        simulation.run(1)
        #expect(simulation.scheduler.phase == .working)
        simulation.scheduler.startBreak(now: simulation.now)
        let isShownDuringBreak = simulation.scheduler.requestStar(now: simulation.now)
        #expect(!isShownDuringBreak)
        simulation.scheduler.pause(until: simulation.now + 60)
        let isShownDuringPause = simulation.scheduler.requestStar(now: simulation.now)
        #expect(!isShownDuringPause)
    }

    @Test func pauseStopsEverythingThenStartsOver() throws {
        let sim = try Simulation()
        _ = sim.runToNudge()
        sim.scheduler.pause(until: sim.now + 1800)
        #expect(sim.isWorking)
        sim.run(1799)
        #expect(sim.isWorking)
        #expect(sim.scheduler.pausedUntil != nil)
        #expect(sim.runToNudge() == 20 * minute)
    }

    @Test func takingABreakNowEndsAPause() throws {
        let sim = try Simulation()
        sim.scheduler.pause(until: sim.now + 1800)
        sim.scheduler.startBreak(now: sim.now)
        sim.run(20)
        #expect(sim.events == [.completed(.eye)])
        #expect(sim.scheduler.pausedUntil == nil)
    }

    @Test func nothingIsOfferedOrRunsOutWhileAMenuIsOpen() throws {
        let sim = try Simulation()
        sim.isHeld = true
        sim.run(25 * minute)
        #expect(sim.isWorking)
        sim.isHeld = false
        sim.run(1)
        #expect(sim.nudge == .eye)

        sim.run(5)
        sim.isHeld = true
        sim.run(60)
        #expect(sim.nudge == .eye)
        sim.isHeld = false
        sim.run(3)
        #expect(sim.events == [.ignored(.eye)])
    }

    @Test func otherSettingsDoNotShortenASnooze() throws {
        let sim = try Simulation { $0.eyeInterval = 300 }
        _ = sim.runToNudge()
        _ = sim.scheduler.snooze(for: 900)
        var settings = sim.scheduler.settings
        settings.eyeDuration = 30
        sim.scheduler.apply(settings)
        #expect(sim.scheduler.eyeRemaining == 900)
    }

    @Test func theTwoTimersRunSeparately() throws {
        let sim = try Simulation()
        sim.run(10 * minute)
        sim.scheduler.startBreak(now: sim.now, kind: .eye)
        sim.run(20)
        #expect(sim.scheduler.eyeRemaining == 20 * 60)
        #expect(sim.scheduler.movementRemaining == 50 * 60)
    }

    @Test func eitherKindCanBeTakenOnRequest() throws {
        let sim = try Simulation()
        sim.scheduler.startBreak(now: sim.now, kind: .movement)
        #expect(sim.scheduler.remaining(now: sim.now) == 120)
        sim.run(120)
        #expect(sim.events == [.completed(.movement)])
    }

    @Test func endingABreakEarlyCountsAsSkipped() throws {
        let sim = try Simulation()
        sim.scheduler.startBreak(now: sim.now)
        sim.run(5)
        #expect(sim.scheduler.skip() == [.skipped(.eye)])
        #expect(sim.isWorking)
    }

    @Test func changingAnIntervalKeepsTheTimeWorked() throws {
        let sim = try Simulation()
        sim.run(10 * minute)
        var settings = sim.scheduler.settings
        settings.eyeInterval = 30 * 60
        sim.scheduler.apply(settings)
        #expect(sim.scheduler.eyeRemaining == 20 * 60)
        settings.eyeInterval = 5 * 60
        sim.scheduler.apply(settings)
        sim.run(1)
        #expect(sim.nudge == .eye)
    }
}
