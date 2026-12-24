import Foundation

public enum LanguageConfigurationError: LocalizedError, Equatable {
    case duplicatePhoneme(id: String)
    case emptyAllophonicRuleSet
    case emptyConfiguration
    case emptyPhonemeInventory
    case expectedSingleLanguage(actual: Int)
    case phonemeIDMismatch(key: String, id: String)
    case unexpectedKind(expected: String, actual: String)
    case unknownRulePhoneme(id: String)
    case unsupportedVersion(Int)

    public var errorDescription: String? {
        switch self {
        case let .duplicatePhoneme(id): "duplicate phoneme with id `\(id)`"
        case .emptyAllophonicRuleSet: "an allophonic rule set must contain at least one rule"
        case .emptyConfiguration: "a language configuration must contain at least one language"
        case .emptyPhonemeInventory: "a phonology must contain at least one phoneme"
        case let .expectedSingleLanguage(actual): "expected exactly one language, found \(actual)"
        case let .phonemeIDMismatch(key, id): "phoneme at key `\(key)` has id `\(id)`"
        case let .unexpectedKind(expected, actual): "expected configuration kind \(expected), found `\(actual)`"
        case let .unknownRulePhoneme(id): "allophonic rule refers to unknown phoneme with id `\(id)`"
        case let .unsupportedVersion(version): "unsupported language configuration schema version \(version)"
        }
    }
}
