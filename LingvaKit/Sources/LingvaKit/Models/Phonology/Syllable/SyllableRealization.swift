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
    /// Matching declarations conflict. Fixed-phone rules retain the phones guaranteed across completions.
    case ambiguous([Phone])
    case realized(Phone)
    case undetermined
    case unmapped
    /// Matching declarations explicitly license the same unordered alternatives in every compatible context.
    /// The array is sorted by phone ID for reproducibility.
    case variants([Phone])
}

public extension SyllableRealization.ValidationError {
    var errorDescription: String? {
        "unknown phoneme with id `\(unknownPhonemeID)` in input syllable"
    }
}
