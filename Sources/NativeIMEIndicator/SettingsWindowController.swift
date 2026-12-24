import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let window: NSWindow
    private let actions: SettingsActions
    private let viewModel: SettingsViewModel

    init(
        settings: SettingsStore,
        status: AppStatus,
        initialTab: SettingsTab = .general,
        actions: SettingsActions
    ) {
        self.actions = actions
        let viewModel = SettingsViewModel()
        viewModel.selectedTab = initialTab
        self.viewModel = viewModel
        let rootView = SettingsView(
            settings: settings,
            status: status,
            model: viewModel,
            actions: actions
        )
        let hostingController = NSHostingController(rootView: rootView)
        window = NSWindow(contentViewController: hostingController)
        window.title = "Native IME Indicator 设置"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 780, height: 590))
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.center()
        window.setFrameAutosaveName("NativeIMEIndicatorSettingsWindow")
        super.init()
        window.delegate = self
    }

    func show() {
        actions.refreshCatalog()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        true
    }
}
