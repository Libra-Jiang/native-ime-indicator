import CoreGraphics
import Foundation
import IMEIndicatorCore

enum TestFailure: Error, CustomStringConvertible {
    case failed(String)

    var description: String {
        switch self {
        case let .failed(message):
            return message
        }
    }
}

func expect(
    _ condition: @autoclosure () -> Bool,
    _ message: String,
    file: StaticString = #file,
    line: UInt = #line
) throws {
    guard condition() else {
        throw TestFailure.failed("\(file):\(line): \(message)")
    }
}

func testHexColorRoundTripAndValidation() throws {
    let color = RGBAColor(hex: "#0077FFEB")
    try expect(color != nil, "Expected a valid eight-digit color")
    try expect(color?.hexString == "#0077ffeb", "Hex round trip failed")
    try expect(
        abs((color?.alpha ?? 0) - 235.0 / 255.0) < 0.0001,
        "Alpha channel was decoded incorrectly"
    )
    try expect(RGBAColor(hex: "#xyz") == nil, "Invalid hex must be rejected")
    try expect(RGBAColor(hex: "#12345") == nil, "Short hex must be rejected")
}

func testLanguageNormalization() throws {
    try expect(LanguageCatalog.normalize("zh-Hans") == "zh", "zh-Hans")
    try expect(LanguageCatalog.normalize("zh_Hant_TW") == "zh", "zh_Hant_TW")
    try expect(LanguageCatalog.normalize(" EN-us ") == "en", "EN-us")
    try expect(LanguageCatalog.normalize("") == "und", "Empty language")
}

func testCapsLockPriorityAndVisibility() throws {
    var configuration = AppConfiguration.default
    let chinese = InputState(
        languageCode: "zh",
        sourceID: "source.zh",
        sourceName: "Pinyin",
        capsLock: true
    )
    try expect(
        configuration.appearance(for: chinese)
            == .visible(color: configuration.capsLock.color, isCapsLock: true),
        "Caps Lock must take priority"
    )

    configuration.capsLock.isVisible = false
    configuration.colors["zh"]?.isVisible = false
    try expect(configuration.appearance(for: chinese) == .hidden, "Disabled colors hide")

    configuration.isEnabled = false
    try expect(configuration.appearance(for: chinese) == .hidden, "Global disable hides")
}

func testWildcardMatchingAndApplicationRules() throws {
    try expect(PatternMatcher.matches(pattern: "*", value: "Safari"), "Star wildcard")
    try expect(
        PatternMatcher.matches(pattern: "Google Chrome", value: "google chrome"),
        "Case-insensitive exact match"
    )
    try expect(
        PatternMatcher.matches(pattern: "com.apple.?code", value: "com.apple.Xcode"),
        "Question-mark wildcard"
    )
    try expect(!PatternMatcher.matches(pattern: "Code", value: "Xcode"), "Whole-string match")
    try expect(!PatternMatcher.matches(pattern: "", value: "Safari"), "Empty pattern")

    let rules = AutoSwitchConfiguration(
        isEnabled: true,
        enterNative: true,
        match: ["Safari", "com.apple.*"],
        exclude: ["com.apple.Terminal"]
    )
    try expect(
        rules.allows(appName: "Safari", bundleIdentifier: "com.apple.Safari"),
        "Safari should be allowed"
    )
    try expect(
        rules.allows(appName: "Notes", bundleIdentifier: "com.apple.Notes"),
        "Bundle pattern should allow Notes"
    )
    try expect(
        !rules.allows(appName: "Terminal", bundleIdentifier: "com.apple.Terminal"),
        "Exclusion should win"
    )
    try expect(
        !rules.allows(appName: "Chrome", bundleIdentifier: "com.google.Chrome"),
        "Unmatched app should be rejected"
    )
}

func testFocusTransitionStability() throws {
    var tracker = FocusTransitionTracker()
    try expect(tracker.update(isEditable: true, at: 0.00) == nil, "Initial pending state")
    try expect(tracker.update(isEditable: true, at: 0.05) == nil, "Still pending")
    try expect(
        tracker.update(isEditable: true, at: 0.13) == .enteredText,
        "Enter transition"
    )
    try expect(tracker.update(isEditable: false, at: 0.20) == nil, "Leave pending")
    try expect(tracker.update(isEditable: true, at: 0.25) == nil, "Pending transition cancelled")
    try expect(tracker.update(isEditable: false, at: 0.30) == nil, "Leave restarted")
    try expect(tracker.update(isEditable: false, at: 0.35) == nil, "Leave still pending")
    try expect(tracker.update(isEditable: false, at: 0.43) == .leftText, "Leave transition")
}

func testPlacementAndCoordinateConversion() throws {
    let follow = FollowConfiguration(
        isEnabled: true,
        size: 6,
        offsetX: 2,
        offsetY: 4,
        trackIntervalMilliseconds: 50
    )
    let converted = IndicatorPlacement.appKitRect(
        fromQuartz: CGRect(x: 100, y: 50, width: 2, height: 20),
        primaryScreenHeight: 900
    )
    try expect(
        converted == CGRect(x: 100, y: 830, width: 2, height: 20),
        "Quartz to AppKit conversion"
    )
    try expect(
        IndicatorPlacement.caretCenter(caretRectAppKit: converted, configuration: follow)
            == CGPoint(x: 103, y: 826),
        "Caret placement"
    )
    try expect(
        IndicatorPlacement.mouseCenter(pointer: CGPoint(x: 40, y: 80), configuration: follow)
            == CGPoint(x: 42, y: 76),
        "Mouse placement"
    )
    try expect(
        IndicatorPlacement.controlFallbackCaretRect(
            for: CGRect(x: 2_683, y: 1_024, width: 618, height: 36)
        ) == CGRect(x: 2_695, y: 1_034, width: 1, height: 16),
        "Control-frame caret fallback"
    )
}

func testConfigurationDefaultsAndNormalization() throws {
    let partial = Data(#"{"isEnabled":false}"#.utf8)
    let decoded = try JSONDecoder().decode(AppConfiguration.self, from: partial)
    try expect(!decoded.isEnabled, "Decoded explicit value")
    try expect(decoded.colors == AppConfiguration.defaultColors, "Default colors")
    try expect(decoded.caret == AppConfiguration.defaultCaret, "Default caret")

    var edited = decoded
    edited.colors["ZH-hans"] = LanguageColorPreference(
        color: RGBAColor(hex: "#11223344")!
    )
    edited.colors.removeValue(forKey: "zh")
    edited.caret.size = 1_000
    edited.autoSwitch.match = [" Safari ", ""]
    let normalized = edited.normalized()
    try expect(normalized.colors["zh"] != nil, "Language keys should normalize")
    try expect(normalized.caret.size == 40, "Caret size should clamp")
    try expect(normalized.autoSwitch.match == ["Safari"], "Rule whitespace should trim")
}

let tests: [(String, () throws -> Void)] = [
    ("hex color round trip and validation", testHexColorRoundTripAndValidation),
    ("language normalization", testLanguageNormalization),
    ("Caps Lock priority and visibility", testCapsLockPriorityAndVisibility),
    ("wildcard matching and application rules", testWildcardMatchingAndApplicationRules),
    ("focus transition stability", testFocusTransitionStability),
    ("placement and coordinate conversion", testPlacementAndCoordinateConversion),
    ("configuration defaults and normalization", testConfigurationDefaultsAndNormalization)
]

do {
    for (name, test) in tests {
        try test()
        print("PASS  \(name)")
    }
    print("\(tests.count) core tests passed")
} catch {
    fputs("FAIL  \(error)\n", stderr)
    exit(1)
}
