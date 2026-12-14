import AppKit
import NotchOutCore
import Observation
import SwiftUI

/// Where the black surface currently is inside its panel, so the shadow can follow it.
@MainActor @Observable
final class SurfaceState {
    /// Measured from the top left of the panel.
    var frame = CGRect.zero
}

extension View {
    /// Marks the view the shadow belongs to.
    func castsSurfaceShadow() -> some View { modifier(SurfaceReporter()) }
}

private struct SurfaceReporter: ViewModifier {
    @Environment(SurfaceState.self) private var surface: SurfaceState?

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { surface?.frame = $0 }
    }
}

/// A large soft glow that spreads from the top centre of the surface and lifts it off the screen.
/// The same in Light and Dark Mode, as the surface is always black.
struct SurfaceShadow: View {
    static let sideSpread: CGFloat = 280
    static let bottomSpread: CGFloat = 240

    let surface: SurfaceState
    let isPill: Bool
    let isOpen: () -> Bool
    /// Read while drawing, so changes in the settings show at once.
    let glow: () -> Glow

    var body: some View {
        GeometryReader { proxy in
            let frame = surface.frame
            let glow = glow()
            let scale = CGFloat(glow.size) / 100
            // The notch casts its shadow from the edge of the screen, the pill from its own middle.
            let centerY = isPill ? frame.midY : 0
            EllipticalGradient(stops: Self.stops(glow), center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                .frame(
                    width: frame.width + Self.sideSpread * scale * 2,
                    height: (frame.maxY - centerY + Self.bottomSpread * scale) * 2
                )
                .position(x: proxy.size.width / 2, y: centerY)
        }
        .opacity(isOpen() ? 1 : 0)
        .accessibilityHidden(true)
    }

    /// Fades out along a smooth curve, so no edge shows.
    private static func stops(_ glow: Glow) -> [Gradient.Stop] {
        (0...16).map { step in
            let distance = Double(step) / 16
            let fade = (1 + cos(.pi * distance)) / 2
            return .init(color: glow.color.swiftUI.opacity(Double(glow.strength) / 100 * fade), location: distance)
        }
    }
}

/// Holds the shadow below a panel. It has its own window because visible pixels catch clicks, and
/// the shadow must let them through to the apps underneath.
final class ShadowPanel: OverlayPanel {
    init(below panel: OverlayPanel, surface: SurfaceState, isPill: Bool, isOpen: @escaping () -> Bool, glow: @escaping () -> Glow) {
        super.init(frame: Self.frame(for: panel.frame))
        level = panel.level
        ignoresMouseEvents = true
        setRootView(SurfaceShadow(surface: surface, isPill: isPill, isOpen: isOpen, glow: glow))
    }

    /// Same top edge and centre as the panel, with room for the shadow to fade out.
    static func frame(for panel: CGRect) -> CGRect {
        let largest = CGFloat(Glow.sizeRange.upperBound) / 100
        let side = SurfaceShadow.sideSpread * largest
        let bottom = SurfaceShadow.bottomSpread * largest
        return CGRect(
            x: panel.minX - side, y: panel.minY - bottom, width: panel.width + side * 2, height: panel.height + bottom
        )
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

extension Glow.Color {
    var swiftUI: Color {
        switch self {
        case .white: .white
        case .blue: Color(red: 0.35, green: 0.65, blue: 1)
        case .purple: Color(red: 0.68, green: 0.48, blue: 1)
        case .pink: Color(red: 1, green: 0.45, blue: 0.7)
        case .orange: Color(red: 1, green: 0.62, blue: 0.25)
        case .green: Color(red: 0.35, green: 0.85, blue: 0.55)
        }
    }
}
