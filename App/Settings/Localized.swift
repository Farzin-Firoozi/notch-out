import NotchOutCore
import SwiftUI

extension EnvironmentValues {
    /// The text of the app in the chosen language.
    @Entry var strings = Strings(.english)
}

extension View {
    /// Sets the language, its direction and its font for everything inside.
    func localized(_ strings: Strings) -> some View {
        environment(\.strings, strings)
            .environment(\.layoutDirection, strings.language.isRightToLeft ? .rightToLeft : .leftToRight)
            .environment(\.locale, strings.language.locale)
            .environment(\.font, strings.language.fontName == nil ? nil : .app(13, language: strings.language))
    }

    func appFont(_ size: CGFloat, _ weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(AppFont(size: size, weight: weight, design: design))
    }
}

private struct AppFont: ViewModifier {
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    @Environment(\.strings) private var t

    func body(content: Content) -> some View {
        content.font(.app(size, weight, design: design, language: t.language))
    }
}

private extension Font {
    static func app(_ size: CGFloat, _ weight: Weight = .regular, design: Design = .default, language: Language) -> Font {
        guard let name = language.fontName else { return .system(size: size, weight: weight, design: design) }
        Language.registerFonts()
        return .custom(name, fixedSize: size).weight(weight)
    }
}
