import Foundation
import ServiceManagement

enum LoginItemManager {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static var statusDescription: String {
        switch SMAppService.mainApp.status {
        case .enabled:
            return "已启用"
        case .requiresApproval:
            return "需要在系统设置中批准"
        case .notFound:
            return "系统未找到应用"
        case .notRegistered:
            return "未启用"
        @unknown default:
            return "状态未知"
        }
    }

    static func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
