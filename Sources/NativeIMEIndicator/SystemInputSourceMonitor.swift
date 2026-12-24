import Carbon
import CoreGraphics
import Foundation
import IMEIndicatorCore

final class SystemInputSourceMonitor {
    func currentState() -> InputState {
        let source = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        let sourceID = stringProperty(source, kTISPropertyInputSourceID) ?? ""
        let sourceName = stringProperty(source, kTISPropertyLocalizedName) ?? sourceID
        let languageCode = languageCode(for: source)
        return InputState(
            languageCode: languageCode,
            sourceID: sourceID,
            sourceName: sourceName,
            capsLock: capsLockEnabled
        )
    }

    func availableSources() -> [InputSourceDescriptor] {
        let sources = installedSources()
            .filter { boolProperty($0, kTISPropertyInputSourceIsEnabled) }
            .filter { boolProperty($0, kTISPropertyInputSourceIsSelectCapable) }
            .filter {
                stringProperty($0, kTISPropertyInputSourceCategory)
                    == (kTISCategoryKeyboardInputSource as String)
            }
        var descriptors: [InputSourceDescriptor] = []
        var seen = Set<String>()

        for source in sources {
            guard let id = stringProperty(source, kTISPropertyInputSourceID),
                  !id.isEmpty,
                  seen.insert(id).inserted else {
                continue
            }
            let name = stringProperty(source, kTISPropertyLocalizedName) ?? id
            descriptors.append(
                InputSourceDescriptor(
                    id: id,
                    name: name,
                    languageCode: languageCode(for: source)
                )
            )
        }
        return descriptors.sorted {
            if $0.languageCode == $1.languageCode {
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            return $0.languageCode < $1.languageCode
        }
    }

    @discardableResult
    func select(sourceID: String) -> Bool {
        guard let source = installedSources().first(where: {
            stringProperty($0, kTISPropertyInputSourceID) == sourceID
        }) else {
            return false
        }
        return TISSelectInputSource(source) == noErr
    }

    var capsLockEnabled: Bool {
        CGEventSource.flagsState(.combinedSessionState).contains(.maskAlphaShift)
    }

    private func installedSources() -> [TISInputSource] {
        guard let rawSources = TISCreateInputSourceList(nil, true)?
            .takeRetainedValue() as? [TISInputSource] else {
            return []
        }
        return rawSources
    }

    private func languageCode(for source: TISInputSource) -> String {
        let languages = property(source, kTISPropertyInputSourceLanguages) as? [String] ?? []
        for language in languages {
            let normalized = LanguageCatalog.normalize(language)
            if normalized != "und" {
                return normalized
            }
        }
        return "und"
    }

    private func stringProperty(
        _ source: TISInputSource,
        _ key: CFString
    ) -> String? {
        property(source, key) as? String
    }

    private func boolProperty(
        _ source: TISInputSource,
        _ key: CFString
    ) -> Bool {
        guard let value = property(source, key) else {
            return false
        }
        return (value as? NSNumber)?.boolValue ?? (value as? Bool) ?? false
    }

    private func property(
        _ source: TISInputSource,
        _ key: CFString
    ) -> CFTypeRef? {
        guard let pointer = TISGetInputSourceProperty(source, key) else {
            return nil
        }
        return Unmanaged<CFTypeRef>.fromOpaque(pointer).takeUnretainedValue()
    }
}
