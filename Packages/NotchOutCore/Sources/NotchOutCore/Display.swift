import CoreGraphics

/// What the notch UI needs to know about one connected display.
public struct Display: Equatable, Identifiable, Sendable {
    public var id: UInt32
    /// In AppKit screen coordinates (origin at the bottom left).
    public var frame: CGRect
    /// `nil` when the display has no notch.
    public var notchSize: CGSize?
    public var menuBarHeight: CGFloat
    public var isBuiltIn: Bool

    public init(id: UInt32, frame: CGRect, notchSize: CGSize?, menuBarHeight: CGFloat, isBuiltIn: Bool) {
        self.id = id
        self.frame = frame
        self.notchSize = notchSize
        self.menuBarHeight = menuBarHeight
        self.isBuiltIn = isBuiltIn
    }

    /// The same display, with its notch left out when the user prefers the pill.
    public func shown(asPill: Bool) -> Display {
        guard asPill, let notchSize else { return self }
        var result = self
        result.notchSize = nil
        // A menu bar that hides itself has no height, but the pill still has to clear the notch.
        result.menuBarHeight = max(menuBarHeight, notchSize.height)
        return result
    }
}

/// Which displays show the nudge.
public enum DisplayPreference: String, CaseIterable, Sendable {
    case builtIn, main, all

    /// - Parameter displays: connected displays, main display first.
    public func resolve(_ displays: [Display]) -> [Display] {
        switch self {
        case .builtIn:
            // With the lid closed there is no built-in display, so use the main one.
            displays.first(where: \.isBuiltIn).map { [$0] } ?? Array(displays.prefix(1))
        case .main:
            Array(displays.prefix(1))
        case .all:
            displays
        }
    }
}
