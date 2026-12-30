import Foundation

public enum LanguageConfigurationError: LocalizedError, Equatable {
    public enum MoraToneIssue: Equatable, Sendable {
        case analysis(ProsodyError)
        case moraIndexOutOfRange
        case overlapsSyllableTone
        case syllableIndexOutOfRange
        case unknownTone(id: String)
    }

    case classOutputMismatch(classID: String, missing: [String], extra: [String])
    case duplicatePhoneme(id: String)
    case elsewhereWithoutRules(id: String)
    case emptyAllophonicRuleSet
    case emptyConfiguration
    case emptyNucleusPattern
    case emptyPhonemeInventory
    case emptySyllablePatternList(constituent: Syllable.Constituent)
    case expectedSingleLanguage(actual: Int)
    case formIDMismatch(key: String, id: String)
    case formSyllableIndexOutOfRange(formID: String, index: Int)
    /// Path components identify a field in the source JSON, including array indices.
    case invalidField(languageID: String?, path: [String], reason: String)
    case invalidFormPlacement(formID: String, violation: PhonotacticError)
    case invalidMoraTone(formID: String, address: MoraAddress, reason: MoraToneIssue)
    case missingWeightCriterion
    case phonemeClassIDMismatch(key: String, id: String)
    case phonemeIDMismatch(key: String, id: String)
    case unexpectedKind(expected: String, actual: String)
    case unknownFormPhoneme(formID: String, id: String)
    case unknownFormTone(formID: String, id: String)
    case unknownPatternClass(id: String)
    case unknownPatternPhoneme(id: String)
    case unknownPhonemeClass(id: String)
    case unknownRulePhoneme(id: String)
    case unknownToneAtSyllable(formID: String, syllableIndex: Int, id: String)
    case unsupportedVersion(Int)

    public var errorDescription: String? { message }

    var message: String {
        switch self {
        case let .classOutputMismatch(classID, missing, extra):
            "output table for class `\(classID)` has missing members \(missing) and extra members \(extra)"
        case let .duplicatePhoneme(id): "duplicate phoneme with id `\(id)`"
        case let .elsewhereWithoutRules(id): "elsewhere phone for `\(id)` requires at least one applicable rule"
        case .emptyAllophonicRuleSet: "an allophonic rule set must contain at least one rule"
        case .emptyConfiguration: "a language configuration must contain at least one language"
        case .emptyNucleusPattern: "a nucleus pattern must contain at least one slot"
        case .emptyPhonemeInventory: "a phonology must contain at least one phoneme"
        case let .emptySyllablePatternList(constituent): "a declared \(constituent.rawValue) must have at least one allowed pattern"
        case let .expectedSingleLanguage(actual): "expected exactly one language, found \(actual)"
        case let .formIDMismatch(key, id): "phonological form at key `\(key)` has id `\(id)`"
        case let .formSyllableIndexOutOfRange(formID, index): "syllable index \(index) is outside form `\(formID)`"
        case let .invalidField(languageID, path, reason):
            Self.fieldDescription(languageID: languageID, path: path, reason: reason)
        case let .invalidFormPlacement(formID, violation): "form `\(formID)`: \(violation.localizedDescription)"
        case let .invalidMoraTone(formID, address, reason):
            "form `\(formID)`, syllable \(address.syllableIndex), mora \(address.moraIndex): \(reason.message)"
        case .missingWeightCriterion: "weight-sensitive primary stress requires a weight criterion"
        case let .phonemeClassIDMismatch(key, id): "phoneme class at key `\(key)` has id `\(id)`"
        case let .phonemeIDMismatch(key, id): "phoneme at key `\(key)` has id `\(id)`"
        case let .unexpectedKind(expected, actual): "expected configuration kind \(expected), found `\(actual)`"
        case let .unknownFormPhoneme(formID, id): "form `\(formID)` refers to unknown phoneme `\(id)`"
        case let .unknownFormTone(formID, id): "form `\(formID)` refers to unknown tone `\(id)`"
        case let .unknownPatternClass(id): "syllable pattern refers to unknown phoneme class `\(id)`"
        case let .unknownPatternPhoneme(id): "syllable pattern refers to unknown phoneme `\(id)`"
        case let .unknownPhonemeClass(id): "allophonic rule refers to unknown phoneme class with id `\(id)`"
        case let .unknownRulePhoneme(id): "allophonic rule refers to unknown phoneme with id `\(id)`"
        case let .unknownToneAtSyllable(formID, syllableIndex, id): "form `\(formID)` refers to unknown tone `\(id)` at syllable \(syllableIndex)"
        case let .unsupportedVersion(version): "unsupported language configuration schema version \(version)"
        }
    }
}

extension LanguageConfigurationError {
    init(_ error: DecodingError, languageID: String?) {
        let context = error.fieldContext
        self = .invalidField(
            languageID: languageID, path: context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue },
            reason: context.debugDescription
        )
    }
}

private extension LanguageConfigurationError {
    static func fieldDescription(languageID: String?, path: [String], reason: String) -> String {
        let owner = languageID.map { "language `\($0)`" } ?? "configuration"
        let pointer = path.map {
            "/" + $0.replacingOccurrences(of: "~", with: "~0").replacingOccurrences(of: "/", with: "~1")
        }.joined()
        return pointer.isEmpty ? "\(owner): \(reason)" : "\(owner) at \(pointer): \(reason)"
    }
}

fileprivate extension LanguageConfigurationError.MoraToneIssue {
    var message: String {
        switch self {
        case let .analysis(error): error.localizedDescription
        case .moraIndexOutOfRange: "mora index out of range"
        case .overlapsSyllableTone: "this syllable already has a syllable tone annotation"
        case .syllableIndexOutOfRange: "syllable index out of range"
        case let .unknownTone(id): "unknown tone `\(id)`"
        }
    }
}

extension DecodingError {
    func forTarget(_ target: Phoneme.ID) -> DecodingError {
        let detail = fieldContext
        return .dataCorrupted(.init(codingPath: detail.codingPath, debugDescription: "target `\(target)`: \(detail.debugDescription)"))
    }

    /// Foundation can give a numeric-looking dictionary key an intValue, including IDs such as "007".
    func preservingLiteralKey(at index: Int) -> DecodingError {
        func corrected(_ context: Context) -> Context {
            var path = context.codingPath
            guard path.indices.contains(index), path[index].intValue != nil else { return context }
            path[index] = FieldName(stringValue: path[index].stringValue)
            return Context(codingPath: path, debugDescription: context.debugDescription, underlyingError: context.underlyingError)
        }
        switch self {
        case let .dataCorrupted(context): return .dataCorrupted(corrected(context))
        case let .keyNotFound(key, context): return .keyNotFound(key, corrected(context))
        case let .typeMismatch(type, context): return .typeMismatch(type, corrected(context))
        case let .valueNotFound(type, context): return .valueNotFound(type, corrected(context))
        @unknown default: return self
        }
    }

    fileprivate var fieldContext: Context {
        switch self {
        case let .keyNotFound(key, detail):
            .init(codingPath: detail.codingPath + [key], debugDescription: detail.debugDescription)
        case let .dataCorrupted(detail), let .typeMismatch(_, detail), let .valueNotFound(_, detail): detail
        @unknown default: .init(codingPath: [], debugDescription: String(describing: self))
        }
    }
}
