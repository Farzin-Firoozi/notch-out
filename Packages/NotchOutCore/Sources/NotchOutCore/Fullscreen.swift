import CoreGraphics

public enum Fullscreen {
    /// Whether a window fills its display. On a notched display, full-screen windows normally stop
    /// below the notch; a merely maximised window stops below the menu bar, which is a little taller.
    ///
    /// Both rectangles use the same top-left-origin coordinates.
    public static func covers(window: CGRect, display: CGRect, notchHeight: CGFloat) -> Bool {
        let tolerance: CGFloat = 0.5
        let topGap = window.minY - display.minY
        return abs(window.minX - display.minX) <= tolerance
            && abs(window.maxX - display.maxX) <= tolerance
            && abs(window.maxY - display.maxY) <= tolerance
            && topGap >= -tolerance
            && topGap <= notchHeight + tolerance
    }
}
