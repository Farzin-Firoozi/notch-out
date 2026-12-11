import CoreGraphics
import Testing
@testable import NotchOutCore

@Suite struct FullscreenTests {
    private let display = CGRect(x: 0, y: 0, width: 1512, height: 982)

    private func covers(top: CGFloat, notch: CGFloat) -> Bool {
        let window = CGRect(x: 0, y: top, width: 1512, height: 982 - top)
        return Fullscreen.covers(window: window, display: display, notchHeight: notch)
    }

    @Test func coversTheWholeDisplayOrStopsBelowTheNotch() {
        #expect(covers(top: 0, notch: 32))
        #expect(covers(top: 32, notch: 32))
        #expect(covers(top: 0, notch: 0))
    }

    @Test func maximisedIsNotFullscreen() {
        #expect(!covers(top: 33, notch: 32))
        #expect(!covers(top: 24, notch: 0))
    }

    @Test func splitViewAndOtherDisplaysDoNotCount() {
        let half = CGRect(x: 0, y: 32, width: 756, height: 950)
        #expect(!Fullscreen.covers(window: half, display: display, notchHeight: 32))
        let other = CGRect(x: 1512, y: 0, width: 1512, height: 982)
        #expect(!Fullscreen.covers(window: other, display: display, notchHeight: 32))
    }
}
