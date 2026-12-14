import NotchOutCore
import SwiftUI

/// Every language as a pill with its flag. A click selects one, and the button below confirms it.
struct MenuLanguagesView: View {
    /// Two rows that fit the menu at their natural width.
    static let rows = [Array(Language.allCases.prefix(5)), Array(Language.allCases.dropFirst(5))]

    let choose: (Language) -> Void
    /// The text in the selected language, as a preview. The pills stay where they are.
    @State private var t: Strings

    init(selected: Language, choose: @escaping (Language) -> Void) {
        self.choose = choose
        _t = State(initialValue: Strings(selected))
    }

    var body: some View {
        VStack(spacing: 14) {
            Text(t("Choose your language")).appFont(15, .semibold).localized(t)
            VStack(spacing: 8) {
                ForEach(Self.rows, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(row, id: \.self, content: pill)
                    }
                }
            }
            Button { choose(t.language) } label: {
                Text(t("Continue")).frame(minWidth: 90)
            }
            .buttonStyle(NotchButtonStyle(isProminent: true, height: 30))
            .localized(t)
            .padding(.top, 4)
        }
        .padding(.top, 12)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.white)
    }

    private func pill(_ language: Language) -> some View {
        let isSelected = language == t.language
        return Button { t = Strings(language) } label: {
            HStack(spacing: 6) {
                Text(verbatim: language.flag).accessibilityHidden(true)
                Text(verbatim: language.name)
            }
        }
        .buttonStyle(NotchButtonStyle(isProminent: false, height: 30))
        .overlay {
            // The default, continuous corners leave small edges at the ends of a stroke.
            if isSelected { Capsule(style: .circular).inset(by: 1).stroke(.white, lineWidth: 2) }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
