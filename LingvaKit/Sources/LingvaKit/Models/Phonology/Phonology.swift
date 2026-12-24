/// The inventory and allophonic rules of one language variety.
public struct Phonology: Codable, Equatable {
    public enum Diagnostic: Equatable {
        case unreachableElsewhere(target: Phoneme.ID)
        case unreachableRule(target: Phoneme.ID, rule: AllophonicRule, reason: String)
    }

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
        let inventory = try fields.decodePhonemeInventory(forKey: .phonemes)
        let groups = try fields.nestedContainer(keyedBy: FieldName.self, forKey: .allophonicRules)
        allophonicRules = try groups.allKeys.reduce(into: [:]) { result, key in
            if inventory[key.stringValue] == nil {
                throw DecodingError.dataCorruptedError(
                    forKey: key, in: groups, debugDescription: "unknown target phoneme with id `\(key.stringValue)`"
                )
            }
            result[key.stringValue] = try AllophonicRuleSet(from: groups.superDecoder(forKey: key), inventory: inventory)
        }
        phonemes = inventory
    }
}

public extension Phonology {
    /// Compares the authored rules and the full description of each inventory member.
    static func == (lhs: Phonology, rhs: Phonology) -> Bool {
        lhs.allophonicRules == rhs.allophonicRules && lhs.phonemes.count == rhs.phonemes.count
            && lhs.phonemes.allSatisfy { id, phoneme in
                guard let other = rhs.phonemes[id] else { return false }
                return phoneme.hasSameDescription(as: other)
            }
    }

    /// Reports provable contradictions in authored rules and unconditional coverage of an elsewhere phone.
    var authoringDiagnostics: [Diagnostic] {
        allophonicRules.sorted { $0.key < $1.key }.flatMap { target, ruleSet in
            let rules = ruleSet.rules.sorted { $0.precedesForEncoding($1) }
            var diagnostics = rules.compactMap { rule in
                unreachableReason(for: rule).map { Diagnostic.unreachableRule(target: target, rule: rule, reason: $0) }
            }
            if ruleSet.elsewhere != nil && rules.contains(where: { $0.conditions.isEmpty }) {
                diagnostics.append(.unreachableElsewhere(target: target))
            }
            return diagnostics
        }
    }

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

    func unreachableReason(for rule: AllophonicRule) -> String? {
        var constituents: Set<Syllable.Constituent> = []
        var tests: [AllophonicRule.Neighbour.Direction: [AllophonicRule.PhonemeTest]] = [:]
        let firstInOnset = rule.conditions.contains(.firstInOnset)
        if firstInOnset { constituents.insert(.onset) }
        let hasPrecedingSyllableNeighbour = rule.conditions.contains { condition in
            switch condition {
            case let .neighbour(neighbour, _): neighbour.direction == .previous && neighbour.domain != .samePhonologicalWord
            default: false
            }
        }
        rule.conditions.forEach { condition in
            switch condition {
            case let .inConstituent(part): constituents.insert(part)
            case let .neighbour(neighbour, test):
                if neighbour.domain == .sameOnset { constituents.insert(.onset) }
                tests[neighbour.direction, default: []].append(test)
            default: break
            }
        }
        if constituents.count > 1 {
            let names = constituents.map(\.rawValue).sorted().joined(separator: ", ")
            return "the target would have to belong to multiple constituents (\(names))"
        }
        if firstInOnset && hasPrecedingSyllableNeighbour {
            return "the first segment of an onset cannot have an earlier segment in its syllable"
        }
        if rule.conditions.contains(.atWordEdge(.start)) {
            if constituents.contains(.coda) { return "a coda follows a nucleus and cannot begin a word" }
            if tests[.previous] != nil { return "a word-initial segment cannot have a preceding neighbour in the word" }
        }
        if rule.conditions.contains(.atWordEdge(.end)) {
            if constituents.contains(.onset) { return "an onset precedes a nucleus and cannot end a word" }
            if tests[.next] != nil { return "a word-final segment cannot have a following neighbour in the word" }
        }
        // Selectors with the same direction always refer to the same adjacent occurrence when they match.
        return [AllophonicRule.Neighbour.Direction.previous, .next].compactMap { direction -> String? in
            guard let required = tests[direction] else { return nil }
            let hasCandidate = phonemes.values.contains { candidate in required.allSatisfy { $0.matches(candidate) } }
            return hasCandidate ? nil : "no inventory phoneme satisfies all tests on the \(direction.rawValue) neighbour"
        }.first
    }
}

private struct RealizationContext {
    let constituent: Syllable.Constituent
    let index: Int
    let inventory: [Phoneme.ID: Phoneme]
    let onset: Range<Int>
    let segments: [Phoneme]
    let stress: Syllable.Stress
    let syllable: Range<Int>
    let wordEdgesKnown: Bool
}

extension AllophonicRule.PhonemeTest {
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

private extension RealizationContext {
    func matches(
        _ condition: AllophonicRule.Condition, previous: Phoneme?, next: Phoneme?, stressed: Bool
    ) -> Bool {
        switch condition {
        case .atWordEdge(.end): return next == nil
        case .atWordEdge(.start): return previous == nil
        case .firstInOnset: return index == onset.first
        case let .inConstituent(required): return constituent == required
        case .inStressedSyllable: return stressed
        case let .neighbour(selector, test):
            let adjacent = selector.direction == .previous ? index - 1 : index + 1
            let withinDomain = switch selector.domain {
            case .sameOnset: onset.contains(index) && onset.contains(adjacent)
            case .samePhonologicalWord: true
            case .sameSyllable: syllable.contains(adjacent)
            }
            if !withinDomain { return false }
            let neighbour = selector.direction == .previous ? previous : next
            return neighbour.map(test.matches) ?? false
        }
    }

    /// A nil neighbour is a word boundary. External phonemes that satisfy exactly the
    /// same tests are interchangeable for every rule targeting this occurrence.
    func neighbours(
        _ direction: AllophonicRule.Neighbour.Direction, conditions: Set<AllophonicRule.Condition>
    ) -> [Phoneme?] {
        let adjacent = direction == .previous ? index - 1 : index + 1
        if segments.indices.contains(adjacent) { return [segments[adjacent]] }
        if wordEdgesKnown { return [nil] }

        let selector = AllophonicRule.Neighbour(direction: direction, domain: .samePhonologicalWord)
        let tests = Set(conditions.compactMap { condition -> AllophonicRule.PhonemeTest? in
            switch condition {
            case let .neighbour(location, test) where location == selector: test
            default: nil
            }
        })
        if tests.isEmpty {
            let edge: AllophonicRule.WordEdge = direction == .previous ? .start : .end
            return conditions.contains(.atWordEdge(edge)) ? [nil, inventory.values.first] : [nil]
        }

        var signatures: Set<Set<AllophonicRule.PhonemeTest>> = []
        return inventory.values.reduce(into: [nil]) { choices, phoneme in
            let signature = tests.filter { $0.matches(phoneme) }
            if signatures.insert(signature).inserted { choices.append(phoneme) }
        }
    }

    func phones(
        in ruleSet: AllophonicRuleSet, previous: Phoneme?, next: Phoneme?, stressed: Bool
    ) -> Set<Phone> {
        let phones = Set(ruleSet.rules.compactMap { rule in
            let applies = rule.conditions.allSatisfy { matches($0, previous: previous, next: next, stressed: stressed) }
            return applies ? rule.output : nil
        })
        if phones.isEmpty, let elsewhere = ruleSet.elsewhere { return [elsewhere] }
        return phones
    }

    func realize(_ ruleSet: AllophonicRuleSet) -> PhoneRealization {
        let conditions = Set(ruleSet.rules.flatMap(\.conditions))
        let previousOptions = neighbours(.previous, conditions: conditions)
        let nextOptions = neighbours(.next, conditions: conditions)
        let stressOptions = switch stress {
        case .primary, .secondary: [true]
        case .unstressed: [false]
        case .unannotated: conditions.contains(.inStressedSyllable) ? [false, true] : [false]
        }

        var guaranteed: Set<Phone>?
        var outcomesAgree = true
        previousOptions.forEach { previous in
            nextOptions.forEach { next in
                stressOptions.forEach { stressed in
                    let phones = phones(in: ruleSet, previous: previous, next: next, stressed: stressed)
                    if let common = guaranteed {
                        if common != phones { outcomesAgree = false }
                        guaranteed = common.intersection(phones)
                    } else {
                        guaranteed = phones
                    }
                }
            }
        }

        let common = guaranteed ?? []
        if common.count > 1 { return .ambiguous(common.sorted { $0.id < $1.id }) }
        if !outcomesAgree { return .undetermined }
        return common.first.map(PhoneRealization.realized) ?? .unmapped
    }
}
