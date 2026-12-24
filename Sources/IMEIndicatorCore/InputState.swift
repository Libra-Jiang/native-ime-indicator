import Foundation

public struct InputState: Equatable, Sendable {
    public var languageCode: String
    public var sourceID: String
    public var sourceName: String
    public var capsLock: Bool

    public init(
        languageCode: String,
        sourceID: String,
        sourceName: String,
        capsLock: Bool = false
    ) {
        self.languageCode = LanguageCatalog.normalize(languageCode)
        self.sourceID = sourceID
        self.sourceName = sourceName
        self.capsLock = capsLock
    }

    public static let unknown = InputState(
        languageCode: "und",
        sourceID: "",
        sourceName: "Unknown"
    )
}

public struct InputSourceDescriptor: Identifiable, Hashable, Codable, Sendable {
    public var id: String
    public var name: String
    public var languageCode: String

    public init(id: String, name: String, languageCode: String) {
        self.id = id
        self.name = name
        self.languageCode = LanguageCatalog.normalize(languageCode)
    }
}

public enum IndicatorAppearance: Equatable, Sendable {
    case hidden
    case visible(color: RGBAColor, isCapsLock: Bool)
}
