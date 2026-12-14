import CoreGraphics
import Testing
@testable import NotchOutCore

private let laptop = Display(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
    notchSize: CGSize(width: 185, height: 32), menuBarHeight: 33, isBuiltIn: true
)
private let external = Display(
    id: 2, frame: CGRect(x: 1512, y: -200, width: 2560, height: 1440),
    notchSize: nil, menuBarHeight: 24, isBuiltIn: false
)

@Suite struct DisplayPreferenceTests {
    @Test func builtInPrefersTheLaptopEvenWhenItIsNotMain() {
        #expect(DisplayPreference.builtIn.resolve([external, laptop]) == [laptop])
    }

    @Test func builtInFallsBackToMainWithTheLidClosed() {
        #expect(DisplayPreference.builtIn.resolve([external]) == [external])
    }

    @Test func mainAndAll() {
        #expect(DisplayPreference.main.resolve([external, laptop]) == [external])
        #expect(DisplayPreference.all.resolve([external, laptop]) == [external, laptop])
    }

    @Test(arguments: DisplayPreference.allCases) func noDisplays(preference: DisplayPreference) {
        #expect(preference.resolve([]).isEmpty)
    }
}

@Suite struct NotchLayoutTests {
    @Test func thePillClearsTheNotchWhenTheMenuBarHides() {
        #expect(laptop.shown(asPill: false) == laptop)
        #expect(external.shown(asPill: true) == external)
        var hidden = laptop
        hidden.menuBarHeight = 0
        let layout = NotchLayout(display: hidden.shown(asPill: true))
        #expect(layout.style == .pill)
        #expect(layout.rowOffset == 32 + NotchLayout.pillGap)
        #expect(NotchLayout(display: laptop.shown(asPill: true)).rowOffset == 33 + NotchLayout.pillGap)
    }

    @Test func notchRowSitsRightBelowTheNotch() {
        let layout = NotchLayout(display: laptop)
        #expect(layout.style == .notch(CGSize(width: 185, height: 32)))
        #expect(layout.rowOffset == 32)
        #expect(layout.panelFrame.maxY == laptop.frame.maxY)
        #expect(layout.panelFrame.midX == laptop.frame.midX)
    }

    @Test func pillFloatsBelowTheMenuBarOnAnOffsetDisplay() {
        let layout = NotchLayout(display: external)
        #expect(layout.style == .pill)
        #expect(layout.rowOffset == 24 + NotchLayout.pillGap)
        #expect(layout.panelFrame.maxY == external.frame.maxY)
        #expect(layout.panelFrame.midX == external.frame.midX)
    }

    @Test func panelNeverExceedsANarrowDisplay() {
        var narrow = external
        narrow.frame = CGRect(x: 0, y: 0, width: 600, height: 800)
        #expect(NotchLayout(display: narrow).panelFrame.width == 600)
    }
}
