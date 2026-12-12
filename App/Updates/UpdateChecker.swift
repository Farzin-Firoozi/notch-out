import Foundation
import NotchOutCore
import Observation

/// Asks GitHub for the latest release, once a week or when the user asks. It only tells the user;
/// it never downloads or installs anything. This is the app's only network request.
@MainActor @Observable
final class UpdateChecker {
    enum State: Equatable { case idle, checking, upToDate, failed }

    static let downloadPage = URL(string: "https://github.com/Farzin-Firoozi/notch-out/releases/latest")!
    static let homebrewCommand = "brew update && brew upgrade --cask notch-out"

    /// The outcome of the last check the user asked for.
    private(set) var state = State.idle
    /// A version newer than this one. Kept across restarts, until the app is updated.
    private(set) var available: AppVersion?
    let current: AppVersion?

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: @MainActor () -> Date
    @ObservationIgnored private let latestTag: @Sendable () async throws -> String
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var running: Task<Bool, Never>?

    private static let nextKey = "nextUpdateCheck", latestKey = "latestVersion"

    init(
        settings: AppSettings, defaults: UserDefaults = .standard,
        current: String? = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
        now: @escaping @MainActor () -> Date = { .now },
        latestTag: @escaping @Sendable () async throws -> String = UpdateChecker.latestTagOnGitHub
    ) {
        self.settings = settings
        self.defaults = defaults
        self.current = current.flatMap(AppVersion.init)
        self.now = now
        self.latestTag = latestTag
        offer(defaults.string(forKey: Self.latestKey).flatMap(AppVersion.init))
    }

    func start() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 60 * 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { _ = self?.checkIfDue() }
        }
        timer.tolerance = 10 * 60
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        checkIfDue()
    }

    /// Fails silently, and tries again a day later.
    @discardableResult
    func checkIfDue() -> Task<Void, Never>? {
        guard settings.values.checksForUpdates else { return nil }
        guard let next = defaults.object(forKey: Self.nextKey) as? Date else {
            defaults.set(now().addingTimeInterval(UpdateSchedule.firstDelay), forKey: Self.nextKey)
            return nil
        }
        guard UpdateSchedule.isDue(next: next, now: now()) else { return nil }
        defaults.set(now().addingTimeInterval(UpdateSchedule.retryDelay), forKey: Self.nextKey)
        return Task { _ = await check() }
    }

    func checkNow() async {
        guard state != .checking else { return }
        state = .checking
        state = await check() ? .upToDate : .failed
    }

    /// Joins a check that is already running.
    /// - Returns: whether GitHub gave a usable answer.
    private func check() async -> Bool {
        if let running { return await running.value }
        let task = Task { await ask() }
        running = task
        defer { running = nil }
        return await task.value
    }

    private func ask() async -> Bool {
        guard let latest = (try? await latestTag()).flatMap(AppVersion.init) else { return false }
        defaults.set(now().addingTimeInterval(UpdateSchedule.interval), forKey: Self.nextKey)
        defaults.set(latest.description, forKey: Self.latestKey)
        offer(latest)
        if state == .failed { state = .idle }
        return true
    }

    private func offer(_ latest: AppVersion?) {
        guard let latest, let current, latest > current else { return available = nil }
        available = latest
    }

    nonisolated static func latestTagOnGitHub() async throws -> String {
        struct Release: Decodable { let tag_name: String }
        var request = URLRequest(
            url: URL(string: "https://api.github.com/repos/Farzin-Firoozi/notch-out/releases/latest")!, timeoutInterval: 20
        )
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        // The default would also tell the version of the app and of macOS.
        request.setValue("NotchOut", forHTTPHeaderField: "User-Agent")
        // The default would tell the languages of the Mac.
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        // No cookies and nothing on disk.
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Release.self, from: data).tag_name
    }

    static var isInstalledWithHomebrew: Bool {
        ["/opt/homebrew", "/usr/local"].contains { FileManager.default.fileExists(atPath: $0 + "/Caskroom/notch-out") }
    }
}
