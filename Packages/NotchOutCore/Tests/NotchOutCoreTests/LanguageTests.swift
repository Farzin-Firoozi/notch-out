import CoreText
import Foundation
import Testing
@testable import NotchOutCore

@Suite struct LanguageTests {
    private static let translations = Language.allCases.filter { $0 != .english }

    private func placeholders(_ text: String) -> [String] {
        text.matches(of: /\{\w+\}/).map { String($0.output) }.sorted()
    }

    @Test(arguments: translations) func translationIsComplete(_ language: Language) throws {
        let english = try Strings.file(.english).ui, file = try Strings.file(language)
        #expect(Set(file.ui.keys) == Set(english.keys))
        for (key, text) in file.ui {
            #expect(!text.trimmingCharacters(in: .whitespaces).isEmpty, "\(key)")
            #expect(placeholders(text) == placeholders(key), "\(key)")
        }
        let tips = try TipsProvider.bundledTips()
        #expect(Set(file.tips.keys) == Set(tips.map(\.id)))
        for tip in tips {
            guard let translated = file.tips[tip.id] else { continue }
            #expect(!translated.text.isEmpty, "\(tip.id)")
            #expect(placeholders(translated.text) == placeholders(tip.text), "\(tip.id)")
            #expect((translated.short == nil) == (tip.short == nil), "\(tip.id)")
        }
    }

    /// `en.json` is the list translators start from, so it has to match the code.
    @Test func everyTextInTheCodeIsListed() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../..").standardized
        var used = Set(["White", "Blue", "Purple", "Pink", "Orange", "Green"])
        for folder in ["App", "Packages/NotchOutCore/Sources"] {
            let files = FileManager.default.enumerator(at: root.appending(path: folder), includingPropertiesForKeys: nil)
            for case let file as URL in files! where file.pathExtension == "swift" {
                let code = try String(contentsOf: file, encoding: .utf8)
                used.formUnion(code.matches(of: /\W(?:t|strings|self)\("([^"]+)"/).map { String($0.output.1) })
            }
        }
        let listed = try Strings.file(.english).ui
        #expect(Set(listed.keys) == used)
        #expect(listed.allSatisfy { $0.key == $0.value })
    }

    @Test(arguments: [
        (["fa-IR"], Language.persian), (["ar-EG", "en"], .arabic), (["pt-PT"], .portuguese), (["zh-Hans-CN"], .chinese),
        (["en-GB"], .english), (["is"], .english), (["is", "ja-JP"], .japanese), ([], .english),
    ])
    func followsTheMac(preferred: [String], expected: Language) {
        #expect(Language.best(for: preferred) == expected)
    }

    @Test func everyLanguageHasItsOwnFlag() {
        #expect(Set(Language.allCases.map(\.flag)).count == Language.allCases.count)
        #expect(Language.allCases.allSatisfy { $0.flag.count == 1 })
    }

    @Test func digitsAndFallback() {
        #expect(Strings(.persian).digits("12:34") == "۱۲:۳۴")
        #expect(Strings(.arabic).number(20) == "٢٠")
        #expect(Strings(.hindi).number(20) == "20")
        #expect(Strings(.persian)("Not translated {n}", ["n": "5"]) == "Not translated 5")
    }

    @Test func theFontIsThere() {
        Language.registerFonts()
        for case let name? in Set(Language.allCases.map(\.fontName)) {
            #expect(CTFontCopyFamilyName(CTFontCreateWithName(name as CFString, 13, nil)) as String == name)
        }
    }
}
