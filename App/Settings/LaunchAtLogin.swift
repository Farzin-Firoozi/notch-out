import Observation
import ServiceManagement

@MainActor @Observable
final class LaunchAtLogin {
    private(set) var status = SMAppService.mainApp.status
    private(set) var error: String?
    var needsApproval: Bool { status == .requiresApproval }

    var isOn: Bool {
        get { status == .enabled || status == .requiresApproval }
        set {
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                error = nil
            } catch {
                self.error = error.localizedDescription
            }
            refresh()
        }
    }

    /// The user can also change this in System Settings.
    func refresh() { status = SMAppService.mainApp.status }

    func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}
