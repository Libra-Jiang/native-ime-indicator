import AppKit
import ApplicationServices
import IMEIndicatorCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settingsStore = SettingsStore()
    private let status = AppStatus()
    private let monitor = SystemInputSourceMonitor()
    private let caretLocator = AccessibilityCaretLocator()
    private let overlay = OverlayController()
    private lazy var autoSwitch = AutoSwitchController(monitor: monitor)

    private var settingsWindowController: SettingsWindowController?
    private var statusItem: NSStatusItem?
    private var statusHeaderItem: NSMenuItem?
    private var statusDetailItem: NSMenuItem?
    private var enabledItem: NSMenuItem?
    private var caretItem: NSMenuItem?
    private var mouseItem: NSMenuItem?
    private var autoSwitchItem: NSMenuItem?
    private var launchAtLoginItem: NSMenuItem?

    private var heartbeatTimer: Timer?
    private var lastStatePoll: TimeInterval = 0
    private var lastTrustPoll: TimeInterval = 0
    private var lastCaretPoll: TimeInterval = 0
    private var lastCatalogPoll: TimeInterval = 0
    private var lastRender: TimeInterval = 0
    private var latestCaretSnapshot = CaretSnapshot.empty

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        configureStatusItem()
        configureSettingsWindow()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(configurationDidChange),
            name: .imeIndicatorConfigurationDidChange,
            object: settingsStore
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        status.launchAtLogin = LoginItemManager.isEnabled
        status.accessibilityTrusted = AXIsProcessTrusted()
        refreshRuntimeState()
        refreshCatalog()
        updateStatusIcon()
        startHeartbeat()
        if CommandLine.arguments.contains("--open-settings") {
            DispatchQueue.main.async { [weak self] in
                self?.settingsWindowController?.show()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        settingsStore.saveNow()
        overlay.invalidateScreens()
        NotificationCenter.default.removeObserver(self)
    }

    private func configureSettingsWindow() {
        let actions = SettingsActions(
            requestAccessibility: { [weak self] in
                self?.requestAccessibility()
            },
            openAccessibilitySettings: { [weak self] in
                self?.openAccessibilitySettings()
            },
            setLaunchAtLogin: { [weak self] enabled in
                self?.setLaunchAtLogin(enabled)
            },
            checkForUpdates: { [weak self] in
                self?.checkForUpdates()
            },
            refreshCatalog: { [weak self] in
                self?.refreshCatalog()
            }
        )
        let arguments = CommandLine.arguments
        let initialTab: SettingsTab
        if let index = arguments.firstIndex(of: "--settings-tab"),
           arguments.indices.contains(index + 1),
           let requestedTab = SettingsTab(rawValue: arguments[index + 1]) {
            initialTab = requestedTab
        } else {
            initialTab = .general
        }
        settingsWindowController = SettingsWindowController(
            settings: settingsStore,
            status: status,
            initialTab: initialTab,
            actions: actions
        )
    }

    private func configureStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.imagePosition = .imageOnly
        item.button?.toolTip = "Native IME Indicator"

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self

        let header = NSMenuItem(title: "正在读取输入法…", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        statusHeaderItem = header

        let detail = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        detail.isEnabled = false
        menu.addItem(detail)
        statusDetailItem = detail
        menu.addItem(.separator())

        let enabled = menuItem("启用指示器", #selector(toggleEnabled))
        menu.addItem(enabled)
        enabledItem = enabled
        let caret = menuItem("在文本光标附近显示", #selector(toggleCaret))
        menu.addItem(caret)
        caretItem = caret
        let mouse = menuItem("在鼠标指针附近显示", #selector(toggleMouse))
        menu.addItem(mouse)
        mouseItem = mouse
        let auto = menuItem("自动切换输入法", #selector(toggleAutoSwitch))
        menu.addItem(auto)
        autoSwitchItem = auto

        menu.addItem(.separator())
        let settings = menuItem("设置…", #selector(openSettings), keyEquivalent: ",")
        menu.addItem(settings)
        menu.addItem(menuItem("辅助功能权限…", #selector(requestAccessibility)))
        let login = menuItem("登录时自动启动", #selector(toggleLaunchAtLogin))
        menu.addItem(login)
        launchAtLoginItem = login
        menu.addItem(.separator())
        menu.addItem(menuItem("检查更新…", #selector(checkForUpdates)))
        menu.addItem(menuItem("关于 Native IME Indicator", #selector(showAbout)))
        menu.addItem(.separator())
        menu.addItem(menuItem("退出 Native IME Indicator", #selector(quit), keyEquivalent: "q"))

        item.menu = menu
        statusItem = item
        updateMenu()
    }

    private func menuItem(
        _ title: String,
        _ action: Selector,
        keyEquivalent: String = ""
    ) -> NSMenuItem {
        let item = NSMenuItem(
            title: title,
            action: action,
            keyEquivalent: keyEquivalent
        )
        item.target = self
        return item
    }

    private func startHeartbeat() {
        let timer = Timer(
            timeInterval: 1.0 / 60.0,
            target: self,
            selector: #selector(heartbeatTimerFired(_:)),
            userInfo: nil,
            repeats: true
        )
        timer.tolerance = 0.005
        RunLoop.main.add(timer, forMode: .common)
        heartbeatTimer = timer
    }

    @objc private func heartbeatTimerFired(_ timer: Timer) {
        heartbeat()
    }

    private func heartbeat() {
        let now = ProcessInfo.processInfo.systemUptime
        let configuration = settingsStore.configuration

        if now - lastTrustPoll >= 1.0 {
            let trusted = AXIsProcessTrusted()
            if trusted != status.accessibilityTrusted {
                status.accessibilityTrusted = trusted
                updateMenu()
            }
            lastTrustPoll = now
        }

        if now - lastStatePoll >= Double(configuration.statePollIntervalMilliseconds) / 1_000 {
            refreshRuntimeState()
            lastStatePoll = now
        }

        let caretInterval = Double(configuration.caret.trackIntervalMilliseconds) / 1_000
        if now - lastCaretPoll >= caretInterval {
            pollCaret(at: now)
            lastCaretPoll = now
        }

        if now - lastCatalogPoll >= 2.0 {
            refreshCatalog()
            lastCatalogPoll = now
        }

        let renderInterval = Double(configuration.displayRefreshIntervalMilliseconds) / 1_000
        if now - lastRender >= renderInterval {
            renderOverlay()
            lastRender = now
        }
    }

    private func refreshRuntimeState() {
        let state = monitor.currentState()
        if state != status.inputState {
            status.inputState = state
            updateStatusIcon()
            updateMenu()
        }
        if ["zh", "ja", "ko"].contains(state.languageCode),
           !state.sourceID.isEmpty,
           settingsStore.configuration.autoSwitch.lastUsedNativeSourceID != state.sourceID {
            var configuration = settingsStore.configuration
            configuration.autoSwitch.lastUsedNativeSourceID = state.sourceID
            settingsStore.configuration = configuration
        }
    }

    private func refreshCatalog() {
        let sources = monitor.availableSources()
        if sources != status.inputSources {
            status.inputSources = sources
        }

        var applications: [RunningApplicationOption] = []
        var seen = Set<String>()
        for application in NSWorkspace.shared.runningApplications {
            guard application.activationPolicy == .regular,
                  !application.isTerminated,
                  application.bundleIdentifier != Bundle.main.bundleIdentifier,
                  let name = application.localizedName,
                  !name.isEmpty else {
                continue
            }
            let bundleIdentifier = application.bundleIdentifier ?? ""
            let identifier = bundleIdentifier.isEmpty ? name : bundleIdentifier
            guard seen.insert(identifier).inserted else {
                continue
            }
            applications.append(
                RunningApplicationOption(
                    id: identifier,
                    name: name,
                    bundleIdentifier: bundleIdentifier
                )
            )
        }
        applications.sort {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        if applications != status.runningApplications {
            status.runningApplications = applications
        }
        status.launchAtLogin = LoginItemManager.isEnabled
    }

    private func pollCaret(at time: TimeInterval) {
        latestCaretSnapshot = status.accessibilityTrusted
            ? caretLocator.snapshot()
            : .empty

        if let message = autoSwitch.process(
            snapshot: latestCaretSnapshot,
            frontmostApplication: NSWorkspace.shared.frontmostApplication,
            configuration: settingsStore.configuration,
            currentState: status.inputState,
            accessibilityTrusted: status.accessibilityTrusted,
            at: time
        ) {
            status.lastMessage = message
            refreshRuntimeState()
        }
    }

    private func renderOverlay() {
        let configuration = settingsStore.configuration
        guard case let .visible(color, _) = configuration.appearance(
            for: status.inputState
        ) else {
            overlay.hide()
            return
        }

        if configuration.caret.isEnabled,
           let quartzRect = latestCaretSnapshot.quartzRect,
           let primaryScreen = NSScreen.screens.first {
            let appKitRect = IndicatorPlacement.appKitRect(
                fromQuartz: quartzRect,
                primaryScreenHeight: primaryScreen.frame.maxY
            )
            let center = IndicatorPlacement.caretCenter(
                caretRectAppKit: appKitRect,
                configuration: configuration.caret
            )
            overlay.show(
                color: color,
                center: center,
                diameter: configuration.caret.size
            )
            return
        }

        if configuration.mouse.isEnabled {
            let center = IndicatorPlacement.mouseCenter(
                pointer: NSEvent.mouseLocation,
                configuration: configuration.mouse
            )
            overlay.show(
                color: color,
                center: center,
                diameter: configuration.mouse.size
            )
            return
        }
        overlay.hide()
    }

    private func updateStatusIcon() {
        guard let button = statusItem?.button else {
            return
        }
        let image = NSImage(size: NSSize(width: 18, height: 18))
        image.lockFocus()
        let circleRect = NSRect(x: 4.5, y: 4.5, width: 9, height: 9)
        let path = NSBezierPath(ovalIn: circleRect)
        if case let .visible(color, _) = settingsStore.configuration.appearance(
            for: status.inputState
        ) {
            color.nsColor.setFill()
            path.fill()
        } else {
            NSColor.secondaryLabelColor.setStroke()
            path.lineWidth = 1.5
            path.stroke()
        }
        image.unlockFocus()
        image.isTemplate = false
        button.image = image
        button.appearsDisabled = !settingsStore.configuration.isEnabled
        button.setAccessibilityLabel(statusHeaderTitle)
    }

    private var statusHeaderTitle: String {
        let state = status.inputState
        let language = LanguageCatalog.displayName(for: state.languageCode)
        if state.sourceName.isEmpty || state.sourceName == "Unknown" {
            return language
        }
        return "\(language) · \(state.sourceName)"
    }

    private func updateMenu() {
        let configuration = settingsStore.configuration
        var header = statusHeaderTitle
        if !configuration.isEnabled {
            header += " · 已暂停"
        }
        statusHeaderItem?.title = header

        var details: [String] = []
        details.append(status.inputState.capsLock ? "Caps Lock 已开启" : "Caps Lock 未开启")
        details.append(status.accessibilityTrusted ? "辅助功能已授权" : "辅助功能未授权")
        statusDetailItem?.title = details.joined(separator: " · ")

        setCheck(enabledItem, configuration.isEnabled)
        setCheck(caretItem, configuration.caret.isEnabled)
        setCheck(mouseItem, configuration.mouse.isEnabled)
        setCheck(autoSwitchItem, configuration.autoSwitch.isEnabled)
        setCheck(launchAtLoginItem, status.launchAtLogin)
        autoSwitchItem?.isEnabled = status.accessibilityTrusted
    }

    private func setCheck(_ item: NSMenuItem?, _ isOn: Bool) {
        item?.state = isOn ? .on : .off
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshRuntimeState()
        refreshCatalog()
        updateMenu()
    }

    @objc private func configurationDidChange() {
        updateStatusIcon()
        updateMenu()
    }

    @objc private func screenParametersDidChange() {
        overlay.invalidateScreens()
        lastRender = 0
    }

    @objc private func toggleEnabled() {
        mutateConfiguration { $0.isEnabled.toggle() }
    }

    @objc private func toggleCaret() {
        mutateConfiguration { $0.caret.isEnabled.toggle() }
    }

    @objc private func toggleMouse() {
        mutateConfiguration { $0.mouse.isEnabled.toggle() }
    }

    @objc private func toggleAutoSwitch() {
        guard status.accessibilityTrusted else {
            requestAccessibility()
            return
        }
        mutateConfiguration { $0.autoSwitch.isEnabled.toggle() }
    }

    @objc private func toggleLaunchAtLogin() {
        setLaunchAtLogin(!status.launchAtLogin)
    }

    private func mutateConfiguration(_ mutation: (inout AppConfiguration) -> Void) {
        var configuration = settingsStore.configuration
        mutation(&configuration)
        settingsStore.configuration = configuration
    }

    @objc private func openSettings() {
        settingsWindowController?.show()
    }

    @objc private func requestAccessibility() {
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [promptKey: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        status.accessibilityTrusted = AXIsProcessTrusted()
        lastTrustPoll = ProcessInfo.processInfo.systemUptime
        updateMenu()
    }

    @objc private func openAccessibilitySettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        ) else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LoginItemManager.setEnabled(enabled)
            status.launchAtLogin = LoginItemManager.isEnabled
            status.lastMessage = "登录时自动启动：\(LoginItemManager.statusDescription)"
        } catch {
            status.launchAtLogin = LoginItemManager.isEnabled
            status.lastMessage = "开机启动设置失败：\(error.localizedDescription)"
        }
        updateMenu()
    }

    @objc private func checkForUpdates() {
        guard let url = URL(
            string: "https://github.com/Libra-Jiang/native-ime-indicator/releases/latest"
        ) else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    @objc private func showAbout() {
        let version = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "development"
        NSApp.orderFrontStandardAboutPanel(
            options: [
                .applicationName: "Native IME Indicator",
                .applicationVersion: version,
                .credits: NSAttributedString(
                    string: "Native macOS IME and Caps Lock indicator.\nInspired by HaujetZhao/IME-Indicator (MIT)."
                )
            ]
        )
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
