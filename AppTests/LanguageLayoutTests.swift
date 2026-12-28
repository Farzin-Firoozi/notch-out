import NotchOutCore
import SwiftUI
import Testing

/// Nothing wraps or gets cut in the notch, so every translation has to fit.
@MainActor @Suite(.serialized) final class LanguageLayoutTests {
    private var now: TimeInterval = 1000

    private func width(_ view: some View, _ strings: Strings) -> CGFloat {
        NSHostingView(rootView: view.localized(strings).fixedSize()).fittingSize.width
    }

    @Test(arguments: Language.allCases) func linesFitTheNotch(_ language: Language) throws {
        let strings = Strings(language)
        // The 720 pt panel, without the padding, the flared corners and the spring's overshoot.
        let limit: CGFloat = 640
        func check(_ content: NotchContent, _ id: String) {
            let width = width(NotchLineView(content: content, actions: NotchActions()), strings)
            #expect(width <= limit, "\(language.rawValue) \(id)")
        }
        for tip in try TipsProvider.bundledTips().map(strings.tip) {
            switch tip.type {
            case .micro: check(.tip(emoji: tip.emoji, message: tip.text), tip.id)
            case .done: check(.done(emoji: tip.emoji, message: tip.text), tip.id)
            case .eye, .movement:
                check(.nudge(emoji: tip.emoji, message: tip.message(duration: strings.duration(90))), tip.id)
                check(.countdown(emoji: tip.emoji, message: tip.short ?? "", remaining: 900, total: 900), tip.id)
            }
        }
        check(.starRequest, "star")
        check(.tip(emoji: "👋", message: strings("Hello! I'll look out for your eyes")), "hello")
        let timer = strings("Your {duration} timer is done", ["duration": strings.duration(720 * 60)])
        check(.tip(emoji: "⏰", message: timer), "timer")
    }

    @Test(arguments: Language.allCases) func theMenuFits(_ language: Language) throws {
        let defaults = UserDefaults(suiteName: "NotchOutLanguageTests")!
        defaults.removePersistentDomain(forName: "NotchOutLanguageTests")
        let settings = AppSettings(defaults: defaults)
        settings.values.language = language
        settings.values.microTips = false
        let breaks = BreakCoordinator(
            settings: settings, stats: StatsRecorder(file: FileManager.default.temporaryDirectory.appending(path: "NotchOutLanguage-\(UUID()).json")),
            tips: try TipsProvider.bundledTips(), notch: NotchController(displays: { [] }, reduceMotion: { true }),
            system: .init(now: { [unowned self] in now }, activity: { Activity() }, interruptions: { _, _ in [] }, play: { _ in }, open: { _ in }),
            adjust: { $0.eyeInterval = 4 }
        )
        let updates = UpdateChecker(settings: settings, defaults: defaults, current: "1.0.0", latestTag: { "v1.1.0" })
        let menu = MenuHomeView(breaks: breaks, updates: updates, close: {}, showsNotchRow: true)
        let limit = MenuPanel.contentWidth - 20
        breaks.tick()
        #expect(width(menu, settings.strings) <= limit, "\(language.rawValue) home")
        breaks.startTimer(minutes: 720)
        #expect(width(menu, settings.strings) <= limit, "\(language.rawValue) timer")
        breaks.cancelTimer()
        breaks.turnOffNotch(for: 12 * 60 * 60)
        #expect(width(menu, settings.strings) <= limit, "\(language.rawValue) notch off")
        breaks.turnOnNotch()
        breaks.pause(for: 12 * 60 * 60)
        #expect(width(menu, settings.strings) <= limit, "\(language.rawValue) paused")
        breaks.resume()
        for _ in 0..<5 { now += 1; breaks.tick() }
        #expect(breaks.status.mode == .nudge)
        #expect(width(menu, settings.strings) <= limit, "\(language.rawValue) nudge")
    }
}
