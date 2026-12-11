import CoreGraphics

/// Sizes and position of the notch UI on one display.
public struct NotchLayout: Equatable, Sendable {
    public enum Style: Equatable, Sendable {
        /// Grows out of the hardware notch.
        case notch(CGSize)
        /// Floats below the menu bar on displays without a notch.
        case pill
    }

    /// Height of the single line of content.
    public static let rowHeight: CGFloat = 34
    /// Room for the longest one-line message plus buttons.
    static let maxWidth: CGFloat = 720
    /// Gap between the menu bar and the pill.
    public static let pillGap: CGFloat = 8
    /// Transparent space below the content for the spring overshoot.
    static let bottomMargin: CGFloat = 16

    public let style: Style
    /// The window frame in screen coordinates. Constant while the content animates inside it.
    public let panelFrame: CGRect
    /// Distance from the top of the panel to the line of content.
    public let rowOffset: CGFloat

    public init(display: Display) {
        if let notch = display.notchSize {
            style = .notch(notch)
            rowOffset = notch.height
        } else {
            style = .pill
            rowOffset = display.menuBarHeight + Self.pillGap
        }
        let width = min(Self.maxWidth, display.frame.width)
        let height = rowOffset + Self.rowHeight + Self.bottomMargin
        panelFrame = CGRect(
            x: (display.frame.midX - width / 2).rounded(),
            y: display.frame.maxY - height,
            width: width,
            height: height
        )
    }
}
