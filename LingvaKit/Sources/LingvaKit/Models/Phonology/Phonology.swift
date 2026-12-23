/// The inventory and allophonic rules of one language variety.
public struct Phonology: Codable, Equatable {
    private enum CodingKeys: String, CodingKey {
        case allophonicRules, phonemes
    }

    public let allophonicRules: [AllophonicRule]
    public let phonemes: [Phoneme.ID: Phoneme]

    public init(allophonicRules: [AllophonicRule] = [], phonemes: [Phoneme.ID: Phoneme]) throws {
        if phonemes.isEmpty {
            throw LanguageConfigurationError.emptyPhonemeInventory
        }
        if let (key, phoneme) = phonemes.first(where: { $0.key != $0.value.id }) {
            throw LanguageConfigurationError.phonemeIDMismatch(key: key, id: phoneme.id)
        }
        try allophonicRules.forEach { rule in
            if phonemes[rule.targetPhonemeID] == nil {
                throw LanguageConfigurationError.unknownRulePhoneme(id: rule.targetPhonemeID)
            }
            try rule.conditions.forEach { condition in
                if let id = condition.referencedPhonemeID, phonemes[id] == nil {
                    throw LanguageConfigurationError.unknownRulePhoneme(id: id)
                }
            }
        }
        self.allophonicRules = allophonicRules
        self.phonemes = phonemes
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        try self.init(
            allophonicRules: fields.decode([AllophonicRule].self, forKey: .allophonicRules),
            phonemes: fields.decode([Phoneme.ID: Phoneme].self, forKey: .phonemes)
        )
    }
}

public extension Phonology {
    /// Realizes each occurrence independently, preserving the syllable's constituent boundaries.
    func realize(_ syllable: Syllable) throws -> SyllableRealization {
        let rulesByTarget = Dictionary(grouping: allophonicRules, by: \.targetPhonemeID)
        let segments = try [syllable.onset, syllable.nucleus, syllable.coda].joined().map { id in
            guard let phoneme = phonemes[id] else {
                throw SyllableRealization.ValidationError(unknownPhonemeID: id)
            }
            return phoneme
        }
        let onsetEnd = syllable.onset.count
        let nucleusEnd = onsetEnd + syllable.nucleus.count

        func realizeConstituent(_ indices: Range<Int>) -> [PhoneRealization] {
            indices.map { index in
                guard let rules = rulesByTarget[segments[index].id] else { return .unmapped }
                return RealizationContext(
                    index: index, onsetEnd: onsetEnd, segments: segments, stress: syllable.stress
                ).realize(rules)
            }
        }

        return SyllableRealization(
            coda: realizeConstituent(nucleusEnd..<segments.count),
            nucleus: realizeConstituent(onsetEnd..<nucleusEnd),
            onset: realizeConstituent(0..<onsetEnd)
        )
    }
}

private struct RealizationContext {
    enum Match {
        case certain, impossible, possible
    }

    let index: Int
    let onsetEnd: Int
    let segments: [Phoneme]
    let stress: Syllable.Stress
}

private extension RealizationContext {
    func match(_ condition: AllophonicRule.Condition) -> Match {
        switch condition {
        case .firstInOnset:
            index == 0 && onsetEnd > 0 ? .certain : .impossible
        case .inStressedSyllable:
            switch stress {
            case .primary, .secondary: .certain
            case .unannotated: .possible
            case .unstressed: .impossible
            }
        case let .neighbour(selector, test):
            neighbour(selector).map(test.matches) == true ? .certain : .impossible
        }
    }

    func match(_ rule: AllophonicRule) -> Match {
        let conditionMatches = rule.conditions.map(match)
        if conditionMatches.contains(.impossible) { return .impossible }
        if conditionMatches.contains(.possible) { return .possible }
        return .certain
    }

    func neighbour(_ selector: AllophonicRule.Neighbour) -> Phoneme? {
        let adjacent = switch selector.direction {
        case .next: index + 1
        case .previous: index - 1
        }
        let domain = switch selector.domain {
        case .sameOnset: 0..<onsetEnd
        case .sameSyllable: segments.indices
        }
        guard domain.contains(index), domain.contains(adjacent) else { return nil }
        return segments[adjacent]
    }

    func realize(_ rules: [AllophonicRule]) -> PhoneRealization {
        let matches = Dictionary(grouping: rules, by: match)
        let certain = Set(matches[.certain, default: []].map(\.output.id))
        let possible = Set(matches[.possible, default: []].map(\.output.id))

        if certain.count > 1 { return .ambiguous(certain.sorted().map(Phone.init)) }
        if !possible.isSubset(of: certain) { return .undetermined }
        if let id = certain.first { return .realized(Phone(id)) }
        return .unmapped
    }
}

private extension AllophonicRule.PhonemeTest {
    func matches(_ phoneme: Phoneme) -> Bool {
        switch self {
        case let .consonantManner(manner):
            switch phoneme.kind {
            case let .consonant(consonant): consonant.manner == manner
            case .vowel: false
            }
        case let .id(id): phoneme.id == id
        case let .nasality(nasality): phoneme.nasality == nasality
        }
    }
}
