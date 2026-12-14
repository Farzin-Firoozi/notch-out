import Foundation
import Testing
@testable import NotchOutCore

@Suite(.serialized) final class PreferencesTests {
    private let defaults = UserDefaults(suiteName: "NotchOutCoreTests")!

    init() { defaults.removePersistentDomain(forName: "NotchOutCoreTests") }
    deinit { defaults.removePersistentDomain(forName: "NotchOutCoreTests") }

    @Test func emptyStoreGivesDefaults() {
        #expect(Preferences(defaults) == Preferences())
        #expect(Preferences().scheduler == SchedulerSettings())
    }

    @Test func everythingSurvivesARestart() {
        var changed = Preferences()
        changed.eyeMinutes = 25
        changed.eyeSeconds = 30
        changed.movementMinutes = 90
        changed.movementDurationMinutes = 5
        changed.microTips = false
        changed.eyeRestMinutes = 7
        changed.movementRestMinutes = 12
        changed.countsPassiveTime = false
        changed.typing = .off
        changed.fullscreen = .always
        changed.microphone = .always
        changed.meetingApp = .off
        changed.meetingApps = ["com.example.call"]
        changed.display = .all
        changed.showsAsPill = true
        changed.showsTimeInMenuBar = true
        changed.sound = false
        changed.glow.strength = 0
        changed.glow.size = 130
        changed.glow.color = .pink
        changed.checksForUpdates = false
        changed.timerMinutes = 45
        changed.opensFromNotch = false
        changed.hapticFeedback = false
        changed.language = .persian
        // Fails when a new setting is added without being covered here.
        for (new, old) in zip(Mirror(reflecting: changed).children, Mirror(reflecting: Preferences()).children) {
            #expect("\(new.value)" != "\(old.value)", "\(new.label ?? "") is not changed by this test")
        }
        changed.save(to: defaults)
        #expect(Preferences(defaults) == changed)
    }

    @Test func badStoredValuesAreMadeSafe() {
        defaults.set(0, forKey: "eyeMinutes")
        defaults.set(99999, forKey: "movementMinutes")
        defaults.set("nonsense", forKey: "holdTyping")
        defaults.set(500, forKey: "glowStrength")
        defaults.set("nonsense", forKey: "glowColor")
        let loaded = Preferences(defaults)
        #expect(loaded.eyeMinutes == 5)
        #expect(loaded.movementMinutes == 240)
        #expect(loaded.typing == .upToTenMinutes)
        #expect(loaded.glow.strength == 60)
        #expect(loaded.glow.color == .white)
    }

    @Test func anEmptyMeetingListStaysEmpty() {
        var changed = Preferences()
        changed.meetingApps = []
        changed.save(to: defaults)
        #expect(Preferences(defaults).meetingApps.isEmpty)
    }

    @Test func holdPolicies() {
        var preferences = Preferences()
        preferences.typing = .off
        preferences.microphone = .always
        #expect(preferences.holding == [.fullscreen, .microphone, .meetingApp])
        #expect(preferences.scheduler.neverDuring == [.microphone])
    }
}
