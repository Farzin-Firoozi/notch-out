import CoreText
import Foundation

/// The languages of the app. Each has a file in `Resources/Languages`.
public enum Language: String, CaseIterable, Sendable {
    case english = "en", spanish = "es", portuguese = "pt-BR", turkish = "tr", russian = "ru"
    case persian = "fa", arabic = "ar", hindi = "hi", chinese = "zh-Hans", japanese = "ja"

    /// The closest match for the languages of the Mac, in order of preference.
    public static func best(for preferred: [String] = Locale.preferredLanguages) -> Language {
        let match = Bundle.preferredLocalizations(from: allCases.map(\.rawValue), forPreferences: preferred).first
        return match.flatMap(Language.init) ?? .english
    }

    /// Its name in the language itself, so people find their own.
    public var name: String {
        switch self {
        case .english: "English"
        case .spanish: "Español"
        case .portuguese: "Português (Brasil)"
        case .turkish: "Türkçe"
        case .russian: "Русский"
        case .persian: "فارسی"
        case .arabic: "العربية"
        case .hindi: "हिन्दी"
        case .chinese: "简体中文"
        case .japanese: "日本語"
        }
    }

    /// The flag people most often look for. A language has no flag of its own, so never show it without the name.
    public var flag: String {
        switch self {
        case .english: "🇺🇸"
        case .spanish: "🇪🇸"
        case .portuguese: "🇧🇷"
        case .turkish: "🇹🇷"
        case .russian: "🇷🇺"
        case .persian: "🇮🇷"
        case .arabic: "🇸🇦"
        case .hindi: "🇮🇳"
        case .chinese: "🇨🇳"
        case .japanese: "🇯🇵"
        }
    }

    public var isRightToLeft: Bool { self == .persian || self == .arabic }

    /// For dates. English keeps the order of the user's own region.
    public var locale: Locale {
        switch self {
        case .english where Locale.current.language.languageCode == .english: .current
        // Plain Arabic would use Latin digits.
        case .arabic: Locale(identifier: "ar@numbers=arab")
        default: Locale(identifier: rawValue)
        }
    }

    /// `nil` for the system font.
    public var fontName: String? { isRightToLeft ? "Vazirmatn" : nil }

    var digits: [Character]? {
        switch self {
        case .persian: Array("۰۱۲۳۴۵۶۷۸۹")
        case .arabic: Array("٠١٢٣٤٥٦٧٨٩")
        default: nil
        }
    }

    /// Makes the fonts in the package usable by name. Safe to call more than once.
    public static func registerFonts() { _ = fontsAreRegistered }

    private static let fontsAreRegistered: Bool = {
        guard let url = Bundle.module.url(forResource: "Vazirmatn", withExtension: "ttf") else { return false }
        return CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()
}

/// The text of the app in one language. The English text is the key, and stands in for whatever
/// a translation leaves out.
public struct Strings: Sendable {
    struct TranslatedTip: Codable { var text: String; var short: String? }
    struct File: Codable { var ui: [String: String]; var tips: [String: TranslatedTip] }

    public let language: Language
    private let ui: [String: String]
    private let translatedTips: [String: TranslatedTip]

    public init(_ language: Language) {
        let file = language == .english ? nil : try? Self.file(language)
        self.language = language
        ui = file?.ui ?? [:]
        translatedTips = file?.tips ?? [:]
    }

    static func file(_ language: Language) throws -> File {
        guard let url = Bundle.module.url(forResource: language.rawValue, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
    }

    /// - Parameter values: what to put in place of `{name}` in the text.
    public func callAsFunction(_ english: String, _ values: [String: String] = [:]) -> String {
        values.reduce(ui[english] ?? english) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
    }

    public func number(_ value: Int) -> String { digits(String(value)) }

    /// Writes the digits the way the language does.
    public func digits(_ text: String) -> String {
        guard let digits = language.digits else { return text }
        return String(text.map { $0.isASCII ? $0.wholeNumberValue.map { digits[$0] } ?? $0 : $0 })
    }

    /// The length of a break, such as "20s" or "1 min 30s".
    public func duration(_ duration: TimeInterval) -> String {
        let total = Int(duration.rounded()), (minutes, seconds) = total.quotientAndRemainder(dividingBy: 60)
        let parts = [
            minutes > 0 ? self("{minutes} min", ["minutes": number(minutes)]) : nil,
            seconds > 0 || minutes == 0 ? self("{seconds}s", ["seconds": number(seconds)]) : nil,
        ]
        return parts.compactMap { $0 }.joined(separator: " ")
    }

    public func tip(_ english: Tip) -> Tip {
        guard let translated = translatedTips[english.id] else { return english }
        return Tip(
            id: english.id, type: english.type, emoji: english.emoji, text: translated.text, short: translated.short
        )
    }
}
