import NotchOutCore
import SwiftUI

struct NotchRootView: View {
    let model: NotchModel
    let layout: NotchLayout
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// With Reduce Motion the surface is always full size and only fades.
    private var isExpanded: Bool { model.isOpen || reduceMotion }

    var body: some View {
        Group {
            switch layout.style {
            case .notch(let size): notch(size)
            case .pill: pill
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
        .localized(model.strings())
    }

    private func notch(_ size: CGSize) -> some View {
        line
            .padding(.top, size.height)
            .padding(.horizontal, 12)
            .frame(minWidth: size.width + 40)
            .frame(width: isExpanded ? nil : size.width, height: isExpanded ? nil : size.height, alignment: .top)
            .background(.black)
            .clipShape(NotchShape(flare: isExpanded ? 10 : 0, bottomRadius: isExpanded ? 18 : 8))
            .castsSurfaceShadow()
            .opacity(reduceMotion && !model.isOpen ? 0 : 1)
    }

    private var pill: some View {
        line
            .background(.black, in: .capsule)
            .overlay { Capsule().strokeBorder(.white.opacity(0.12)) }
            .castsSurfaceShadow()
            .padding(.top, layout.rowOffset)
            .offset(y: isExpanded ? 0 : -(layout.rowOffset + NotchLayout.rowHeight))
            .opacity(model.isOpen ? 1 : 0)
    }

    private var line: some View {
        ZStack {
            if let content = model.content {
                NotchLineView(content: content, actions: model.actions)
                    .id(content.kind)
                    .transition(.opacity)
            }
        }
        .fixedSize()
        .frame(height: NotchLayout.rowHeight)
        .opacity(model.isOpen ? 1 : 0)
    }
}
