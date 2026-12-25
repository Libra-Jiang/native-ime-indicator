import AppKit
import Foundation
import IMEIndicatorCore

@MainActor
final class AutoSwitchController {
    private let monitor: SystemInputSourceMonitor
    private var tracker = FocusTransitionTracker()
    private var lastAppKey: String?
    private var lastEffectiveEditable = false
    private var lastNativeSourceID: String?

    init(monitor: SystemInputSourceMonitor) {
        self.monitor = monitor
    }

    func reset() {
        tracker.reset()
        lastAppKey = nil
        lastEffectiveEditable = false
    }

    func process(
        snapshot: CaretSnapshot,
        frontmostApplication: NSRunningApplication?,
        configuration: AppConfiguration,
        currentState: InputState,
        accessibilityTrusted: Bool,
        at time: TimeInterval
    ) -> String? {
        guard accessibilityTrusted,
              configuration.autoSwitch.isEnabled,
              let frontmostApplication,
              frontmostApplication.bundleIdentifier != Bundle.main.bundleIdentifier else {
            reset()
            return nil
        }
        if lastNativeSourceID == nil {
            lastNativeSourceID = configuration.autoSwitch.lastUsedNativeSourceID
        }
        if ["zh", "ja", "ko"].contains(currentState.languageCode),
           !currentState.sourceID.isEmpty {
            lastNativeSourceID = currentState.sourceID
        }

        let appName = frontmostApplication.localizedName
            ?? frontmostApplication.executableURL?.lastPathComponent
            ?? ""
        let bundleIdentifier = frontmostApplication.bundleIdentifier ?? ""
        let allowed = configuration.autoSwitch.allows(
            appName: appName,
            bundleIdentifier: bundleIdentifier
        )
        let effectiveEditable = allowed && snapshot.isEditableTextFocused
        let appKey = bundleIdentifier.isEmpty ? appName : bundleIdentifier

        if appKey != lastAppKey {
            let wasEditable = lastEffectiveEditable
            lastAppKey = appKey
            tracker.reset(initialState: effectiveEditable)
            lastEffectiveEditable = effectiveEditable

            if wasEditable, !effectiveEditable {
                return switchSource(
                    trigger: .leftText,
                    configuration: configuration,
                    currentState: currentState
                )
            }
            if effectiveEditable {
                return switchSource(
                    trigger: .enteredText,
                    configuration: configuration,
                    currentState: currentState
                )
            }
            return nil
        }

        guard let trigger = tracker.update(
            isEditable: effectiveEditable,
            at: time,
            settleDelay: 0.12
        ) else {
            return nil
        }
        lastEffectiveEditable = effectiveEditable
        return switchSource(
            trigger: trigger,
            configuration: configuration,
            currentState: currentState
        )
    }

    private func switchSource(
        trigger: AutoSwitchTrigger,
        configuration: AppConfiguration,
        currentState: InputState
    ) -> String? {
        let sources = monitor.availableSources()
        let englishSource = preferredEnglishSource(
            configuration: configuration,
            sources: sources
        )
        let target: InputSourceDescriptor?
        let reason: String

        switch trigger {
        case .leftText:
            target = englishSource
            reason = "离开输入框"
        case .enteredText:
            if configuration.autoSwitch.enterNative {
                target = preferredNativeSource(
                    configuration: configuration,
                    sources: sources,
                    englishSource: englishSource
                )
                reason = "进入输入框"
            } else {
                target = englishSource
                reason = "进入输入框"
            }
        }

        guard let target else {
            return nil
        }
        guard target.id != currentState.sourceID else {
            return nil
        }
        if monitor.select(sourceID: target.id) {
            return "\(reason)：已切换到 \(target.name)"
        }
        return "\(reason)：无法切换到 \(target.name)"
    }

    private func preferredEnglishSource(
        configuration: AppConfiguration,
        sources: [InputSourceDescriptor]
    ) -> InputSourceDescriptor? {
        if let preferred = configuration.autoSwitch.preferredEnglishSourceID,
           let match = sources.first(where: { $0.id == preferred }) {
            return match
        }
        if let abc = sources.first(where: { $0.id == "com.apple.keylayout.ABC" }) {
            return abc
        }
        if let layout = sources.first(where: {
            $0.languageCode == "en" && $0.id.lowercased().contains("keylayout")
        }) {
            return layout
        }
        return sources.first(where: { $0.languageCode == "en" })
    }

    private func preferredNativeSource(
        configuration: AppConfiguration,
        sources: [InputSourceDescriptor],
        englishSource: InputSourceDescriptor?
    ) -> InputSourceDescriptor? {
        let nativeLanguages = Set(["zh", "ja", "ko"])
        if let preferred = configuration.autoSwitch.preferredNativeSourceID,
           let match = sources.first(where: {
               $0.id == preferred && nativeLanguages.contains($0.languageCode)
           }) {
            return match
        }
        if let rememberedNativeSourceID = lastNativeSourceID
            ?? configuration.autoSwitch.lastUsedNativeSourceID,
           let previous = sources.first(where: {
               $0.id == rememberedNativeSourceID
                   && nativeLanguages.contains($0.languageCode)
           }) {
            return previous
        }
        if let preferredLanguage = Locale.preferredLanguages.first {
            let normalized = LanguageCatalog.normalize(preferredLanguage)
            if nativeLanguages.contains(normalized),
               let localized = sources.first(where: {
                   $0.languageCode == normalized && $0.id != englishSource?.id
               }) {
                return localized
            }
        }
        for language in ["zh", "ja", "ko"] {
            if let match = sources.first(where: {
                $0.languageCode == language && $0.id != englishSource?.id
            }) {
                return match
            }
        }
        return nil
    }
}
