import AppKit

enum Chime: String, CaseIterable {
    case tip, nudge, success
}

/// Plays the app's soft chimes.
@MainActor
final class SoundPlayer {
    private static let volume: Float = 0.5
    private var sounds: [Chime: NSSound] = [:]

    func play(_ chime: Chime) {
        guard let sound = sounds[chime] ?? load(chime) else { return }
        // One at a time: a new chime cuts the tail of the last.
        sounds.values.forEach { $0.stop() }
        sound.play()
    }

    private func load(_ chime: Chime) -> NSSound? {
        guard let url = Bundle.main.url(forResource: chime.rawValue, withExtension: "m4a"),
              let sound = NSSound(contentsOf: url, byReference: false) else {
            assertionFailure("Missing sound: \(chime.rawValue)")
            return nil
        }
        sound.volume = Self.volume
        sounds[chime] = sound
        return sound
    }
}
