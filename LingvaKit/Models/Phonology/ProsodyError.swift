import Foundation

public enum ProsodyError: Equatable, LocalizedError {
    case conflictingLexicalStress(syllableIndex: Int, stress: Syllable.Stress)
    case indeterminateVowelQuantity(phonemeID: Phoneme.ID, syllableIndex: Int, position: Int)
    case missingMoraCount(phonemeID: Phoneme.ID, syllableIndex: Int, position: Int)
    case missingMoraicAnalysis
    case missingPrimaryStressRule
    case missingWeightCriterion
    case multiplePrimaryStresses(first: Int, second: Int)
    case syllableIndexOutOfRange(Int)
    case unknownMoraicPhoneme(id: Phoneme.ID)

    public var errorDescription: String? {
        switch self {
        case let .conflictingLexicalStress(index, stress):
            "the primary stress rule selects syllable \(index), already marked \(stress.rawValue)"
        case let .indeterminateVowelQuantity(id, index, position):
            "weight depends on the unmarked quantity of vowel `\(id)` at syllable \(index), nucleus position \(position)"
        case let .missingMoraCount(id, index, position):
            "no mora count is declared for `\(id)` at syllable \(index), nucleus position \(position)"
        case .missingMoraicAnalysis: "the phonology has no moraic analysis"
        case .missingPrimaryStressRule: "the phonology has no primary stress rule"
        case .missingWeightCriterion: "the phonology has no syllable weight criterion"
        case let .multiplePrimaryStresses(first, second): "both syllable \(first) and syllable \(second) have primary stress"
        case let .syllableIndexOutOfRange(index): "syllable index \(index) is outside the word"
        case let .unknownMoraicPhoneme(id): "moraic analysis refers to unknown phoneme `\(id)`"
        }
    }
}
