import AppKit
import IMEIndicatorCore
import SwiftUI

enum SettingsTab: String, Hashable {
    case general
    case appearance
    case autoSwitch
    case about
}

enum PreviewMode: String, CaseIterable, Identifiable {
    case live
    case english
    case chinese
    case capsLock

    var id: String { rawValue }

    var title: String {
        switch self {
        case .live:
            return "当前状态"
        case .english:
            return "英语"
        case .chinese:
            return "中文"
        case .capsLock:
            return "大写锁定"
        }
    }
}

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var selectedTab: SettingsTab = .general
    @Published var previewMode: PreviewMode = .live
    @Published var newLanguageCode = ""
    @Published var selectedApplicationID = ""
}

struct SettingsView: View {
    @ObservedObject var settings: SettingsStore
    @ObservedObject var status: AppStatus
    @ObservedObject var model: SettingsViewModel
    let actions: SettingsActions

    var body: some View {
        TabView(selection: $model.selectedTab) {
            generalView
                .tabItem {
                    Label("通用", systemImage: "gearshape")
                }
                .tag(SettingsTab.general)

            appearanceView
                .tabItem {
                    Label("外观", systemImage: "circle.lefthalf.filled")
                }
                .tag(SettingsTab.appearance)

            autoSwitchView
                .tabItem {
                    Label("自动切换", systemImage: "arrow.left.arrow.right")
                }
                .tag(SettingsTab.autoSwitch)

            aboutView
                .tabItem {
                    Label("关于", systemImage: "info.circle")
                }
                .tag(SettingsTab.about)
        }
        .frame(width: 780, height: 590)
        .onAppear {
            actions.refreshCatalog()
        }
    }

    private var generalView: some View {
        Form {
            Section("当前状态") {
                HStack(spacing: 14) {
                    previewDot
                    VStack(alignment: .leading, spacing: 3) {
                        Text(currentSourceTitle)
                            .font(.headline)
                        Text(currentStateDetail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if status.isCapsLockOn {
                        Label("Caps Lock", systemImage: "capslock.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.red)
                    }
                }
                .padding(.vertical, 3)
            }

            Section("显示") {
                Toggle("启用输入状态指示", isOn: $settings.configuration.isEnabled)
                Toggle("在文本光标附近显示", isOn: $settings.configuration.caret.isEnabled)
                Toggle("在鼠标指针附近显示", isOn: $settings.configuration.mouse.isEnabled)
                Text("同时开启时优先跟随文本光标；无法取得精确光标时先定位到输入区域左侧，再由鼠标指示兜底。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("权限") {
                HStack {
                    Image(
                        systemName: status.accessibilityTrusted
                            ? "checkmark.shield.fill"
                            : "exclamationmark.shield.fill"
                    )
                    .foregroundStyle(status.accessibilityTrusted ? .green : .orange)
                    Text(
                        status.accessibilityTrusted
                            ? "辅助功能权限已授权"
                            : "未授权：鼠标旁指示仍可用，光标跟随与自动切换不可用"
                    )
                    Spacer()
                    if !status.accessibilityTrusted {
                        Button("请求权限") {
                            actions.requestAccessibility()
                        }
                    }
                    Button("打开设置") {
                        actions.openAccessibilitySettings()
                    }
                }
                Text("应用只读取焦点控件的角色、选区范围和屏幕位置，不读取文本内容。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("启动") {
                Toggle(
                    "登录时自动启动",
                    isOn: Binding(
                        get: { status.launchAtLogin },
                        set: { actions.setLaunchAtLogin($0) }
                    )
                )
                Text(LoginItemManager.statusDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let saveError = settings.lastSaveError {
                    Text("配置保存失败：\(saveError)")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var appearanceView: some View {
        Form {
            Section("实时预览") {
                HStack(spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.primary.opacity(0.045))
                        previewDot
                    }
                    .frame(width: 120, height: 58)

                    VStack(alignment: .leading, spacing: 8) {
                        Picker("预览状态", selection: $model.previewMode) {
                            ForEach(PreviewMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .frame(width: 240)
                        Text(previewDescription)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }

            Section("光标指示") {
                Toggle("启用", isOn: $settings.configuration.caret.isEnabled)
                measurementRow(
                    title: "直径",
                    value: $settings.configuration.caret.size,
                    range: 2...24,
                    suffix: "pt"
                )
                offsetRows(
                    x: $settings.configuration.caret.offsetX,
                    y: $settings.configuration.caret.offsetY
                )
            }

            Section("鼠标指示") {
                Toggle("启用", isOn: $settings.configuration.mouse.isEnabled)
                measurementRow(
                    title: "直径",
                    value: $settings.configuration.mouse.size,
                    range: 2...24,
                    suffix: "pt"
                )
                offsetRows(
                    x: $settings.configuration.mouse.offsetX,
                    y: $settings.configuration.mouse.offsetY
                )
            }

            Section("语言颜色") {
                ForEach(orderedLanguageCodes, id: \.self) { code in
                    HStack(spacing: 10) {
                        Toggle("", isOn: visibilityBinding(for: code))
                            .labelsHidden()
                        Circle()
                            .fill(colorBinding(for: code).wrappedValue)
                            .frame(width: 14, height: 14)
                        Text(LanguageCatalog.displayName(for: code))
                        Spacer()
                        ColorPicker(
                            "",
                            selection: colorBinding(for: code),
                            supportsOpacity: true
                        )
                        .labelsHidden()
                        .frame(width: 44)
                    }
                }

                HStack(spacing: 10) {
                    Toggle("", isOn: $settings.configuration.capsLock.isVisible)
                        .labelsHidden()
                    Circle()
                        .fill(settings.configuration.capsLock.color.swiftUIColor)
                        .frame(width: 14, height: 14)
                    Text("大写锁定警示")
                        .fontWeight(.semibold)
                    Spacer()
                    ColorPicker(
                        "",
                        selection: capsColorBinding,
                        supportsOpacity: true
                    )
                    .labelsHidden()
                    .frame(width: 44)
                }

                HStack {
                    TextField("语言代码，例如 fr", text: $model.newLanguageCode)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit {
                            addLanguage(model.newLanguageCode)
                        }
                    Button("添加") {
                        addLanguage(model.newLanguageCode)
                    }
                    Menu("常用语言") {
                        ForEach(
                            LanguageCatalog.suggestedCodes.filter {
                                settings.configuration.colors[$0] == nil
                            },
                            id: \.self
                        ) { code in
                            Button(LanguageCatalog.displayName(for: code)) {
                                addLanguage(code)
                            }
                        }
                    }
                }
                Text("关闭某个语言的颜色开关即可在对应输入状态下隐藏指示球。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var autoSwitchView: some View {
        Form {
            Section("自动切换") {
                Toggle("启用自动切换", isOn: $settings.configuration.autoSwitch.isEnabled)
                Picker(
                    "进入可编辑文本框时",
                    selection: $settings.configuration.autoSwitch.enterNative
                ) {
                    Text("切换到首选本地输入法").tag(true)
                    Text("切换到英文").tag(false)
                }
                Text("离开文本框后切回英文。切换只发生在焦点状态改变时，不会阻止你在输入框内手动更换输入法。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !status.lastMessage.isEmpty {
                    Label(status.lastMessage, systemImage: "arrow.left.arrow.right.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("输入源") {
                Picker(
                    "中文 / 日文 / 韩文输入源",
                    selection: preferredNativeSourceBinding
                ) {
                    Text("自动选择").tag("")
                    ForEach(nativeSources) { source in
                        Text("\(source.name) · \(source.languageCode)")
                            .tag(source.id)
                    }
                }
                Picker(
                    "英文输入源",
                    selection: preferredEnglishSourceBinding
                ) {
                    Text("自动选择").tag("")
                    ForEach(englishSources) { source in
                        Text(source.name).tag(source.id)
                    }
                }
                Text("可选输入源来自 macOS 当前已启用且支持程序切换的输入法。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("应用规则") {
                ruleEditor(
                    title: "允许的应用",
                    help: "每行一个应用名称或 Bundle ID，支持 * 和 ? 通配符。填 * 表示全部应用。",
                    text: linesBinding(\.match)
                )
                ruleEditor(
                    title: "排除的应用",
                    help: "命中的排除规则优先于允许规则。",
                    text: linesBinding(\.exclude)
                )

                if !status.runningApplications.isEmpty {
                    Picker("运行中的应用", selection: $model.selectedApplicationID) {
                        Text("请选择应用").tag("")
                        ForEach(status.runningApplications) { application in
                            Text(application.name).tag(application.id)
                        }
                    }
                    HStack {
                        Button("加入允许列表") {
                            addSelectedApplication(toAllowList: true)
                        }
                        Button("加入排除列表") {
                            addSelectedApplication(toAllowList: false)
                        }
                        Spacer()
                        Button("允许全部应用") {
                            var configuration = settings.configuration
                            configuration.autoSwitch.match = ["*"]
                            configuration.autoSwitch.exclude = []
                            settings.configuration = configuration
                        }
                        Button("清空排除") {
                            var configuration = settings.configuration
                            configuration.autoSwitch.exclude = []
                            settings.configuration = configuration
                        }
                    }
                    .disabled(model.selectedApplicationID.isEmpty)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var aboutView: some View {
        VStack(spacing: 18) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
            VStack(spacing: 5) {
                Text("Native IME Indicator")
                    .font(.title2.weight(.semibold))
                Text("版本 \(appVersion)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("轻量、原生的 macOS 输入法状态指示器。\n纯 Swift / AppKit 实现，无第三方依赖、无网络请求、无遥测。")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            HStack {
                Button("检查更新") {
                    actions.checkForUpdates()
                }
                Button("GitHub 仓库") {
                    openURL("https://github.com/Libra-Jiang/native-ime-indicator")
                }
                Button("参考项目") {
                    openURL("https://github.com/HaujetZhao/IME-Indicator")
                }
            }
            Divider()
            Text("光标位置与自动切换依赖 macOS 辅助功能 AX API；各应用对 AX 的支持程度不同，无法取得光标时会回退到鼠标指针旁显示。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 560)
            Spacer()
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var previewState: InputState {
        switch model.previewMode {
        case .live:
            return status.inputState
        case .english:
            return InputState(
                languageCode: "en",
                sourceID: "preview",
                sourceName: "English"
            )
        case .chinese:
            return InputState(
                languageCode: "zh",
                sourceID: "preview",
                sourceName: "中文输入法"
            )
        case .capsLock:
            var state = status.inputState
            if state.languageCode == "und" {
                state.languageCode = "zh"
            }
            state.capsLock = true
            return state
        }
    }

    private var previewAppearance: IndicatorAppearance {
        settings.configuration.appearance(for: previewState)
    }

    @ViewBuilder
    private var previewDot: some View {
        if case let .visible(color, _) = previewAppearance {
            Circle()
                .fill(color.swiftUIColor)
                .frame(width: previewDiameter, height: previewDiameter)
                .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
        } else {
            Circle()
                .strokeBorder(
                    Color.secondary.opacity(0.6),
                    style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])
                )
                .frame(width: previewDiameter, height: previewDiameter)
        }
    }

    private var previewDiameter: CGFloat {
        let preferredSize = model.previewMode == .live && settings.configuration.caret.isEnabled
            ? settings.configuration.caret.size
            : settings.configuration.mouse.size
        return CGFloat(min(max(preferredSize, 7), 28))
    }

    private var previewDescription: String {
        switch previewAppearance {
        case let .visible(color, isCapsLock):
            return isCapsLock
                ? "大写锁定警示色 \(color.hexString.uppercased())"
                : "当前语言颜色 \(color.hexString.uppercased())"
        case .hidden:
            return "该状态下不显示指示球"
        }
    }

    private var currentSourceTitle: String {
        let language = LanguageCatalog.displayName(for: status.inputState.languageCode)
        let source = status.inputState.sourceName
        return source.isEmpty || source == "Unknown" ? language : "\(language) · \(source)"
    }

    private var currentStateDetail: String {
        if status.inputState.capsLock {
            return "Caps Lock 已开启，警示色优先于语言颜色"
        }
        return "Caps Lock 未开启"
    }

    private var orderedLanguageCodes: [String] {
        let preferredOrder = ["en", "zh", "ja", "ko"]
        let preferred = preferredOrder.filter {
            settings.configuration.colors[$0] != nil
        }
        let remaining = settings.configuration.colors.keys
            .filter { !preferredOrder.contains($0) }
            .sorted()
        return preferred + remaining
    }

    private var nativeSources: [InputSourceDescriptor] {
        status.inputSources.filter {
            ["zh", "ja", "ko"].contains($0.languageCode)
        }
    }

    private var englishSources: [InputSourceDescriptor] {
        status.inputSources.filter {
            $0.languageCode == "en"
        }
    }

    private var preferredNativeSourceBinding: Binding<String> {
        Binding(
            get: {
                settings.configuration.autoSwitch.preferredNativeSourceID ?? ""
            },
            set: { value in
                var configuration = settings.configuration
                configuration.autoSwitch.preferredNativeSourceID = value.isEmpty ? nil : value
                settings.configuration = configuration
            }
        )
    }

    private var preferredEnglishSourceBinding: Binding<String> {
        Binding(
            get: {
                settings.configuration.autoSwitch.preferredEnglishSourceID ?? ""
            },
            set: { value in
                var configuration = settings.configuration
                configuration.autoSwitch.preferredEnglishSourceID = value.isEmpty ? nil : value
                settings.configuration = configuration
            }
        )
    }

    private var capsColorBinding: Binding<Color> {
        Binding(
            get: { settings.configuration.capsLock.color.swiftUIColor },
            set: { newValue in
                var configuration = settings.configuration
                configuration.capsLock.color = RGBAColor(nsColor: NSColor(newValue))
                settings.configuration = configuration
            }
        )
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
            as? String ?? "development"
    }

    private func visibilityBinding(for code: String) -> Binding<Bool> {
        Binding(
            get: {
                settings.configuration.colors[code]?.isVisible ?? false
            },
            set: { isVisible in
                var configuration = settings.configuration
                configuration.colors[code]?.isVisible = isVisible
                settings.configuration = configuration
            }
        )
    }

    private func colorBinding(for code: String) -> Binding<Color> {
        Binding(
            get: {
                settings.configuration.colors[code]?.color.swiftUIColor ?? .orange
            },
            set: { newValue in
                var configuration = settings.configuration
                configuration.colors[code]?.color = RGBAColor(nsColor: NSColor(newValue))
                settings.configuration = configuration
            }
        )
    }

    private func measurementRow(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        suffix: String
    ) -> some View {
        LabeledContent(title) {
            HStack(spacing: 10) {
                Slider(value: value, in: range, step: 1)
                    .frame(width: 220)
                Text("\(Int(value.wrappedValue)) \(suffix)")
                    .monospacedDigit()
                    .frame(width: 48, alignment: .trailing)
            }
        }
    }

    private func offsetRows(
        x: Binding<Double>,
        y: Binding<Double>
    ) -> some View {
        HStack {
            Stepper(
                "水平 \(Int(x.wrappedValue)) pt",
                value: x,
                in: -100...100,
                step: 1
            )
            Spacer()
            Stepper(
                "垂直 \(Int(y.wrappedValue)) pt",
                value: y,
                in: -100...100,
                step: 1
            )
            Text("正数分别向右、向下")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func ruleEditor(
        title: String,
        help: String,
        text: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
            TextEditor(text: text)
                .font(.system(.body, design: .monospaced))
                .frame(height: 58)
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(Color.secondary.opacity(0.25))
                )
            Text(help)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func linesBinding(
        _ keyPath: WritableKeyPath<AutoSwitchConfiguration, [String]>
    ) -> Binding<String> {
        Binding(
            get: {
                settings.configuration.autoSwitch[keyPath: keyPath]
                    .joined(separator: "\n")
            },
            set: { text in
                var configuration = settings.configuration
                configuration.autoSwitch[keyPath: keyPath] = text
                    .components(separatedBy: .newlines)
                settings.configuration = configuration
            }
        )
    }

    private func addLanguage(_ rawCode: String) {
        let code = LanguageCatalog.normalize(rawCode)
        guard code.count >= 2,
              code.count <= 5,
              code != "und",
              code != "caps" else {
            status.lastMessage = "语言代码无效"
            return
        }
        if settings.configuration.colors[code] != nil {
            model.newLanguageCode = ""
            return
        }
        let palette = [
            "#8b5cf6eb",
            "#e6a800eb",
            "#ff4d6deb",
            "#16a34aeb",
            "#14b8a6eb",
            "#3b82f6eb"
        ]
        let color = RGBAColor(
            hex: palette[settings.configuration.colors.count % palette.count]
        ) ?? settings.configuration.capsLock.color
        var configuration = settings.configuration
        configuration.colors[code] = LanguageColorPreference(color: color)
        settings.configuration = configuration
        model.newLanguageCode = ""
        if !status.inputSources.contains(where: {
            $0.languageCode == code && ["zh", "ja", "ko"].contains(code)
        }) {
            status.lastMessage = "已添加 \(code) 的颜色规则"
        }
    }

    private func addSelectedApplication(toAllowList: Bool) {
        guard let application = status.runningApplications.first(where: {
            $0.id == model.selectedApplicationID
        }) else {
            return
        }
        let pattern = application.bundleIdentifier.isEmpty
            ? application.name
            : application.bundleIdentifier
        var configuration = settings.configuration
        if toAllowList {
            if configuration.autoSwitch.match == ["*"] {
                configuration.autoSwitch.match = [pattern]
            } else if !configuration.autoSwitch.match.contains(pattern) {
                configuration.autoSwitch.match.append(pattern)
            }
            status.lastMessage = "已允许 \(application.name)"
        } else if !configuration.autoSwitch.exclude.contains(pattern) {
            configuration.autoSwitch.exclude.append(pattern)
            status.lastMessage = "已排除 \(application.name)"
        }
        settings.configuration = configuration
        model.selectedApplicationID = ""
    }

    private func openURL(_ value: String) {
        guard let url = URL(string: value) else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}
