import AppKit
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

/// A large soft shadow that spreads from the top centre of the surface and lifts it off the screen.
/// It glows white in Dark Mode, where a black one would not show.
struct SurfaceShadow: View {
    static let sideSpread: CGFloat = 280
    static let bottomSpread: CGFloat = 240

    let surface: SurfaceState
    let isPill: Bool
    let isOpen: () -> Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            let frame = surface.frame
            // The notch casts its shadow from the edge of the screen, the pill from its own middle.
            let centerY = isPill ? frame.midY : 0
            EllipticalGradient(stops: colorScheme == .dark ? Self.glow : Self.shade, center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                .frame(
                    width: frame.width + Self.sideSpread * 2,
                    height: (frame.maxY - centerY + Self.bottomSpread) * 2
                )
                .position(x: proxy.size.width / 2, y: centerY)
        }
        .opacity(isOpen() ? 1 : 0)
        .accessibilityHidden(true)
    }

    private static let shade = stops(.black, strength: 0.7)
    /// Softer, as bright light is harder on the eyes.
    private static let glow = stops(.white, strength: 0.12)

    /// Fades out along a smooth curve, so no edge shows.
    private static func stops(_ color: Color, strength: Double) -> [Gradient.Stop] {
        (0...16).map { step in
            let distance = Double(step) / 16
            let fade = (1 + cos(.pi * distance)) / 2
            return .init(color: color.opacity(strength * fade), location: distance)
        }
    }
}

/// Holds the shadow below a panel. It has its own window because visible pixels catch clicks, and
/// the shadow must let them through to the apps underneath.
final class ShadowPanel: OverlayPanel {
    init(below panel: OverlayPanel, surface: SurfaceState, isPill: Bool, isOpen: @escaping () -> Bool) {
        super.init(frame: Self.frame(for: panel.frame))
        ignoresMouseEvents = true
        setRootView(SurfaceShadow(surface: surface, isPill: isPill, isOpen: isOpen))
    }

    /// Same top edge and centre as the panel, with room for the shadow to fade out.
    static func frame(for panel: CGRect) -> CGRect {
        CGRect(
            x: panel.minX - SurfaceShadow.sideSpread, y: panel.minY - SurfaceShadow.bottomSpread,
            width: panel.width + SurfaceShadow.sideSpread * 2, height: panel.height + SurfaceShadow.bottomSpread
        )
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
