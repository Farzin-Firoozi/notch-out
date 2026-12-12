import Foundation
import Testing
@testable import NotchOutCore

@Suite struct TipsTests {
    @Test func bundledTipsAreComplete() throws {
        let tips = try TipsProvider.bundledTips()
        #expect(tips.count >= 25)
        #expect(Set(tips.map(\.id)).count == tips.count)
        for type in TipType.allCases {
            #expect(tips.filter { $0.type == type }.count > 1)
        }
        for tip in tips {
            // The notch is one line, so messages have to stay short.
            #expect(tip.message(duration: "1 min 30s").count <= 60, "\(tip.id)")
            #expect((tip.short == nil) == (tip.type == .micro || tip.type == .done), "\(tip.id)")
            #expect((tip.short ?? "").count <= 28, "\(tip.id)")
            if tip.type == .done { #expect(tip.text.count <= 24, "\(tip.id)") }
            #expect(!tip.emoji.isEmpty)
        }
    }

    @Test func neverRepeatsInARowAndUsesEveryTip() throws {
        var provider = TipsProvider(tips: try TipsProvider.bundledTips())
        for type in TipType.allCases {
            let ids = (0..<300).compactMap { _ in provider.next(type)?.id }
            #expect(ids.count == 300)
            #expect(zip(ids, ids.dropFirst()).allSatisfy { $0 != $1 })
            let all = Set(try TipsProvider.bundledTips().filter { $0.type == type }.map(\.id))
            #expect(Set(ids.prefix(all.count)) == all)
        }
    }

    @Test func copesWithOneOrNoTips() {
        var one = TipsProvider(tips: [Tip(id: "a", type: .eye, emoji: "", text: "")])
        #expect(one.next(.eye)?.id == "a")
        #expect(one.next(.eye)?.id == "a")
        #expect(one.next(.micro) == nil)
    }

    @Test(arguments: [(20, "20s"), (60, "1 min"), (120, "2 min"), (90, "1 min 30s")])
    func messageUsesTheConfiguredDuration(seconds: Int, expected: String) {
        let tip = Tip(id: "a", type: .eye, emoji: "", text: "Rest for {duration}")
        #expect(tip.message(duration: Strings(.english).duration(TimeInterval(seconds))) == "Rest for \(expected)")
    }
}
