import Foundation
import ServiceManagement

@MainActor
final class LoginItemManager {
    static let shared = LoginItemManager()

    private init() {}

    /// macOS is the single source of truth; `.requiresApproval` counts as requested.
    var isRegisteredWithSystem: Bool {
        let status = SMAppService.mainApp.status
        return status == .enabled || status == .requiresApproval
    }

    var approvalNotice: String? {
        SMAppService.mainApp.status == .requiresApproval
            ? "macOS needs your approval. Turn on Nubilith in System Settings → General → Login Items & Extensions."
            : nil
    }

    func setEnabled(_ enabled: Bool) -> String? {
        do {
            if enabled && !isRegisteredWithSystem {
                try SMAppService.mainApp.register()
            } else if !enabled && isRegisteredWithSystem {
                try SMAppService.mainApp.unregister()
            }
            return approvalNotice
        } catch {
            return approvalNotice
                ?? "macOS did not change the login item (\(error.localizedDescription)). Ensure Nubilith is in /Applications and try again."
        }
    }
}
