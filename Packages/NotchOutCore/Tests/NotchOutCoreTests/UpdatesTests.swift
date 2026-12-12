import Foundation
import Testing
@testable import NotchOutCore

@Suite struct UpdatesTests {
    @Test func comparesNumbersNotText() throws {
        let version = { (text: String) in try #require(AppVersion(text)) }
        #expect(try version("1.10.0") > version("1.9.9"))
        #expect(try version("2.0.0") > version("1.99.99"))
        #expect(try version("1.0.1") > version("1.0.0"))
        #expect(try version("v1.0.0") == version("1.0.0"))
        #expect(try version("v1.2.3").description == "1.2.3")
    }

    @Test(arguments: ["", "v", "1.0", "1.0.0.0", "1.0.0-beta", "1..0", "1.0.x", "-1.0.0", "latest", "99999999999999999999.0.0"])
    func ignoresAnythingElse(text: String) {
        #expect(AppVersion(text) == nil)
    }

    @Test func isDueOncePerInterval() {
        let now = Date(timeIntervalSince1970: 1_000_000_000)
        #expect(!UpdateSchedule.isDue(next: now.addingTimeInterval(1), now: now))
        #expect(!UpdateSchedule.isDue(next: now.addingTimeInterval(UpdateSchedule.interval), now: now))
        #expect(UpdateSchedule.isDue(next: now, now: now))
        #expect(UpdateSchedule.isDue(next: now.addingTimeInterval(-5), now: now))
    }

    @Test func aClockSetBackDoesNotStopTheChecks() {
        let now = Date(timeIntervalSince1970: 1_000_000_000)
        #expect(UpdateSchedule.isDue(next: now.addingTimeInterval(UpdateSchedule.interval * 50), now: now))
    }
}
