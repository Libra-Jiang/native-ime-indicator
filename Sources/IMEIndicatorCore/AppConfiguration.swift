import Foundation

public struct LanguageColorPreference: Codable, Equatable, Sendable {
    public var color: RGBAColor
    public var isVisible: Bool

    public init(color: RGBAColor, isVisible: Bool = true) {
        self.color = color
        self.isVisible = isVisible
    }
}

public struct FollowConfiguration: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var size: Double
    public var offsetX: Double
    public var offsetY: Double
    public var trackIntervalMilliseconds: Int

    public init(
        isEnabled: Bool,
        size: Double,
        offsetX: Double,
        offsetY: Double,
        trackIntervalMilliseconds: Int
    ) {
        self.isEnabled = isEnabled
        self.size = size
        self.offsetX = offsetX
        self.offsetY = offsetY
        self.trackIntervalMilliseconds = trackIntervalMilliseconds
    }
}

public struct AutoSwitchConfiguration: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var enterNative: Bool
    public var match: [String]
    public var exclude: [String]
    public var preferredNativeSourceID: String?
    public var preferredEnglishSourceID: String?
    public var lastUsedNativeSourceID: String?

    public init(
        isEnabled: Bool,
        enterNative: Bool,
        match: [String],
        exclude: [String],
        preferredNativeSourceID: String? = nil,
        preferredEnglishSourceID: String? = nil,
        lastUsedNativeSourceID: String? = nil
    ) {
        self.isEnabled = isEnabled
        self.enterNative = enterNative
        self.match = match
        self.exclude = exclude
        self.preferredNativeSourceID = preferredNativeSourceID
        self.preferredEnglishSourceID = preferredEnglishSourceID
        self.lastUsedNativeSourceID = lastUsedNativeSourceID
    }

    public func allows(appName: String, bundleIdentifier: String) -> Bool {
        let candidates = [appName, bundleIdentifier].filter { !$0.isEmpty }
        let isMatched = match.contains { pattern in
            candidates.contains { PatternMatcher.matches(pattern: pattern, value: $0) }
        }
        guard isMatched else {
            return false
        }
        return !exclude.contains { pattern in
            candidates.contains { PatternMatcher.matches(pattern: pattern, value: $0) }
        }
    }
}

public struct AppConfiguration: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var isEnabled: Bool
    public var colors: [String: LanguageColorPreference]
    public var capsLock: LanguageColorPreference
    public var caret: FollowConfiguration
    public var mouse: FollowConfiguration
    public var autoSwitch: AutoSwitchConfiguration
    public var statePollIntervalMilliseconds: Int
    public var displayRefreshIntervalMilliseconds: Int

    public init(
        schemaVersion: Int = AppConfiguration.currentSchemaVersion,
        isEnabled: Bool = true,
        colors: [String: LanguageColorPreference] = AppConfiguration.defaultColors,
        capsLock: LanguageColorPreference = AppConfiguration.defaultCapsLock,
        caret: FollowConfiguration = AppConfiguration.defaultCaret,
        mouse: FollowConfiguration = AppConfiguration.defaultMouse,
        autoSwitch: AutoSwitchConfiguration = AppConfiguration.defaultAutoSwitch,
        statePollIntervalMilliseconds: Int = 100,
        displayRefreshIntervalMilliseconds: Int = 33
    ) {
        self.schemaVersion = schemaVersion
        self.isEnabled = isEnabled
        self.colors = colors
        self.capsLock = capsLock
        self.caret = caret
        self.mouse = mouse
        self.autoSwitch = autoSwitch
        self.statePollIntervalMilliseconds = statePollIntervalMilliseconds
        self.displayRefreshIntervalMilliseconds = displayRefreshIntervalMilliseconds
    }

    public static let defaultColors: [String: LanguageColorPreference] = [
        "en": LanguageColorPreference(color: RGBAColor(hex: "#0077ffeb")!),
        "zh": LanguageColorPreference(color: RGBAColor(hex: "#ff7800eb")!),
        "ja": LanguageColorPreference(color: RGBAColor(hex: "#e91e63eb")!),
        "ko": LanguageColorPreference(color: RGBAColor(hex: "#00c48ceb")!)
    ]

    public static let defaultCapsLock = LanguageColorPreference(
        color: RGBAColor(hex: "#ff3b30f5")!
    )

    public static let defaultCaret = FollowConfiguration(
        isEnabled: true,
        size: 6,
        offsetX: 0,
        offsetY: 3,
        trackIntervalMilliseconds: 50
    )

    public static let defaultMouse = FollowConfiguration(
        isEnabled: true,
        size: 7,
        offsetX: 8,
        offsetY: 8,
        trackIntervalMilliseconds: 33
    )

    public static let defaultAutoSwitch = AutoSwitchConfiguration(
        isEnabled: true,
        enterNative: true,
        match: ["*"],
        exclude: [
            "Native IME Indicator",
            "NativeIMEIndicator",
            "com.librajiang.NativeIMEIndicator"
        ]
    )

    public static let `default` = AppConfiguration()

    public func appearance(for state: InputState) -> IndicatorAppearance {
        guard isEnabled else {
            return .hidden
        }
        if state.capsLock, capsLock.isVisible {
            return .visible(color: capsLock.color, isCapsLock: true)
        }
        guard let preference = colors[LanguageCatalog.normalize(state.languageCode)],
              preference.isVisible else {
            return .hidden
        }
        return .visible(color: preference.color, isCapsLock: false)
    }

    public func normalized() -> AppConfiguration {
        var copy = self
        copy.schemaVersion = Self.currentSchemaVersion
        var normalizedColors: [String: LanguageColorPreference] = [:]
        for (key, value) in colors {
            normalizedColors[LanguageCatalog.normalize(key)] = value
        }
        copy.colors = normalizedColors
        copy.caret.size = min(max(copy.caret.size, 2), 40)
        copy.caret.offsetX = min(max(copy.caret.offsetX, -200), 200)
        copy.caret.offsetY = min(max(copy.caret.offsetY, -200), 200)
        copy.caret.trackIntervalMilliseconds = min(
            max(copy.caret.trackIntervalMilliseconds, 16),
            1_000
        )
        copy.mouse.size = min(max(copy.mouse.size, 2), 40)
        copy.mouse.offsetX = min(max(copy.mouse.offsetX, -200), 200)
        copy.mouse.offsetY = min(max(copy.mouse.offsetY, -200), 200)
        copy.mouse.trackIntervalMilliseconds = min(
            max(copy.mouse.trackIntervalMilliseconds, 16),
            1_000
        )
        copy.statePollIntervalMilliseconds = min(
            max(copy.statePollIntervalMilliseconds, 30),
            2_000
        )
        copy.displayRefreshIntervalMilliseconds = min(
            max(copy.displayRefreshIntervalMilliseconds, 16),
            200
        )
        copy.autoSwitch.match = copy.autoSwitch.match
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        copy.autoSwitch.exclude = copy.autoSwitch.exclude
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return copy
    }

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case isEnabled
        case colors
        case capsLock
        case caret
        case mouse
        case autoSwitch
        case statePollIntervalMilliseconds
        case displayRefreshIntervalMilliseconds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppConfiguration.default
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion)
            ?? defaults.schemaVersion
        isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled)
            ?? defaults.isEnabled
        colors = try container.decodeIfPresent(
            [String: LanguageColorPreference].self,
            forKey: .colors
        ) ?? defaults.colors
        capsLock = try container.decodeIfPresent(
            LanguageColorPreference.self,
            forKey: .capsLock
        ) ?? defaults.capsLock
        caret = try container.decodeIfPresent(
            FollowConfiguration.self,
            forKey: .caret
        ) ?? defaults.caret
        mouse = try container.decodeIfPresent(
            FollowConfiguration.self,
            forKey: .mouse
        ) ?? defaults.mouse
        autoSwitch = try container.decodeIfPresent(
            AutoSwitchConfiguration.self,
            forKey: .autoSwitch
        ) ?? defaults.autoSwitch
        statePollIntervalMilliseconds = try container.decodeIfPresent(
            Int.self,
            forKey: .statePollIntervalMilliseconds
        ) ?? defaults.statePollIntervalMilliseconds
        displayRefreshIntervalMilliseconds = try container.decodeIfPresent(
            Int.self,
            forKey: .displayRefreshIntervalMilliseconds
        ) ?? defaults.displayRefreshIntervalMilliseconds
    }
}
