import Foundation

public enum LanguageCatalog {
    public static let suggestedCodes = [
        "fr", "de", "es", "ru", "pt", "it", "ar", "th", "vi"
    ]

    private static let names: [String: String] = [
        "ar": "阿拉伯语",
        "de": "德语",
        "en": "英语",
        "es": "西班牙语",
        "fr": "法语",
        "it": "意大利语",
        "ja": "日语",
        "ko": "韩语",
        "pt": "葡萄牙语",
        "ru": "俄语",
        "th": "泰语",
        "vi": "越南语",
        "zh": "中文"
    ]

    public static func normalize(_ raw: String) -> String {
        let lowercased = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "_", with: "-")
            .lowercased()
        let base = lowercased.split(separator: "-").first.map(String.init) ?? ""
        return base.isEmpty ? "und" : base
    }

    public static func displayName(for code: String) -> String {
        let normalized = normalize(code)
        if let name = names[normalized] {
            return "\(name) (\(normalized))"
        }
        return normalized.uppercased()
    }
}
