import Foundation

/// An ordered syllable whose phoneme IDs are local to the language describing it.
public struct Syllable: Codable, Equatable {
    public enum Constituent: String, Codable, Hashable {
        case coda, nucleus, onset
    }

    public enum Stress: String, Codable {
        case primary, secondary, unstressed, unannotated
    }

    public enum ValidationError: LocalizedError, Equatable {
        case emptyNucleus
        case unknownPhoneme(id: Phoneme.ID, languageID: Language.ID)
    }

    private enum CodingKeys: String, CodingKey {
        case onset, nucleus, coda, stress
    }

    public let coda: [Phoneme.ID]
    public let nucleus: [Phoneme.ID]
    public let onset: [Phoneme.ID]
    public let stress: Stress

    public init(coda: [Phoneme.ID] = [], nucleus: [Phoneme.ID], onset: [Phoneme.ID] = [], stress: Stress) throws {
        if nucleus.isEmpty {
            throw ValidationError.emptyNucleus
        }
        self.coda = coda
        self.nucleus = nucleus
        self.onset = onset
        self.stress = stress
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        try self.init(
            coda: fields.decode([Phoneme.ID].self, forKey: .coda),
            nucleus: fields.decode([Phoneme.ID].self, forKey: .nucleus),
            onset: fields.decode([Phoneme.ID].self, forKey: .onset),
            stress: fields.decode(Stress.self, forKey: .stress)
        )
    }

    /// Checks that each occurrence refers to a member of this language's inventory.
    public func validate(in language: Language) throws {
        if let id = [onset, nucleus, coda].joined().first(where: { language.phonology.phonemes[$0] == nil }) {
            throw ValidationError.unknownPhoneme(id: id, languageID: language.id)
        }
    }
}

public extension Syllable.ValidationError {
    var errorDescription: String? {
        switch self {
        case .emptyNucleus: "a syllable nucleus must contain at least one phoneme"
        case let .unknownPhoneme(id, languageID): "unknown phoneme with id `\(id)` in language `\(languageID)`"
        }
    }
}
