#if DEBUG
import NotchOutCore
import Observation
import SwiftUI

/// Debug-only stand-in for the scheduler: plays the notch states so the look can be checked.
@MainActor @Observable
final class NotchPreview {
    @ObservationIgnored private let controller: NotchController
    @ObservationIgnored private var sequence: Task<Void, Never>?
    var preference: DisplayPreference {
        didSet { controller.preference = preference }
    }

    init(controller: NotchController) {
        self.controller = controller
        preference = controller.preference
        controller.model.actions = NotchActions(
            start: { [weak self] in self?.countdown() },
            snooze: { [weak self] in self?.hide() }
        )
    }

    func nudge() {
        play { controller in
            controller.show(.nudge(emoji: "👀", message: "Look at something ~6 m away for 20s"))
            try await Self.pause(.seconds(8))
        }
    }

    func countdown() {
        play { controller in
            for remaining in stride(from: 10, through: 1, by: -1) {
                controller.show(.countdown(emoji: "👀", message: "Look far away…", remaining: remaining, total: 10))
                try await Self.pause(.seconds(1))
            }
            controller.show(.done)
            try await Self.pause(.seconds(1.5))
        }
    }

    func hide() {
        sequence?.cancel()
        controller.hide()
    }

    /// A sleep that had already finished when the task was cancelled does not throw by itself.
    private static func pause(_ duration: Duration) async throws {
        try await Task.sleep(for: duration)
        try Task.checkCancellation()
    }

    private func play(_ steps: @escaping @MainActor (NotchController) async throws -> Void) {
        sequence?.cancel()
        sequence = Task { [controller] in
            do {
                try await steps(controller)
                controller.hide()
            } catch {} // Replaced by a newer sequence.
        }
    }
}

struct NotchPreviewMenu: View {
    @Bindable var preview: NotchPreview

    var body: some View {
        Section("Preview (debug)") {
            Button("Show Nudge") { preview.nudge() }
            Button("Show 10s Break") { preview.countdown() }
            Button("Hide") { preview.hide() }
            Picker("Display", selection: $preview.preference) {
                Text("Built-in").tag(DisplayPreference.builtIn)
                Text("Main").tag(DisplayPreference.main)
                Text("All").tag(DisplayPreference.all)
            }
        }
    }
}
#endif
