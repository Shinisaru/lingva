import Foundation

/// An ordered syllable whose phoneme IDs are local to the language describing it.
public struct Syllable: Codable, Equatable {
    public enum Constituent: String, Codable, Hashable, Sendable {
        case coda, nucleus, onset
    }

    public enum Stress: String, Codable, Sendable {
        case primary, secondary, unstressed, unannotated
    }

    public enum ValidationError: LocalizedError, Equatable {
        case emptyNucleus
        case noLicensedWordPosition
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

    /// Checks inventory membership and the complete patterns declared for each constituent.
    public func validate(in language: Language) throws {
        do {
            try language.phonology.validate(fragment: self)
        } catch let error as PhonotacticError {
            switch error.reason {
            case let .unknownPhoneme(id): throw ValidationError.unknownPhoneme(id: id, languageID: language.id)
            case .forbiddenJuncture, .missingPhoneme, .unexpectedPhoneme: throw error
            }
        }
    }
}

extension Syllable {
    /// Builds an unannotated parser result from a span with a known first nucleus member.
    init(coda: ArraySlice<Phoneme.ID>, firstNuclearPhoneme: Phoneme.ID, remainingNucleus: ArraySlice<Phoneme.ID>, onset: ArraySlice<Phoneme.ID>) {
        self.coda = Array(coda)
        nucleus = [firstNuclearPhoneme] + remainingNucleus
        self.onset = Array(onset)
        stress = .unannotated
    }

    func firstPatternViolation(in phonology: Phonology, syllableIndex: Int) -> PhonotacticError? {
        if phonology.syllablePatterns.isEmpty { return nil }
        return constituents.lazy.compactMap { constituent, ids -> PhonotacticError? in
            guard let patterns = phonology.syllablePatterns[constituent] else { return nil }
            // The caller has resolved every ID in the word before checking placement.
            let segments = ids.compactMap { phonology.phonemes[$0] }
            var longestPrefix = 0
            let hasMatch = patterns.contains { pattern in
                let prefix = pattern.matchedPrefixLength(in: segments[...], classes: phonology.phonemeClasses)
                longestPrefix = max(longestPrefix, prefix)
                return prefix == segments.count && prefix == pattern.count
            }
            if hasMatch { return nil }
            let reason: PhonotacticError.Reason = longestPrefix == ids.count ? .missingPhoneme : .unexpectedPhoneme(ids[longestPrefix])
            return PhonotacticError(syllableIndex: syllableIndex, constituent: constituent, position: longestPrefix, reason: reason)
        }.first
    }

    func firstUnknownPhoneme(in phonology: Phonology, syllableIndex: Int) -> PhonotacticError? {
        constituents.lazy.compactMap { constituent, ids -> PhonotacticError? in
            guard let index = ids.firstIndex(where: { phonology.phonemes[$0] == nil }) else { return nil }
            return PhonotacticError(syllableIndex: syllableIndex, constituent: constituent, position: index, reason: .unknownPhoneme(ids[index]))
        }.first
    }
}

private extension Syllable {
    var constituents: [(Constituent, [Phoneme.ID])] {
        [(.onset, onset), (.nucleus, nucleus), (.coda, coda)]
    }
}

public extension Syllable.ValidationError {
    var errorDescription: String? {
        switch self {
        case .emptyNucleus: "a syllable nucleus must contain at least one phoneme"
        case .noLicensedWordPosition: "this syllable has no licensed position in a complete phonological word"
        case let .unknownPhoneme(id, languageID): "unknown phoneme with id `\(id)` in language `\(languageID)`"
        }
    }
}
