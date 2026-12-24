import Foundation

public enum PatternMatcher {
    public static func matches(pattern: String, value: String) -> Bool {
        let patternCharacters = Array(pattern.lowercased())
        let valueCharacters = Array(value.lowercased())
        guard !patternCharacters.isEmpty else {
            return false
        }

        var patternIndex = 0
        var valueIndex = 0
        var starIndex: Int?
        var starValueIndex = 0

        while valueIndex < valueCharacters.count {
            if patternIndex < patternCharacters.count,
               patternCharacters[patternIndex] == "?" ||
               patternCharacters[patternIndex] == valueCharacters[valueIndex] {
                patternIndex += 1
                valueIndex += 1
            } else if patternIndex < patternCharacters.count,
                      patternCharacters[patternIndex] == "*" {
                starIndex = patternIndex
                starValueIndex = valueIndex
                patternIndex += 1
            } else if let starIndex {
                patternIndex = starIndex + 1
                starValueIndex += 1
                valueIndex = starValueIndex
            } else {
                return false
            }
        }

        while patternIndex < patternCharacters.count,
              patternCharacters[patternIndex] == "*" {
            patternIndex += 1
        }
        return patternIndex == patternCharacters.count
    }
}
