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

    /// Reports provable contradictions and elsewhere phones whose ordinary rules cover every context.
    var authoringDiagnostics: [Diagnostic] {
        allophonicRules.sorted { $0.key < $1.key }.flatMap { target, ruleSet in
            let rules = ruleSet.rules.sorted { $0.precedesForEncoding($1) }
            var diagnostics = rules.compactMap { rule in
                unreachableReason(for: rule).map { Diagnostic.unreachableRule(target: target, rule: rule, reason: $0) }
            }
            if ruleSet.elsewhere != nil && coversEveryContext(rules) {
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
    func coversEveryContext(_ rules: [AllophonicRule]) -> Bool {
        if rules.contains(where: { $0.conditions.isEmpty }) { return true }
        let conditions = Set(rules.flatMap(\.conditions))
        let previous = phonemes.representatives(for: conditions.neighbourTests(.previous))
        let next = phonemes.representatives(for: conditions.neighbourTests(.next))

        return SegmentPosition.all.allSatisfy { position in
            // A neighbour outside the syllable may be absent at the boundary of the word.
            let left: [Phoneme?] = position.previousDomain == .samePhonologicalWord ? [nil] + previous : previous
            let right: [Phoneme?] = position.nextDomain == .samePhonologicalWord ? [nil] + next : next
            return left.allSatisfy { before in
                right.allSatisfy { after in
                    // Stress can only enable additional rules under the current positive stress condition.
                    rules.contains { position.matches($0, previous: before, next: after, stressed: false) }
                }
            }
        }
    }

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

/// The narrowest shared domain on each side determines all available neighbour selectors.
private struct SegmentPosition {
    let constituent: Syllable.Constituent
    let nextDomain: AllophonicRule.Neighbour.Domain
    let previousDomain: AllophonicRule.Neighbour.Domain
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

private extension Dictionary where Key == Phoneme.ID, Value == Phoneme {
    /// Rules cannot distinguish inventory members with the same set of matching tests.
    func representatives(for tests: Set<AllophonicRule.PhonemeTest>) -> [Phoneme] {
        if tests.isEmpty { return Array(values.prefix(1)) }
        var signatures: Set<Set<AllophonicRule.PhonemeTest>> = []
        return values.filter { phoneme in
            signatures.insert(tests.filter { $0.matches(phoneme) }).inserted
        }
    }
}

private extension RealizationContext {
    func domain(at adjacent: Int) -> AllophonicRule.Neighbour.Domain {
        if constituent == .onset && onset.contains(adjacent) { return .sameOnset }
        if syllable.contains(adjacent) { return .sameSyllable }
        return .samePhonologicalWord
    }

    /// A nil neighbour is a word boundary. External phonemes that satisfy exactly the
    /// same tests are interchangeable for every rule targeting this occurrence.
    func neighbours(
        _ direction: AllophonicRule.Neighbour.Direction, conditions: Set<AllophonicRule.Condition>
    ) -> [Phoneme?] {
        let adjacent = direction == .previous ? index - 1 : index + 1
        if segments.indices.contains(adjacent) { return [segments[adjacent]] }
        if wordEdgesKnown { return [nil] }

        let tests = conditions.neighbourTests(direction, restrictedTo: .samePhonologicalWord)
        let edge: AllophonicRule.WordEdge = direction == .previous ? .start : .end
        if tests.isEmpty && !conditions.contains(.atWordEdge(edge)) { return [nil] }
        return [nil] + inventory.representatives(for: tests)
    }

    func phones(
        in ruleSet: AllophonicRuleSet, at position: SegmentPosition, previous: Phoneme?, next: Phoneme?, stressed: Bool
    ) -> Set<Phone> {
        let phones = Set(ruleSet.rules.compactMap { rule in
            let applies = position.matches(rule, previous: previous, next: next, stressed: stressed)
            return applies ? rule.output : nil
        })
        if phones.isEmpty, let elsewhere = ruleSet.elsewhere { return [elsewhere] }
        return phones
    }

    func realize(_ ruleSet: AllophonicRuleSet) -> PhoneRealization {
        let position = SegmentPosition(
            constituent: constituent, nextDomain: domain(at: index + 1), previousDomain: domain(at: index - 1)
        )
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
                    let phones = phones(in: ruleSet, at: position, previous: previous, next: next, stressed: stressed)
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

private extension SegmentPosition {
    /// Every syllable has a nucleus. An onset must have a following segment in its syllable,
    /// and a coda must have a preceding one. Nuclei and margins may each span several segments.
    static var all: [Self] {
        func positions(
            _ constituent: Syllable.Constituent,
            previous: [AllophonicRule.Neighbour.Domain], next: [AllophonicRule.Neighbour.Domain]
        ) -> [Self] {
            previous.flatMap { before in
                next.map { after in Self(constituent: constituent, nextDomain: after, previousDomain: before) }
            }
        }
        let syllableOrWord: [AllophonicRule.Neighbour.Domain] = [.sameSyllable, .samePhonologicalWord]
        return positions(.onset, previous: [.samePhonologicalWord, .sameOnset], next: [.sameOnset, .sameSyllable])
            + positions(.nucleus, previous: syllableOrWord, next: syllableOrWord)
            + positions(.coda, previous: [.sameSyllable], next: syllableOrWord)
    }

    func matches(_ rule: AllophonicRule, previous: Phoneme?, next: Phoneme?, stressed: Bool) -> Bool {
        rule.conditions.allSatisfy { condition in
            switch condition {
            case .atWordEdge(.end): return next == nil
            case .atWordEdge(.start): return previous == nil
            case .firstInOnset: return constituent == .onset && previousDomain != .sameOnset
            case let .inConstituent(required): return constituent == required
            case .inStressedSyllable: return stressed
            case let .neighbour(selector, test):
                let domain = selector.direction == .previous ? previousDomain : nextDomain
                switch selector.domain {
                case .sameOnset where domain != .sameOnset: return false
                case .sameSyllable where domain == .samePhonologicalWord: return false
                case .sameOnset, .sameSyllable, .samePhonologicalWord:
                    let neighbour = selector.direction == .previous ? previous : next
                    return neighbour.map(test.matches) ?? false
                }
            }
        }
    }
}

private extension Set where Element == AllophonicRule.Condition {
    func neighbourTests(
        _ direction: AllophonicRule.Neighbour.Direction, restrictedTo domain: AllophonicRule.Neighbour.Domain? = nil
    ) -> Set<AllophonicRule.PhonemeTest> {
        Set<AllophonicRule.PhonemeTest>(compactMap { condition in
            switch condition {
            case let .neighbour(selector, test) where selector.direction == direction && (domain == nil || selector.domain == domain):
                test
            default: nil
            }
        })
    }
}
