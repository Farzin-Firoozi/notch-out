import Foundation
import NotchOutCore
import Testing

@MainActor
@Suite(.serialized) final class BreakCoordinatorTests {
    private var now: TimeInterval = 1000
    private var activity = Activity()
    private var interruptions: Set<Interruption> = []
    private var chimes: [Chime] = []
    private var opened: [URL] = []
    private let defaults = UserDefaults(suiteName: "NotchOutTests")!
    private let statsFile = FileManager.default.temporaryDirectory.appending(path: "NotchOutTests-\(UUID()).json")

    init() { defaults.removePersistentDomain(forName: "NotchOutTests") }

    deinit {
        try? FileManager.default.removeItem(at: statsFile)
    }

    private func makeCoordinator(_ change: (inout Preferences) -> Void = { _ in }) throws -> BreakCoordinator {
        let settings = AppSettings(defaults: defaults)
        settings.values.microTips = false
        settings.values.language = .english
        change(&settings.values)
        let coordinator = BreakCoordinator(
            settings: settings, stats: StatsRecorder(file: statsFile),
            tips: try TipsProvider.bundledTips(),
            // No displays, so the tests put nothing on the screen.
            notch: NotchController(displays: { [] }, reduceMotion: { true }),
            system: .init(
                now: { [unowned self] in now }, activity: { [unowned self] in activity },
                interruptions: { [unowned self] candidates, _ in interruptions.intersection(candidates) },
                play: { [unowned self] in chimes.append($0) },
                open: { [unowned self] in opened.append($0) }
            ),
            adjust: { $0.eyeInterval = 60; $0.eyeDuration = 10 }
        )
        coordinator.tick()
        return coordinator
    }

    private func run(_ coordinator: BreakCoordinator, _ seconds: Int) {
        for _ in 0..<seconds { now += 1; coordinator.tick() }
    }

    @Test func eachChimePlaysOncePerBreak() throws {
        let coordinator = try makeCoordinator()
        run(coordinator, 59)
        #expect(chimes.isEmpty)
        run(coordinator, 3)
        #expect(chimes == [.nudge])
        #expect(coordinator.status.mode == .nudge)
        coordinator.startBreak()
        #expect(coordinator.status.mode == .onBreak)
        run(coordinator, 15)
        #expect(chimes == [.nudge, .success])
        #expect(coordinator.status.mode == .working)
    }

    @Test func theNotchComesBackByItself() throws {
        let coordinator = try makeCoordinator()
        var changes: [Bool] = []
        coordinator.onNotchOffChange = { changes.append($0) }
        coordinator.turnOffNotch(for: 90)
        #expect(coordinator.isNotchOff)
        #expect(coordinator.status.notchReturnsIn == "01:30")
        run(coordinator, 62)
        // Only the notch is off, so the break is still offered.
        #expect(coordinator.status.mode == .nudge)
        run(coordinator, 27)
        #expect(coordinator.isNotchOff)
        run(coordinator, 1)
        #expect(!coordinator.isNotchOff)
        #expect(coordinator.status.notchReturnsIn == nil)
        #expect(changes == [true, false])
    }

    @Test func theNotchCanBeTurnedOnEarly() throws {
        let coordinator = try makeCoordinator()
        coordinator.turnOffNotch(for: 3600)
        coordinator.turnOnNotch()
        #expect(!coordinator.isNotchOff)
        #expect(coordinator.status.notchReturnsIn == nil)
    }

    @Test func silentDuringACall() throws {
        let coordinator = try makeCoordinator()
        interruptions = [.microphone]
        run(coordinator, 60 + 601)
        #expect(coordinator.status.mode == .nudge)
        coordinator.startBreak()
        run(coordinator, 15)
        #expect(chimes.isEmpty)
    }

    @Test func everyTipChimesOnce() throws {
        let coordinator = try makeCoordinator()
        coordinator.showTip()
        run(coordinator, 2)
        #expect(chimes == [.tip])
        coordinator.showTip()
        run(coordinator, 10)
        #expect(chimes == [.tip, .tip])
    }

    @Test func wakingUpAfterABreakIsSilent() throws {
        let coordinator = try makeCoordinator()
        coordinator.startBreak()
        now += 3600
        coordinator.tick()
        #expect(chimes.isEmpty)
    }

    @Test func soundSwitchWorksAndIsRemembered() throws {
        let coordinator = try makeCoordinator()
        coordinator.settings.values.sound = false
        coordinator.startBreak()
        run(coordinator, 15)
        #expect(chimes.isEmpty)
        #expect(try !makeCoordinator().settings.values.sound)
    }

    @Test func rulesTurnedOffDoNotHoldNudgesBackButStaySilent() throws {
        let coordinator = try makeCoordinator { $0.microphone = .off }
        interruptions = [.microphone]
        run(coordinator, 60)
        #expect(coordinator.status.mode == .nudge)
        #expect(chimes.isEmpty)
    }

    @Test func passiveTimeCountsOnlyWhenWanted() throws {
        let coordinator = try makeCoordinator()
        activity = Activity(idle: 200, isDisplayKeptAwake: true)
        coordinator.settings.values.countsPassiveTime = false
        run(coordinator, 90)
        #expect(coordinator.status.mode == .working)
        coordinator.settings.values.countsPassiveTime = true
        run(coordinator, 60)
        #expect(coordinator.status.mode == .nudge)
    }

    @Test func bothTimersAreShown() throws {
        let coordinator = try makeCoordinator()
        run(coordinator, 15)
        #expect(coordinator.status.mode == .working)
        #expect(coordinator.status.small == .init(text: "00:45", fraction: 0.25, isDue: false))
        #expect(coordinator.status.long.text == "59:45")
        #expect(coordinator.icon.timeLeft == nil)
        coordinator.settings.values.showsTimeInMenuBar = true
        #expect(coordinator.icon.timeLeft == "1m")
    }

    private func takeBreaks(_ coordinator: BreakCoordinator, _ count: Int) {
        for _ in 0..<count {
            coordinator.startBreak(.eye)
            run(coordinator, 13)
        }
    }

    @Test func asksForAStarOnceEver() throws {
        let coordinator = try makeCoordinator()
        takeBreaks(coordinator, 9)
        #expect(coordinator.shown == nil)
        takeBreaks(coordinator, 1)
        #expect(coordinator.shown == .starRequest)
        run(coordinator, 15)
        #expect(coordinator.shown == nil)
        takeBreaks(coordinator, 3)
        #expect(coordinator.shown == nil)

        let restarted = try makeCoordinator()
        takeBreaks(restarted, 3)
        #expect(restarted.shown == nil)
        #expect(opened.isEmpty)
    }

    @Test func theStarRequestWaitsForAQuietMoment() throws {
        let coordinator = try makeCoordinator()
        interruptions = [.microphone]
        takeBreaks(coordinator, 11)
        #expect(coordinator.shown == nil)
        interruptions = []
        takeBreaks(coordinator, 1)
        #expect(coordinator.shown == .starRequest)
        coordinator.closeStarRequest()
        #expect(coordinator.shown == nil)
    }

    @Test func theStarRequestWaitsUntilTheUserIsBack() throws {
        let coordinator = try makeCoordinator()
        takeBreaks(coordinator, 9)
        activity = Activity(idle: 22)
        takeBreaks(coordinator, 1)
        run(coordinator, 20)
        #expect(coordinator.shown == nil)
        activity = Activity(isAway: true)
        run(coordinator, 20)
        #expect(coordinator.shown == nil)
        activity = Activity()
        run(coordinator, 1)
        #expect(coordinator.shown == .starRequest)
    }

    @Test func openingGitHubMeansNeverBeingAsked() throws {
        let coordinator = try makeCoordinator()
        coordinator.openGitHub()
        #expect(opened == [BreakCoordinator.gitHubPage])
        takeBreaks(coordinator, 12)
        #expect(coordinator.shown == nil)
    }

    @Test func changingTheLanguageWorksAtOnce() throws {
        let coordinator = try makeCoordinator { $0.showsTimeInMenuBar = true }
        #expect(coordinator.icon.timeLeft == "1m")
        coordinator.settings.values.language = .persian
        #expect(coordinator.status.small.text.contains("۰"))
        coordinator.showTip()
        guard case .tip(_, let message) = coordinator.shown else { Issue.record("no tip"); return }
        #expect(try !TipsProvider.bundledTips().contains { $0.text == message })
        #expect(AppSettings(defaults: defaults).strings.language == .persian)
        coordinator.settings.values.language = nil
        #expect(AppSettings(defaults: defaults).values.language == nil)
    }

    @Test func theTimerCountsDownAndTellsWhenItIsDone() throws {
        let coordinator = try makeCoordinator { $0.eyeMinutes = 20 }
        coordinator.pause(for: 3600)
        coordinator.startTimer(minutes: 2)
        #expect(coordinator.status.timer?.text == "02:00")
        run(coordinator, 119)
        #expect(coordinator.shown == nil)
        run(coordinator, 1)
        #expect(coordinator.shown == .tip(emoji: "⏰", message: "Your 2 min timer is done"))
        #expect(coordinator.status.timer == nil)
        #expect(chimes == [.tip])
        run(coordinator, 15)
        #expect(coordinator.shown == nil)
    }

    @Test func theTimerWaitsForABreakTheMenuAndTheUser() throws {
        let coordinator = try makeCoordinator()
        coordinator.startTimer(minutes: 1)
        run(coordinator, 55)
        coordinator.startBreak()
        run(coordinator, 8)
        #expect(coordinator.status.mode == .onBreak)
        #expect(coordinator.status.timer?.text == "00:00")
        coordinator.isMenuOpen = true
        run(coordinator, 10)
        #expect(coordinator.status.timer != nil)
        coordinator.isMenuOpen = false
        activity.isAway = true
        run(coordinator, 5)
        #expect(coordinator.status.timer != nil)
        activity.isAway = false
        run(coordinator, 1)
        #expect(coordinator.shown == .tip(emoji: "⏰", message: "Your 1 min timer is done"))
    }

    @Test func theTimerShowsAgainForWhoWasNotThere() throws {
        let coordinator = try makeCoordinator()
        let line = NotchContent.tip(emoji: "⏰", message: "Your 1 min timer is done")
        coordinator.pause(for: 3600)
        coordinator.startTimer(minutes: 1)
        activity.idle = 40
        run(coordinator, 60)
        #expect(coordinator.shown == line)
        run(coordinator, 15)
        #expect(coordinator.shown == nil)
        run(coordinator, 120)
        #expect(coordinator.shown == nil)
        #expect(coordinator.status.timer != nil)
        activity.idle = 0
        run(coordinator, 1)
        #expect(coordinator.shown == line)
        #expect(coordinator.status.timer == nil)
        run(coordinator, 20)
        #expect(coordinator.shown == nil)
    }

    @Test func theTimerWaitsForTheStarRequest() throws {
        let coordinator = try makeCoordinator()
        // Nobody is working, so no break comes due in between.
        activity.idle = 100
        coordinator.startTimer(minutes: 1)
        run(coordinator, 59)
        coordinator.requestStar()
        run(coordinator, 5)
        #expect(coordinator.shown == .starRequest)
        run(coordinator, 10)
        #expect(coordinator.shown == .tip(emoji: "⏰", message: "Your 1 min timer is done"))
    }

    @Test func aCancelledTimerStaysSilent() throws {
        let coordinator = try makeCoordinator()
        coordinator.startTimer(minutes: 1)
        coordinator.cancelTimer()
        #expect(coordinator.status.timer == nil)
        coordinator.pause(for: 3600)
        run(coordinator, 70)
        #expect(coordinator.shown == nil)
    }

    @Test func saysHelloInTheChosenLanguageOnceTheMenuCloses() throws {
        let coordinator = try makeCoordinator()
        coordinator.isMenuOpen = true
        coordinator.settings.values.language = .spanish
        coordinator.greet()
        #expect(coordinator.shown == nil)
        coordinator.isMenuOpen = false
        #expect(coordinator.shown == .tip(emoji: "👋", message: "¡Hola! Yo cuido de tus ojos"))
        run(coordinator, 3)
        #expect(coordinator.shown != nil)
        run(coordinator, 1)
        #expect(coordinator.shown == nil)
    }

    @Test func changingTheLanguageTranslatesTheNudgeOnScreen() throws {
        let coordinator = try makeCoordinator()
        run(coordinator, 62)
        guard case .nudge(let emoji, let english) = coordinator.shown else { Issue.record("no nudge"); return }
        coordinator.settings.values.language = .persian
        guard case .nudge(_, let persian) = coordinator.shown else { Issue.record("no nudge"); return }
        #expect(persian != english)
        #expect(!persian.contains { $0.isASCII && $0.isLetter })
        coordinator.settings.values.language = .english
        #expect(coordinator.shown == .nudge(emoji: emoji, message: english))
    }

    @Test func breaksAreCountedAndSurviveARestart() throws {
        let coordinator = try makeCoordinator()
        coordinator.startBreak()
        run(coordinator, 15)
        coordinator.startBreak()
        coordinator.skip()
        run(coordinator, 60)
        coordinator.snooze(minutes: 5)
        for today in [coordinator.stats.today, StatsRecorder(file: statsFile).today] {
            #expect(today.completed == 1)
            #expect(today.skipped == 1)
            #expect(today.snoozed == 1)
        }
    }
}
