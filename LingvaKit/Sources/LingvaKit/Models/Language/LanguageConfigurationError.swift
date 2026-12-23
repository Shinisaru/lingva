import Foundation

public enum LanguageConfigurationError: LocalizedError, Equatable {
    case unsupportedVersion(Int)
    case unexpectedKind(expected: String, actual: String)
    case emptyConfiguration
    case expectedSingleLanguage(actual: Int)
    case duplicatePhoneme(id: String)

    public var errorDescription: String? {
        switch self {
        case let .unsupportedVersion(version):
            return "unsupported language configuration schema version \(version)"
        case let .unexpectedKind(expected, actual):
            return "expected configuration kind \(expected), found `\(actual)`"
        case .emptyConfiguration:
            return "a language configuration must contain at least one language"
        case let .expectedSingleLanguage(actual):
            return "expected exactly one language, found \(actual)"
        case let .duplicatePhoneme(id):
            return "duplicate phoneme with id `\(id)`"
        }
    }
}
