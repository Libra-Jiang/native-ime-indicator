import Combine
import Foundation
import IMEIndicatorCore

struct RunningApplicationOption: Identifiable, Hashable {
    var id: String
    var name: String
    var bundleIdentifier: String
}

struct SettingsActions {
    var requestAccessibility: () -> Void
    var openAccessibilitySettings: () -> Void
    var setLaunchAtLogin: (Bool) -> Void
    var checkForUpdates: () -> Void
    var refreshCatalog: () -> Void
}

@MainActor
final class AppStatus: ObservableObject {
    @Published var inputState = InputState.unknown
    @Published var accessibilityTrusted = false
    @Published var launchAtLogin = false
    @Published var inputSources: [InputSourceDescriptor] = []
    @Published var runningApplications: [RunningApplicationOption] = []
    @Published var lastMessage = "输入法状态会在菜单栏实时更新"

    var isCapsLockOn: Bool {
        inputState.capsLock
    }
}
