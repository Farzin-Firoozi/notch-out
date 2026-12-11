import Foundation
import NotchOutCore
import Testing

@MainActor
@Suite(.serialized) final class BreakCoordinatorTests {
    private var now: TimeInterval = 1000
    private var activity = Activity()
    private var interruptions: Set<Interruption> = []
    private var chimes: [Chime] = []
    private let defaults = UserDefaults(suiteName: "NotchOutTests")!

    init() { defaults.removePersistentDomain(forName: "NotchOutTests") }

    private func makeCoordinator() throws -> BreakCoordinator {
        var settings = SchedulerSettings()
        settings.eyeInterval = 60
        settings.eyeDuration = 10
        settings.microTips = false
        let coordinator = BreakCoordinator(
            scheduler: BreakScheduler(settings: settings, tips: TipsProvider(tips: try TipsProvider.bundledTips())),
            // No displays, so the tests put nothing on the screen.
            notch: NotchController(displays: { [] }, reduceMotion: { true }),
            system: .init(
                now: { [unowned self] in now }, activity: { [unowned self] in activity },
                interruptions: { [unowned self] in interruptions }, play: { [unowned self] in chimes.append($0) }
            ),
            defaults: defaults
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
        #expect(coordinator.isSoundOn)
        coordinator.isSoundOn = false
        coordinator.startBreak()
        run(coordinator, 15)
        #expect(chimes.isEmpty)
        #expect(try !makeCoordinator().isSoundOn)
    }
}
