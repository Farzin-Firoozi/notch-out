import AppKit

@main
enum NotchOutApp {
    @MainActor private static let delegate = AppDelegate()

    @MainActor static func main() {
        NSApplication.shared.delegate = delegate
        NSApplication.shared.run()
    }
}
