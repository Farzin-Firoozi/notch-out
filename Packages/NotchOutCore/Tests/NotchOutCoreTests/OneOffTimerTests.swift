import Testing
@testable import NotchOutCore

@Suite struct OneOffTimerTests {
    @Test func countsDownAndStopsAtZero() {
        let timer = OneOffTimer(duration: 60, now: 100)
        #expect(timer.remaining(now: 130) == 30)
        #expect(!timer.isDone(now: 159))
        #expect(timer.isDone(now: 160))
        #expect(timer.remaining(now: 500) == 0)
    }

    @Test(arguments: [
        ("25", 25), ("۲۵", 25), ("٤٥", 45), (" 7 min", 7), ("0", 1), ("9999", 720), ("99999999999999999999999", 720),
        ("", nil), ("abc", nil),
    ] as [(String, Int?)])
    func readsWhatWasTyped(text: String, minutes: Int?) {
        #expect(OneOffTimer.minutes(from: text) == minutes)
    }
}
