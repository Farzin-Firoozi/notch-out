import NotchOutCore
import SwiftUI

/// Every language as a pill with its flag. The one in use is filled.
struct MenuLanguagesView: View {
    /// Two rows that fit the menu at their natural width.
    static let rows = [Array(Language.allCases.prefix(5)), Array(Language.allCases.dropFirst(5))]

    let selected: Language
    let choose: (Language) -> Void
    @Environment(\.strings) private var t

    var body: some View {
        VStack(spacing: 14) {
            Text(t("Choose your language")).appFont(15, .semibold)
            VStack(spacing: 8) {
                ForEach(Self.rows, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(row, id: \.self, content: pill)
                    }
                }
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.white)
    }

    private func pill(_ language: Language) -> some View {
        Button { choose(language) } label: {
            HStack(spacing: 6) {
                Text(verbatim: language.flag).accessibilityHidden(true)
                Text(verbatim: language.name)
            }
        }
        .buttonStyle(NotchButtonStyle(isProminent: language == selected, height: 30))
        .accessibilityAddTraits(language == selected ? .isSelected : [])
    }
}
