extension Phonology {
    func openRightPhones(_ syllables: [SyllableRealization], completions: [PhoneRealization]? = nil) -> [SyllableRealization] {
        guard let rules = phrasePhonology?.segmentRules, !rules.isEmpty else { return syllables }
        return syllables.applying(PhrasePhoneRules(rules), targets: completions, before: [.undetermined])
    }

    func openRightPhoneTransform() -> ((PhoneRealization) -> PhoneRealization)? {
        guard let rules = phrasePhonology?.segmentRules, !rules.isEmpty else { return nil }
        let index = PhrasePhoneRules(rules)
        return { index.output(for: $0, before: .undetermined) }
    }

    func openRightTrace(_ word: EvaluatedWord) -> WordRealizationTrace {
        let trace = word.trace
        guard phrasePhonology?.segmentRules.isEmpty == false else { return trace }
        return WordRealizationTrace(syllables: openRightPhones(trace.syllables, completions: word.finalCompletions),
                                    guaranteedChanges: trace.guaranteedChanges, possibleChanges: trace.possibleChanges,
                                    alignment: trace.alignment, prosody: trace.prosody)
    }

    /// The word outputs are a single snapshot. An empty word occupies its position and blocks the juncture.
    func phrasePhones(_ words: [EvaluatedWord], boundaries: [PhonologicalPhrase.Boundary], openRight: Bool) -> [[SyllableRealization]] {
        guard let rules = phrasePhonology?.segmentRules, !rules.isEmpty else { return words.map(\.trace.syllables) }
        let index = PhrasePhoneRules(rules)
        return words.enumerated().map { position, word in
            let syllables = word.trace.syllables
            if position == words.count - 1 {
                return openRight ? syllables.applying(index, targets: word.finalCompletions, before: [.undetermined]) : syllables
            }
            let next = words[position + 1]
            guard boundaries[position] == .word, let first = next.trace.syllables.first,
                  let following = first.onset.first ?? first.nucleus.first ?? first.coda.first else { return syllables }
            return syllables.applying(index, targets: word.finalCompletions, before: next.initialCompletions ?? [following])
        }
    }
}

/// Word-local summaries stay in the trace. An edge also retains its distinct stress completions when they disagree.
struct EvaluatedWord {
    let finalCompletions: [PhoneRealization]?
    let grammaticalOutputs: [Int: [Int]]
    let initialCompletions: [PhoneRealization]?
    let trace: WordRealizationTrace

    init(finalCompletions: [PhoneRealization]?, grammaticalOutputs: [Int: [Int]] = [:],
         initialCompletions: [PhoneRealization]?, trace: WordRealizationTrace) {
        self.finalCompletions = finalCompletions
        self.grammaticalOutputs = grammaticalOutputs
        self.initialCompletions = initialCompletions
        self.trace = trace
    }
}

private struct PhrasePhoneRules {
    let byTarget: [Phone: [Phone: Phone]]

    init(_ rules: [PhrasePhonology.SegmentRule]) {
        byTarget = rules.reduce(into: [:]) { index, rule in
            if rule.target != rule.output { index[rule.target, default: [:]][rule.following] = rule.output }
        }
    }

    func output(for target: PhoneRealization, before following: PhoneRealization) -> PhoneRealization {
        func before(_ phone: Phone) -> PhoneRealization {
            target.mapping { byTarget[$0]?[phone] ?? $0 }
        }

        switch following {
        case let .realized(phone):
            return before(phone)
        case .unmapped, .undetermined:
            // No applicable rule, including an actual phrase end, preserves the target.
            let triggers = target.phones.reduce(into: Set<Phone>()) { triggers, phone in
                if let matches = byTarget[phone] { triggers.formUnion(matches.keys) }
            }
            return .shared([target] + triggers.map(before))
        case let .ambiguous(phones):
            let outputs = phones.map(before)
            if let first = outputs.first, outputs.dropFirst().allSatisfy({ $0 == first }) { return first }
            return .ambiguous(Set(outputs.flatMap(\.phones)).sorted { $0.id < $1.id })
        case let .variants(phones):
            let outputs = phones.map(before)
            if outputs.allSatisfy({ output in
                switch output {
                case .realized, .variants: true
                default: false
                }
            }) {
                let licensed = Set(outputs.flatMap(\.phones))
                if licensed.count == 1, let phone = licensed.first { return .realized(phone) }
                return .variants(licensed.sorted { $0.id < $1.id })
            }
            return .shared(outputs)
        }
    }
}

extension PhoneRealization {
    /// Distinct compatible completions agree on the result, or on at least two conflicting phones.
    static func shared(_ outcomes: [Self]) -> Self {
        guard let first = outcomes.first else { return .undetermined }
        if outcomes.dropFirst().allSatisfy({ $0 == first }) { return first }
        guard case let .ambiguous(phones) = first else { return .undetermined }
        let guaranteed = outcomes.dropFirst().reduce(into: Set(phones)) { common, result in
            switch result {
            case let .ambiguous(values): common.formIntersection(values)
            default: common.removeAll()
            }
        }
        return guaranteed.count >= 2 ? .ambiguous(guaranteed.sorted { $0.id < $1.id }) : .undetermined
    }
}

private extension Array where Element == SyllableRealization {
    func applying(_ rules: PhrasePhoneRules, targets: [PhoneRealization]?, before following: [PhoneRealization]) -> Self {
        guard let last, let target = last.coda.last ?? last.nucleus.last ?? last.onset.last else { return self }
        let output: PhoneRealization
        if targets == nil, following.count == 1, let trigger = following.first {
            output = rules.output(for: target, before: trigger)
        } else {
            // Different words supply independent stress completions at this juncture.
            output = .shared((targets ?? [target]).flatMap { option in following.map { rules.output(for: option, before: $0) } })
        }
        if output == target { return self }

        var coda = last.coda, nucleus = last.nucleus, onset = last.onset
        if !coda.isEmpty { coda[coda.count - 1] = output }
        else if !nucleus.isEmpty { nucleus[nucleus.count - 1] = output }
        else { onset[onset.count - 1] = output }
        var result = self
        result[count - 1] = .init(coda: coda, nucleus: nucleus, onset: onset)
        return result
    }
}

private extension PhoneRealization {
    func mapping(_ transform: (Phone) -> Phone) -> Self {
        switch self {
        case let .realized(phone): return .realized(transform(phone))
        case let .ambiguous(phones), let .variants(phones):
            let mapped = Set(phones.map(transform))
            if mapped.count == 1, let phone = mapped.first { return .realized(phone) }
            let sorted = mapped.sorted { $0.id < $1.id }
            switch self {
            case .ambiguous: return .ambiguous(sorted)
            default: return .variants(sorted)
            }
        case .undetermined, .unmapped: return self
        }
    }

    var phones: [Phone] {
        switch self {
        case let .ambiguous(phones), let .variants(phones): phones
        case let .realized(phone): [phone]
        case .unmapped, .undetermined: []
        }
    }
}
