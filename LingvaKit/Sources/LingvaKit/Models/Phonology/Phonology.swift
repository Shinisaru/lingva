/// The inventory and allophonic rules of one language variety.
public struct Phonology: Codable, Equatable {
    private enum CodingKeys: String, CodingKey {
        case allophonicRules, phonemes
    }

    public let allophonicRules: [Phoneme.ID: AllophonicRuleSet]
    public let phonemes: [Phoneme.ID: Phoneme]

    public init(allophonicRules: [Phoneme.ID: AllophonicRuleSet] = [:], phonemes: [Phoneme.ID: Phoneme]) throws {
        if phonemes.isEmpty {
            throw LanguageConfigurationError.emptyPhonemeInventory
        }
        if let (key, phoneme) = phonemes.first(where: { $0.key != $0.value.id }) {
            throw LanguageConfigurationError.phonemeIDMismatch(key: key, id: phoneme.id)
        }
        try allophonicRules.forEach { target, ruleSet in
            if phonemes[target] == nil {
                throw LanguageConfigurationError.unknownRulePhoneme(id: target)
            }
            let references = ruleSet.rules.lazy.flatMap(\.conditions).compactMap(\.referencedPhonemeID)
            if let id = references.first(where: { phonemes[$0] == nil }) {
                throw LanguageConfigurationError.unknownRulePhoneme(id: id)
            }
        }
        self.allophonicRules = allophonicRules
        self.phonemes = phonemes
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        try self.init(
            allophonicRules: fields.decode([Phoneme.ID: AllophonicRuleSet].self, forKey: .allophonicRules),
            phonemes: fields.decode([Phoneme.ID: Phoneme].self, forKey: .phonemes)
        )
    }
}

public extension Phonology {
    /// Realizes one syllable with unknown context beyond its edges.
    func realize(_ syllable: Syllable) throws -> SyllableRealization {
        let segments = try resolveSegments(in: [syllable])
        return realize(syllable, startingAt: 0, in: segments, wordEdgesKnown: false)
    }

    /// Realizes a complete, nonempty word with a result for each syllable in input order.
    func realize(phonologicalWord syllables: PhonologicalWord) throws -> [SyllableRealization] {
        if syllables.isEmpty { throw EmptyPhonologicalWordError() }
        let segments = try resolveSegments(in: syllables)
        var start = 0
        return syllables.map { syllable in
            let result = realize(syllable, startingAt: start, in: segments, wordEdgesKnown: true)
            start += syllable.onset.count + syllable.nucleus.count + syllable.coda.count
            return result
        }
    }
}

private extension Phonology {
    func realize(
        _ syllable: Syllable, startingAt start: Int, in segments: [Phoneme], wordEdgesKnown: Bool
    ) -> SyllableRealization {
        let onsetEnd = start + syllable.onset.count
        let nucleusEnd = onsetEnd + syllable.nucleus.count
        let syllableEnd = nucleusEnd + syllable.coda.count

        func realizeConstituent(_ constituent: Syllable.Constituent, in indices: Range<Int>) -> [PhoneRealization] {
            indices.map { index in
                guard let ruleSet = allophonicRules[segments[index].id] else { return .unmapped }
                return RealizationContext(
                    constituent: constituent, index: index, inventory: phonemes, onset: start..<onsetEnd,
                    segments: segments, stress: syllable.stress,
                    syllable: start..<syllableEnd, wordEdgesKnown: wordEdgesKnown
                ).realize(ruleSet)
            }
        }

        return SyllableRealization(
            coda: realizeConstituent(.coda, in: nucleusEnd..<syllableEnd),
            nucleus: realizeConstituent(.nucleus, in: onsetEnd..<nucleusEnd),
            onset: realizeConstituent(.onset, in: start..<onsetEnd)
        )
    }

    func resolveSegments(in syllables: [Syllable]) throws -> [Phoneme] {
        let ids = syllables.lazy.flatMap { [$0.onset, $0.nucleus, $0.coda].joined() }
        return try ids.map { id in
            guard let phoneme = phonemes[id] else {
                throw SyllableRealization.ValidationError(unknownPhonemeID: id)
            }
            return phoneme
        }
    }
}

private struct RealizationContext {
    enum ExternalContext {
        case phoneme(Phoneme)
        case wordEdge
    }

    enum Match {
        case certain, impossible, possible
    }

    let constituent: Syllable.Constituent
    let index: Int
    let inventory: [Phoneme.ID: Phoneme]
    let onset: Range<Int>
    let segments: [Phoneme]
    let stress: Syllable.Stress
    let syllable: Range<Int>
    let wordEdgesKnown: Bool
}

private extension RealizationContext {
    func match(_ rule: AllophonicRule, external: [AllophonicRule.WordEdge: ExternalContext]) -> Match {
        var neighbourTests: [AllophonicRule.Neighbour: [AllophonicRule.PhonemeTest]] = [:]
        let localMatches = rule.conditions.compactMap { condition -> Match? in
            switch condition {
            case let .atWordEdge(edge): return match(edge, external: external)
            case .firstInOnset: return index == onset.first ? .certain : .impossible
            case let .inConstituent(required): return constituent == required ? .certain : .impossible
            case .inStressedSyllable: return stressMatch
            case let .neighbour(selector, test):
                neighbourTests[selector, default: []].append(test)
                return nil
            }
        }
        let conditionMatches = localMatches + neighbourTests.map { selector, tests in
            match(selector, against: tests, external: external)
        }
        if conditionMatches.contains(.impossible) { return .impossible }
        if conditionMatches.contains(.possible) { return .possible }
        return .certain
    }

    func match(_ edge: AllophonicRule.WordEdge, external: [AllophonicRule.WordEdge: ExternalContext]) -> Match {
        let boundary = switch edge {
        case .end: segments.indices.last
        case .start: segments.indices.first
        }
        if index != boundary { return .impossible }
        if wordEdgesKnown { return .certain }
        switch external[edge] {
        case .phoneme: return .impossible
        case .wordEdge: return .certain
        case nil: return .possible
        }
    }

    func match(
        _ selector: AllophonicRule.Neighbour, against tests: [AllophonicRule.PhonemeTest],
        external: [AllophonicRule.WordEdge: ExternalContext]
    ) -> Match {
        func satisfiesTests(_ phoneme: Phoneme) -> Bool {
            tests.allSatisfy { $0.matches(phoneme) }
        }

        let adjacent = switch selector.direction {
        case .next: index + 1
        case .previous: index - 1
        }
        let domain = switch selector.domain {
        case .sameOnset: onset
        case .samePhonologicalWord: segments.indices
        case .sameSyllable: syllable
        }
        if domain.contains(index), domain.contains(adjacent) {
            return satisfiesTests(segments[adjacent]) ? .certain : .impossible
        }
        if selector.domain == .samePhonologicalWord && !wordEdgesKnown {
            let edge: AllophonicRule.WordEdge = selector.direction == .previous ? .start : .end
            switch external[edge] {
            case let .phoneme(phoneme): return satisfiesTests(phoneme) ? .certain : .impossible
            case .wordEdge: return .impossible
            case nil: return inventory.values.contains(where: satisfiesTests) ? .possible : .impossible
            }
        }
        return .impossible
    }

    func realize(
        _ ruleSet: AllophonicRuleSet, external: [AllophonicRule.WordEdge: ExternalContext] = [:]
    ) -> PhoneRealization {
        let matches = Dictionary(grouping: ruleSet.rules) { match($0, external: external) }
        let certain = Set(matches[.certain, default: []].map(\.output))
        if certain.count > 1 {
            return .ambiguous(certain.sorted { $0.id < $1.id })
        }

        let output = certain.first ?? ruleSet.elsewhere
        if matches[.possible, default: []].contains(where: { $0.output != output }) {
            // Edge and outward-neighbour tests depend on the same missing context.
            let conditions = matches[.possible, default: []].flatMap(\.conditions)
            guard let edge = unresolvedEdge(in: conditions, external: external) else { return .undetermined }
            var context = external
            context[edge] = .wordEdge
            let boundaryResult = realize(ruleSet, external: context)
            guard boundaryResult != .undetermined else { return .undetermined }
            let agrees = inventory.values.allSatisfy { phoneme in
                context[edge] = .phoneme(phoneme)
                return realize(ruleSet, external: context) == boundaryResult
            }
            return agrees ? boundaryResult : .undetermined
        }
        return output.map(PhoneRealization.realized) ?? .unmapped
    }

    var stressMatch: Match {
        switch stress {
        case .primary, .secondary: .certain
        case .unannotated: .possible
        case .unstressed: .impossible
        }
    }

    func unresolvedEdge(
        in conditions: [AllophonicRule.Condition], external: [AllophonicRule.WordEdge: ExternalContext]
    ) -> AllophonicRule.WordEdge? {
        conditions.compactMap { condition -> AllophonicRule.WordEdge? in
            switch condition {
            case let .neighbour(selector, _) where selector.domain == .samePhonologicalWord:
                return selector.direction == .previous ? .start : .end
            default: return nil
            }
        }.first { edge in
            conditions.contains(.atWordEdge(edge)) && match(edge, external: external) == .possible
        }
    }
}

private extension AllophonicRule.PhonemeTest {
    func matches(_ phoneme: Phoneme) -> Bool {
        switch (self, phoneme.kind) {
        case let (.consonantManner(manner), .consonant(consonant)): consonant.manner == manner
        case let (.consonantPrimaryPlace(place), .consonant(consonant)): consonant.primaryPlaces.contains(place)
        case (.consonantManner, .vowel), (.consonantPrimaryPlace, .vowel): false
        case let (.id(id), _): phoneme.id == id
        case let (.nasality(nasality), _): phoneme.nasality == nasality
        }
    }
}
