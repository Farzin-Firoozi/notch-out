import NotchOutCore
import SwiftUI

struct MenuRootView: View {
    let model: MenuModel
    let breaks: BreakCoordinator
    let updates: UpdateChecker
    let layout: NotchLayout
    let actions: MenuActions
    private let hasNotch = NSScreen.screens.contains { Display($0).notchSize != nil }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isExpanded: Bool { model.isOpen || reduceMotion }
    private var t: Strings { breaks.settings.strings }
    /// There is something to turn off.
    private var canTurnOffNotch: Bool { hasNotch && breaks.settings.values.opensFromNotch }
    private var notchTitle: String {
        breaks.status.notchReturnsIn.map { t("Notch is off, back in {time}", ["time": $0]) } ?? t("Turn off the notch")
    }

    var body: some View {
        Group {
            switch layout.style {
            case .notch(let size):
                content(headerHeight: size.height, gap: size.width)
                    .frame(width: isExpanded ? nil : size.width, height: isExpanded ? nil : size.height, alignment: .top)
                    .background(.black)
                    .clipShape(NotchShape(flare: isExpanded ? 10 : 0, bottomRadius: isExpanded ? 26 : 8))
                    .castsSurfaceShadow()
                    .opacity(reduceMotion && !model.isOpen ? 0 : 1)
            case .pill:
                content(headerHeight: 40, gap: 0)
                    .background(.black, in: .rect(cornerRadius: 24, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.12)) }
                    .castsSurfaceShadow()
                    .scaleEffect(isExpanded ? 1 : 0.9, anchor: .top)
                    .padding(.top, layout.rowOffset)
                    .opacity(model.isOpen ? 1 : 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
        // The menu leaves the keyboard to the active app, but should not look inactive.
        .environment(\.controlActiveState, .key)
        .localized(t)
    }

    /// - Parameter gap: the width of the notch, which the header has to leave free.
    private func content(headerHeight: CGFloat, gap: CGFloat) -> some View {
        VStack(spacing: 0) {
            header(gap: gap).frame(height: headerHeight)
            ZStack(alignment: .top) {
                switch model.page {
                case .home:
                    MenuHomeView(
                        breaks: breaks, updates: updates, close: actions.close,
                        showsNotchRow: model.showsNotchRow && canTurnOffNotch
                    )
                    .transition(.opacity)
                case .settings:
                    MenuSettingsView(
                        settings: breaks.settings, stats: breaks.stats, updates: updates,
                        chooseLanguage: { model.go(to: .languages) }, chooseApp: actions.chooseApp,
                        openGitHub: { breaks.openGitHub(); actions.close() }
                    )
                    .transition(.opacity)
                case .welcome, .languages:
                    MenuLanguagesView(selected: t.language, choose: choose).transition(.opacity)
                }
            }
        }
        .padding(.horizontal, 10)
        .frame(width: MenuPanel.contentWidth)
        .fixedSize()
        .opacity(model.isOpen ? 1 : 0)
    }

    private func choose(_ language: Language) {
        let isChange = language != t.language
        breaks.settings.values.language = language
        if model.page == .languages, !isChange { return model.go(to: .settings) }
        // The hello takes the place of the menu.
        breaks.greet()
        actions.close()
    }

    private var title: String {
        switch model.page {
        case .home, .welcome: "Notch Out"
        case .settings: t("Settings")
        case .languages: t("Language")
        }
    }

    /// The page the back button leads to.
    private var previousPage: MenuPage? {
        switch model.page {
        case .home, .welcome: nil
        case .settings: .home
        case .languages: .settings
        }
    }

    private func header(gap: CGFloat) -> some View {
        HStack(spacing: 4) {
            if let previousPage {
                HeaderButton(title: t("Back"), symbol: "chevron.backward") { model.go(to: previousPage) }
            }
            Text(title)
                .appFont(12.5, .semibold)
                .padding(.leading, previousPage == nil ? 8 : 0)
            Spacer(minLength: gap)
            if model.page == .home {
                if canTurnOffNotch {
                    HeaderButton(
                        title: notchTitle, symbol: "cursorarrow.slash",
                        isOn: model.showsNotchRow || breaks.status.notchReturnsIn != nil
                    ) { model.toggleNotchRow() }
                }
                HeaderButton(title: t("Settings"), symbol: "gearshape.fill") { model.go(to: .settings) }
                    .keyboardShortcut(",")
            }
            HeaderButton(title: t("Quit Notch Out"), symbol: "power") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
    }
}

private struct HeaderButton: View {
    let title: String
    let symbol: String
    /// Stays lit, also without the pointer over it.
    var isOn = false
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 26, height: 22)
                .background(.white.opacity(isHovering || isOn ? 0.18 : 0), in: .rect(cornerRadius: 7))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(title)
        .accessibilityLabel(title)
    }
}
