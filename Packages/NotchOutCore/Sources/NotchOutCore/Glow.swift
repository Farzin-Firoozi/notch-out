/// The soft light behind the open notch.
public struct Glow: Equatable, Sendable {
    public enum Color: String, CaseIterable, Sendable {
        case white, blue, purple, pink, orange, green
    }

    public static let strengthRange = 0...60
    public static let sizeRange = 50...150

    /// Opacity at the centre in percent. Zero turns the glow off.
    public var strength = 12
    /// How far it spreads, in percent of the normal size.
    public var size = 100
    public var color = Color.white

    public init() {}
}
