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

        func realizeConstituent(_ ids: [Phoneme.ID], inOnset: Bool) throws -> [PhoneRealization] {
            try ids.enumerated().map { index, id in
                if phonemes[id] == nil {
                    throw SyllableRealization.ValidationError(unknownPhonemeID: id)
                }
                guard let rules = rulesByTarget[id] else { return .unmapped }

                let context = RealizationContext(
                    firstInOnset: inOnset && index == 0,
                    previousInOnset: inOnset && index > 0 ? ids[index - 1] : nil,
                    stress: syllable.stress
                )
                return context.realize(rules)
            }
        }

        let onset = try realizeConstituent(syllable.onset, inOnset: true)
        let nucleus = try realizeConstituent(syllable.nucleus, inOnset: false)
        let coda = try realizeConstituent(syllable.coda, inOnset: false)
        return SyllableRealization(coda: coda, nucleus: nucleus, onset: onset)
    }
}

private struct RealizationContext {
    enum Match {
        case certain, impossible, possible
    }

    let firstInOnset: Bool
    let previousInOnset: Phoneme.ID?
    let stress: Syllable.Stress
}

private extension RealizationContext {
    func match(_ condition: AllophonicRule.Condition) -> Match {
        switch condition {
        case .firstInOnset:
            firstInOnset ? .certain : .impossible
        case let .immediatelyAfterInSameOnset(id):
            previousInOnset == id ? .certain : .impossible
        case .inStressedSyllable:
            switch stress {
            case .primary, .secondary: .certain
            case .unannotated: .possible
            case .unstressed: .impossible
            }
        }
    }

    func match(_ rule: AllophonicRule) -> Match {
        let conditionMatches = rule.conditions.map(match)
        if conditionMatches.contains(.impossible) { return .impossible }
        if conditionMatches.contains(.possible) { return .possible }
        return .certain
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
