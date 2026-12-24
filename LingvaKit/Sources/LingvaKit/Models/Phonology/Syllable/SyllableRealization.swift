import Foundation

public struct SyllableRealization: Equatable {
    public struct ValidationError: LocalizedError, Equatable {
        public let unknownPhonemeID: Phoneme.ID

        public init(unknownPhonemeID: Phoneme.ID) {
            self.unknownPhonemeID = unknownPhonemeID
        }
    }

    public let coda: [PhoneRealization]
    public let nucleus: [PhoneRealization]
    public let onset: [PhoneRealization]

    public init(coda: [PhoneRealization], nucleus: [PhoneRealization], onset: [PhoneRealization]) {
        self.coda = coda
        self.nucleus = nucleus
        self.onset = onset
    }
}

public enum PhoneRealization: Equatable {
    /// Two or more distinct phones are licensed in every completion of the supplied context.
    /// Intentional variation and conflicting authored rules can both produce this result.
    case ambiguous([Phone])
    case realized(Phone)
    case undetermined
    case unmapped
}

public extension SyllableRealization.ValidationError {
    var errorDescription: String? {
        "unknown phoneme with id `\(unknownPhonemeID)` in input syllable"
    }
}
