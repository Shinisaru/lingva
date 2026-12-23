import Foundation

public enum LanguageConfigurationError: LocalizedError, Equatable {
    case duplicatePhoneme(id: String)
    case emptyConfiguration
    case emptyPhonemeInventory
    case expectedSingleLanguage(actual: Int)
    case phonemeIDMismatch(key: String, id: String)
    case unexpectedKind(expected: String, actual: String)
    case unknownRulePhoneme(id: String)
    case unsupportedVersion(Int)

    public var errorDescription: String? {
        switch self {
        case let .duplicatePhoneme(id):
            return "duplicate phoneme with id `\(id)`"
        case .emptyConfiguration:
            return "a language configuration must contain at least one language"
        case .emptyPhonemeInventory:
            return "a phonology must contain at least one phoneme"
        case let .expectedSingleLanguage(actual):
            return "expected exactly one language, found \(actual)"
        case let .phonemeIDMismatch(key, id):
            return "phoneme at key `\(key)` has id `\(id)`"
        case let .unexpectedKind(expected, actual):
            return "expected configuration kind \(expected), found `\(actual)`"
        case let .unknownRulePhoneme(id):
            return "allophonic rule refers to unknown phoneme with id `\(id)`"
        case let .unsupportedVersion(version):
            return "unsupported language configuration schema version \(version)"
        }
    }
}
