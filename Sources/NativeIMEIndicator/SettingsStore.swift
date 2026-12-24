import Combine
import Foundation
import IMEIndicatorCore

extension Notification.Name {
    static let imeIndicatorConfigurationDidChange = Notification.Name(
        "com.librajiang.NativeIMEIndicator.configurationDidChange"
    )
}

@MainActor
final class SettingsStore: ObservableObject {
    @Published var configuration: AppConfiguration {
        didSet {
            scheduleSave()
            NotificationCenter.default.post(
                name: .imeIndicatorConfigurationDidChange,
                object: self
            )
        }
    }
    @Published private(set) var lastSaveError: String?

    let configurationURL: URL
    private var pendingSave: DispatchWorkItem?

    init(configurationURL: URL? = nil) {
        let resolvedURL = configurationURL ?? SettingsStore.defaultConfigurationURL
        self.configurationURL = resolvedURL
        self.configuration = Self.load(from: resolvedURL)
        saveNow()
    }

    static var defaultConfigurationURL: URL {
        let supportDirectory = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        return supportDirectory
            .appendingPathComponent("Native IME Indicator", isDirectory: true)
            .appendingPathComponent("config.json")
    }

    func saveNow() {
        pendingSave?.cancel()
        pendingSave = nil
        do {
            let directory = configurationURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            let data = try encoder.encode(configuration.normalized())
            try data.write(to: configurationURL, options: .atomic)
            lastSaveError = nil
        } catch {
            lastSaveError = error.localizedDescription
        }
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.saveNow()
        }
        pendingSave = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: workItem)
    }

    private static func load(from url: URL) -> AppConfiguration {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return .default
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(AppConfiguration.self, from: data).normalized()
        } catch {
            let backupName = "config.invalid-\(Int(Date().timeIntervalSince1970)).json"
            let backupURL = url.deletingLastPathComponent().appendingPathComponent(backupName)
            try? FileManager.default.copyItem(at: url, to: backupURL)
            return .default
        }
    }
}
