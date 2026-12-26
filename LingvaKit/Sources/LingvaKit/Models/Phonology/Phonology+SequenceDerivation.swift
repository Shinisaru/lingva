extension Phonology {
    /// Resolve every inventory reference and match all rules on the same input snapshot.
    func sequenceDerivation(for word: PhonologicalWord) throws -> SequenceDerivation {
        if word.isEmpty { throw EmptyPhonologicalWordError() }
        let segments = try resolveSegments(in: word)
        let matches = try sequenceMatches(in: segments)
        let slots = word.enumerated().flatMap { index, syllable in
            let host = SyllableHost.input(index)
            return Array(repeating: Slot(host: host, part: .onset), count: syllable.onset.count)
                + Array(repeating: Slot(host: host, part: .nucleus), count: syllable.nucleus.count)
                + Array(repeating: Slot(host: host, part: .coda), count: syllable.coda.count)
        }

        var builder = DerivationBuilder(slots: slots)
        var beginning = 0
        try matches.forEach { match in
            try builder.retain(beginning..<match.range.lowerBound)
            try builder.apply(match)
            beginning = match.range.upperBound
        }
        try builder.retain(beginning..<segments.count)
        return try builder.finish(inputSegments: segments)
    }
}

private extension Phonology {
    func sequenceMatches(in segments: [Phoneme]) throws -> [RuleMatch] {
        if sequenceRules.isEmpty { return [] }
        // IDs order diagnostics when two declarations match at the same position.
        let rules = sequenceRules.sorted { $0.id < $1.id }
        return try segments.indices.reduce(into: [RuleMatch]()) { matches, start in
            let suffix = segments[start...]
            try rules.forEach { rule in
                if rule.pattern.count > suffix.count || rule.atStart && start != 0 { return }
                if rule.atEnd && rule.pattern.count != suffix.count { return }
                if rule.pattern.matchedPrefixLength(in: suffix, classes: phonemeClasses) != rule.pattern.count { return }
                let range = start..<start + rule.pattern.count
                if let previous = matches.last, previous.range.overlaps(range) {
                    throw SequenceRealizationError.overlappingMatches(firstRule: previous.rule.id, firstRange: previous.range,
                                                                      secondRule: rule.id, secondRange: range)
                }
                matches.append(RuleMatch(range: range, rule: rule))
            }
        }
    }
}

/// Alignment and syllable placement are calculated before selecting phones or projecting tone.
struct SequenceDerivation {
    enum Material: Equatable {
        case input(Int)
        case phone(Phone)
    }

    struct Occurrence {
        let constituent: Syllable.Constituent
        let matchStart: Int
        let material: Material
        let moraPlan: SequenceRule.Moras
        let sources: [Int]
        let syllableIndex: Int
    }

    let applications: [SequenceApplication]
    let inputSegments: [Phoneme]
    let outputs: [Occurrence]
    let syllableSources: [Int?]
}

private struct DerivationBuilder {
    let slots: [Slot]
    var applications: [SequenceApplication] = []
    var currentHost: SyllableHost?
    var hasNucleus = false
    var outputs: [SequenceDerivation.Occurrence] = []
    var seenHosts: Set<SyllableHost> = []
    var syllableSources: [Int?] = []

    mutating func append(
        _ material: SequenceDerivation.Material, sources: [Int], at slot: Slot, moras: SequenceRule.Moras, matchStart: Int
    ) throws {
        if slot.host != currentHost {
            try checkNucleus()
            if !seenHosts.insert(slot.host).inserted {
                throw SequenceRealizationError.discontinuousSyllable(outputIndex: outputs.count)
            }
            currentHost = slot.host
            hasNucleus = false
            syllableSources.append(slot.host.source)
        } else if let last = outputs.last, slot.part.order < last.constituent.order {
            throw SequenceRealizationError.outOfOrderConstituent(outputIndex: outputs.count, constituent: slot.part)
        }
        if slot.part == .nucleus { hasNucleus = true }
        outputs.append(.init(constituent: slot.part, matchStart: matchStart, material: material,
                             moraPlan: moras, sources: sources, syllableIndex: syllableSources.count - 1))
    }

    mutating func apply(_ match: RuleMatch) throws {
        let start = match.range.lowerBound
        let outputStart = outputs.count
        try match.rule.output.forEach { output in
            let placement: Slot
            switch output.placement {
            case let .input(index):
                placement = slots[start + index]
            case let .inSyllable(index, constituent):
                placement = Slot(host: slots[start + index].host, part: constituent)
            case let .newSyllable(group, constituent):
                placement = Slot(host: .inserted(matchStart: start, group: group), part: constituent)
            }
            switch output.material {
            case let .input(index):
                try append(.input(start + index), sources: [start + index], at: placement, moras: output.moras, matchStart: start)
            case let .phone(phone, sources):
                try append(.phone(phone), sources: sources.map { start + $0 }, at: placement, moras: output.moras, matchStart: start)
            }
        }
        applications.append(SequenceApplication(ruleID: match.rule.id, inputRange: match.range, outputRange: outputStart..<outputs.count))
    }

    func finish(inputSegments: [Phoneme]) throws -> SequenceDerivation {
        try checkNucleus()
        return SequenceDerivation(applications: applications, inputSegments: inputSegments, outputs: outputs, syllableSources: syllableSources)
    }

    mutating func retain(_ range: Range<Int>) throws {
        try range.forEach { index in
            try append(.input(index), sources: [index], at: slots[index], moras: .inherit(0), matchStart: index)
        }
    }

    private func checkNucleus() throws {
        if currentHost != nil && !hasNucleus {
            throw SequenceRealizationError.missingNucleus(outputSyllable: syllableSources.count - 1)
        }
    }
}

private struct RuleMatch {
    let range: Range<Int>
    let rule: SequenceRule
}

private struct Slot {
    let host: SyllableHost
    let part: Syllable.Constituent
}

private enum SyllableHost: Hashable {
    case input(Int)
    case inserted(matchStart: Int, group: Int)
}

extension Syllable.Constituent {
    var order: Int {
        switch self {
        case .onset: 0
        case .nucleus: 1
        case .coda: 2
        }
    }
}

private extension SyllableHost {
    var source: Int? {
        switch self {
        case let .input(index): index
        case .inserted: nil
        }
    }
}
