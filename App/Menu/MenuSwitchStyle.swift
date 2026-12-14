import SwiftUI

/// Looks like the switch of macOS, which turns grey in a window without the keyboard, as if it were off.
struct MenuSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        LabeledContent {
            Capsule()
                .fill(configuration.isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.white.opacity(0.16)))
                .frame(width: 36, height: 16)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule().fill(.white).frame(width: 21, height: 13).padding(.horizontal, 1.5)
                }
                .contentShape(.capsule)
                .onTapGesture {
                    withAnimation(.easeOut(duration: 0.15)) { configuration.isOn.toggle() }
                }
        } label: {
            configuration.label
        }
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}
