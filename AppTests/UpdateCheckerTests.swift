import Foundation
import NotchOutCore
import Testing

@MainActor
@Suite(.serialized) final class UpdateCheckerTests {
    /// Stands in for GitHub.
    private actor Server {
        var tag: String?
        private(set) var requests = 0
        init(_ tag: String?) { self.tag = tag }
        func set(_ tag: String?) { self.tag = tag }
        func answer() throws -> String {
            requests += 1
            guard let tag else { throw URLError(.notConnectedToInternet) }
            return tag
        }
    }

    private let defaults = UserDefaults(suiteName: "NotchOutUpdateTests")!
    private var now = Date(timeIntervalSince1970: 1_000_000_000)
    private let day: TimeInterval = 24 * 60 * 60

    init() { defaults.removePersistentDomain(forName: "NotchOutUpdateTests") }

    private func make(_ server: Server, current: String = "1.0.0") -> (UpdateChecker, AppSettings) {
        let settings = AppSettings(defaults: defaults)
        return (UpdateChecker(
            settings: settings, defaults: defaults, current: current, now: { self.now }, latestTag: { try await server.answer() }
        ), settings)
    }

    @Test func waitsADayThenChecksOnceAWeek() async {
        let server = Server("v1.1.0")
        let (updates, _) = make(server)
        #expect(updates.checkIfDue() == nil)
        now += day / 2
        #expect(updates.checkIfDue() == nil)
        now += day / 2
        await updates.checkIfDue()?.value
        #expect(updates.available?.description == "1.1.0")
        #expect(updates.state == .idle)
        now += 6 * day
        #expect(updates.checkIfDue() == nil)
        now += day
        await updates.checkIfDue()?.value
        #expect(await server.requests == 2)
    }

    @Test func turnedOffItNeverAsksByItself() async {
        let server = Server("v1.1.0")
        let (updates, settings) = make(server)
        _ = updates.checkIfDue()
        settings.values.checksForUpdates = false
        now += 30 * day
        #expect(updates.checkIfDue() == nil)
        #expect(await server.requests == 0)
        await updates.checkNow()
        #expect(await server.requests == 1)
    }

    @Test func failsQuietlyAndTriesAgainADayLater() async {
        let server = Server(nil)
        let (updates, _) = make(server)
        _ = updates.checkIfDue()
        now += day
        await updates.checkIfDue()?.value
        #expect(updates.state == .idle)
        await updates.checkNow()
        #expect(updates.state == .failed)
        await server.set("v1.1.0")
        #expect(updates.checkIfDue() == nil)
        now += day
        await updates.checkIfDue()?.value
        #expect(updates.available != nil)
        #expect(updates.state == .idle)
    }

    @Test func askingDuringAnAutomaticCheckWaitsForItsAnswer() async {
        let server = Server("v1.0.0")
        let (updates, _) = make(server)
        _ = updates.checkIfDue()
        now += day
        let automatic = updates.checkIfDue()
        await updates.checkNow()
        await automatic?.value
        #expect(updates.state == .upToDate)
        #expect(await server.requests == 1)
    }

    @Test func reportsWhatTheUserAskedFor() async {
        let server = Server("v1.0.0")
        let (updates, _) = make(server)
        await updates.checkNow()
        #expect(updates.state == .upToDate)
        #expect(updates.available == nil)
        await server.set("nonsense")
        await updates.checkNow()
        #expect(updates.state == .failed)
    }

    @Test func remembersAnUpdateUntilItIsInstalled() async {
        let server = Server("v1.1.0")
        await make(server).0.checkNow()
        #expect(make(server).0.available?.description == "1.1.0")
        #expect(make(server, current: "1.1.0").0.available == nil)
        #expect(make(server, current: "1.2.0").0.available == nil)
    }
}
