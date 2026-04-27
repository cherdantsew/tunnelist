import Foundation
import ServiceManagement

enum LoginItemService {
    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // SwiftPM runs are not packaged .app bundles. The setting is still persisted,
            // and registration works once Tunnelist is distributed as a macOS app bundle.
        }
    }
}
