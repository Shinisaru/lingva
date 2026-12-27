extension Phonology {
    /// Reuse the left side of a reading when looking for a compatible, concrete following form.
    func continuationPhoneEvidence(
        _ targets: Set<Phone>, preceding: EvaluatedWord?, target: EvaluatedWord, canCrossPreceding: (String) -> Bool?
    ) -> (EvaluatedWord) -> [Phone: PhrasePhoneMatchEvidence] {
        guard !targets.isEmpty, let profile = phrasePhonology, let final = PhraseEdge.final(in: target.trace.syllables) else {
            return { _ in [:] }
        }
        let finalTargets = target.finalCompletions ?? [final.phone]
        let left: Set<EdgeReading>?
        if !profile.scopedSegmentRules.isEmpty, let preceding, let precedingEdge = PhraseEdge.final(in: preceding.trace.syllables),
           PhraseEdge.initial(in: target.trace.syllables)?.hasSameAddress(as: final) == true {
            let progressive = ProgressivePhraseRules(profile.scopedSegmentRules)
            left = progressive.process(donors: preceding.finalCompletions ?? [precedingEdge.phone], targets: finalTargets,
                                       canCross: canCrossPreceding)
        } else {
            left = nil
        }
        if !profile.hasRegressivePhoneRules {
            let evidence = collectingPhoneEvidence(finalTargets, left: left, right: nil, required: targets).evidence
            return { _ in evidence }
        }
        let regressive = RegressivePhraseRules(profile)
        return { following in
            let right = PhraseEdge.initial(in: following.trace.syllables).map { edge in
                regressive.process(donors: following.initialCompletions ?? [edge.phone], targets: finalTargets,
                                   canCopyVoice: final.constituent == .coda && edge.constituent == .onset)
            }
            return collectingPhoneEvidence(finalTargets, left: left, right: right, required: targets).evidence
        }
    }

    func openRightPhones(_ syllables: [SyllableRealization], completions: [PhoneRealization]? = nil) -> [SyllableRealization] {
        guard let profile = phrasePhonology, profile.hasRegressivePhoneRules,
              let edge = PhraseEdge.final(in: syllables) else { return syllables }
        let rules = RegressivePhraseRules(profile)
        let targets = completions ?? [edge.phone]
        let right = rules.openRight(targets: targets, isCoda: edge.constituent == .coda)
        return edge.replacing(in: syllables, with: rewritten(targets, right: right))
    }

    func openRightPhoneTransform(isCoda: Bool) -> ((PhoneRealization) -> PhoneRealization)? {
        guard let profile = phrasePhonology, profile.hasRegressivePhoneRules else { return nil }
        let rules = RegressivePhraseRules(profile)
        return { phone in
            let right = rules.openRight(targets: [phone], isCoda: isCoda)
            return rewritten([phone], right: right)
        }
    }

    func openRightTrace(_ word: EvaluatedWord) -> WordRealizationTrace {
        let trace = word.trace
        guard phrasePhonology?.hasRegressivePhoneRules == true else { return trace }
        return WordRealizationTrace(syllables: openRightPhones(trace.syllables, completions: word.finalCompletions),
                                    guaranteedChanges: trace.guaranteedChanges, possibleChanges: trace.possibleChanges,
                                    alignment: trace.alignment, prosody: trace.prosody)
    }

    /// Exact structural guards read compatible phone outcomes before the public phone summary.
    func phrasePhoneSnapshot(
        _ words: [EvaluatedWord], phrase: PhonologicalPhrase, openRight: Bool, checkingFinalPhones: [Int: Set<Phone>]
    ) -> PhrasePhoneSnapshot {
        guard let profile = phrasePhonology, profile.hasPhoneRules || !checkingFinalPhones.isEmpty else {
            return .init(finalPhoneEvidence: [:], syllables: words.map(\.trace.syllables))
        }
        let progressive = ProgressivePhraseRules(profile.scopedSegmentRules)
        let regressive = RegressivePhraseRules(profile)
        let edges = words.map { word in
            (initial: PhraseEdge.initial(in: word.trace.syllables), final: PhraseEdge.final(in: word.trace.syllables))
        }

        var evidence: [Int: [Phone: PhrasePhoneMatchEvidence]] = [:]
        let surface = words.enumerated().map { position, word in
            let syllables = word.trace.syllables
            guard let initial = edges[position].initial, let final = edges[position].final else { return syllables }
            let initialTargets = word.initialCompletions ?? [initial.phone]
            let finalTargets = word.finalCompletions ?? [final.phone]
            let left: Set<EdgeReading>?
            if !profile.scopedSegmentRules.isEmpty, position > 0, phrase.boundaries[position - 1] == .word,
               let preceding = edges[position - 1].final {
                let donors = words[position - 1].finalCompletions ?? [preceding.phone]
                left = progressive.process(donors: donors, targets: initialTargets,
                                           canCross: { phrase.allowsJuncture(position, in: $0) })
            } else {
                left = nil
            }

            let right: Set<EdgeReading>?
            if !profile.hasRegressivePhoneRules {
                right = nil
            } else if position == words.count - 1, openRight {
                right = regressive.openRight(targets: finalTargets, isCoda: final.constituent == .coda)
            } else if position + 1 < words.count, phrase.boundaries[position] == .word, let following = edges[position + 1].initial {
                let donors = words[position + 1].initialCompletions ?? [following.phone]
                right = regressive.process(donors: donors, targets: finalTargets,
                                           canCopyVoice: final.constituent == .coda && following.constituent == .onset)
            } else {
                right = nil
            }

            let commonEdge = initial.hasSameAddress(as: final)
            let required = checkingFinalPhones[position] ?? []
            let finalLeft = commonEdge ? left : nil
            let changesFinal = finalLeft != nil || right != nil
            let finalUpdate: PhoneRealization?
            if !required.isEmpty {
                let output = collectingPhoneEvidence(finalTargets, left: finalLeft, right: right, required: required)
                evidence[position] = output.evidence
                finalUpdate = changesFinal ? output.summary : nil
            } else {
                finalUpdate = changesFinal ? rewritten(finalTargets, left: finalLeft, right: right) : nil
            }
            let afterInitial = commonEdge ? syllables : left.map {
                initial.replacing(in: syllables, with: rewritten(initialTargets, left: $0))
            } ?? syllables
            return finalUpdate.map { final.replacing(in: afterInitial, with: $0) } ?? afterInitial
        }
        return .init(finalPhoneEvidence: evidence, syllables: surface)
    }

    /// The word outputs are a single snapshot. An empty word occupies its position and blocks the juncture.
    func phrasePhones(_ words: [EvaluatedWord], phrase: PhonologicalPhrase, openRight: Bool) -> [[SyllableRealization]] {
        phrasePhoneSnapshot(words, phrase: phrase, openRight: openRight, checkingFinalPhones: [:]).syllables
    }
}

extension PhrasePhonology {
    var hasPhoneRules: Bool { hasRegressivePhoneRules || !scopedSegmentRules.isEmpty }

    var hasRegressivePhoneRules: Bool { !segmentRules.isEmpty || voicingAssimilation != nil }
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

struct PhrasePhoneMatchEvidence {
    let hasMissing: Bool
    let mayDiffer: Bool
    let mayMatch: Bool
}

struct PhrasePhoneSnapshot {
    let finalPhoneEvidence: [Int: [Phone: PhrasePhoneMatchEvidence]]
    let syllables: [[SyllableRealization]]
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

/// All competing or licensed donor alternatives within one compatible reading.
private struct EdgeReading: Hashable {
    enum Kind: Hashable {
        case conflict, fixed, variants
    }

    typealias Writes = [Phone: Set<Phone>]

    static let identity = EdgeReading(kind: .fixed, alternatives: [[:]])

    let alternatives: Set<Writes>
    let kind: Kind

    init(kind: Kind, alternatives: Set<Writes>) {
        self.alternatives = alternatives
        self.kind = alternatives.count == 1 ? .fixed : kind
    }

    func evaluate(_ output: (Writes) -> PhoneRealization) -> PhoneRealization {
        let results = alternatives.map(output)
        switch kind {
        case .fixed:
            return results.first ?? .undetermined
        case .conflict:
            if let first = results.first, results.dropFirst().allSatisfy({ $0 == first }) { return first }
            let known = results.filter { $0 != .undetermined }
            if known.count != results.count {
                // A second reading can contribute unknown phones without erasing a conflict already established.
                guard let first = known.first,
                      first.isConflict || known.dropFirst().contains(where: { $0 != first }) else { return .undetermined }
            }
            return .mergedPhones(known.flatMap(\.phones), conflicting: true)
        case .variants:
            if results.allSatisfy(\.isLicensed) { return .mergedPhones(results.flatMap(\.phones), conflicting: false) }
            return .shared(results)
        }
    }
}

private struct EdgeDonors {
    let kind: EdgeReading.Kind
    let phones: Set<Phone>
    let unknown: Bool

    init(_ realization: PhoneRealization, possible: Set<Phone>) {
        switch realization {
        case let .realized(phone):
            kind = .fixed
            phones = [phone]
        case let .ambiguous(phones):
            kind = .conflict
            self.phones = Set(phones)
        case let .variants(phones):
            kind = .variants
            self.phones = Set(phones)
        case .unmapped, .undetermined:
            kind = .fixed
            phones = possible
        }
        unknown = realization.needsDonorCompletions
    }
}

private struct PhraseEdge {
    let constituent: Syllable.Constituent
    let phone: PhoneRealization
    let segmentIndex: Int
    let syllableIndex: Int

    static func final(in syllables: [SyllableRealization]) -> Self? {
        guard let index = syllables.indices.last else { return nil }
        let syllable = syllables[index]
        return edge(syllableIndex: index, parts: [(.coda, syllable.coda), (.nucleus, syllable.nucleus), (.onset, syllable.onset)], initial: false)
    }

    static func initial(in syllables: [SyllableRealization]) -> Self? {
        guard let syllable = syllables.first else { return nil }
        return edge(syllableIndex: 0, parts: [(.onset, syllable.onset), (.nucleus, syllable.nucleus), (.coda, syllable.coda)], initial: true)
    }

    func hasSameAddress(as other: Self) -> Bool {
        syllableIndex == other.syllableIndex && constituent == other.constituent && segmentIndex == other.segmentIndex
    }

    func replacing(in syllables: [SyllableRealization], with output: PhoneRealization) -> [SyllableRealization] {
        if output == phone { return syllables }
        let syllable = syllables[syllableIndex]
        var coda = syllable.coda
        var nucleus = syllable.nucleus
        var onset = syllable.onset
        switch constituent {
        case .coda: coda[segmentIndex] = output
        case .nucleus: nucleus[segmentIndex] = output
        case .onset: onset[segmentIndex] = output
        }
        var result = syllables
        result[syllableIndex] = .init(coda: coda, nucleus: nucleus, onset: onset)
        return result
    }
}

private struct ProgressivePhraseRules {
    typealias ScopedRule = PhrasePhonology.ScopedSegmentRule
    typealias ScopeWrites = [Phone: EdgeReading.Writes]

    let byTarget: [Phone: [ScopedRule]]

    init(_ rules: [ScopedRule]) {
        byTarget = Dictionary(grouping: rules, by: \.target)
    }

    func process(donors: [PhoneRealization], targets: [PhoneRealization], canCross: (String) -> Bool?) -> Set<EdgeReading>? {
        let targetPhones = Set(targets.flatMap(\.phones))
        let scoped = Dictionary(grouping: targetPhones.flatMap { byTarget[$0, default: []] }, by: \.level)
        if scoped.isEmpty { return nil }

        let activation = scoped.map { (rules: $0.value, allowed: canCross($0.key)) }
        let active = activation.filter { $0.allowed == true }.flatMap(\.rules)
        let optional = activation.filter { $0.allowed == nil }.map(\.rules)
        let eligibleDonors = Set((active + optional.flatMap { $0 }).map(\.preceding))
        if eligibleDonors.isEmpty { return nil }

        return donors.reduce(into: Set<EdgeReading>()) { result, donor in
            let candidates = EdgeDonors(donor, possible: eligibleDonors)
            let applicable = { (rule: ScopedRule) in candidates.phones.contains(rule.preceding) }
            let baseline = active.filter(applicable)
            let unknown = optional.map { $0.filter(applicable) }.filter { !$0.isEmpty }
            var decisions = Set([Set<ScopedRule>()])
            if !unknown.isEmpty {
                decisions.insert(Set(unknown.flatMap { $0 }))
                unknown.forEach { decisions.insert(Set($0)) }
                // A phone can disappear only when all optional tiers that write it
                // stay closed. Opening the remaining tiers witnesses any loss of
                // its default across competing donor alternatives.
                let possibleOutputs = targetPhones.union(unknown.flatMap { $0.map(\.output) })
                possibleOutputs.forEach { phone in
                    let withoutWriters = unknown.filter { !($0.contains { $0.output == phone }) }
                    decisions.insert(Set(withoutWriters.flatMap { $0 }))
                }
            }

            decisions.forEach { enabled in
                let writes = (baseline + Array(enabled)).reduce(into: ScopeWrites()) { index, rule in
                    index[rule.preceding, default: [:]][rule.target, default: []].insert(rule.output)
                }
                let maps = candidates.phones.map { writes[$0, default: [:]] }
                if candidates.unknown {
                    result.insert(.identity)
                    maps.forEach { result.insert(EdgeReading(kind: .fixed, alternatives: [$0])) }
                } else {
                    result.insert(EdgeReading(kind: candidates.kind, alternatives: Set(maps)))
                }
            }
        }
    }
}

private struct RegressivePhraseRules {
    private enum Voice {
        case voiced, voiceless
    }

    let exact: [Phone: [Phone: Phone]]
    let pairs: [Phone: PhrasePhonology.VoicingAssimilation.Pair]
    let voiced: Set<Phone>
    let voiceless: Set<Phone>
    let unspecified: Set<Phone>

    init(_ profile: PhrasePhonology) {
        exact = profile.segmentRules.reduce(into: [:]) { index, rule in
            index[rule.target, default: [:]][rule.following] = rule.output
        }
        let assimilation = profile.voicingAssimilation
        pairs = (assimilation?.pairs ?? []).reduce(into: [:]) { index, pair in
            index[pair.voiced] = pair
            index[pair.voiceless] = pair
        }
        voiced = assimilation?.voicedDonors ?? []
        voiceless = assimilation?.voicelessDonors ?? []
        unspecified = assimilation?.unspecifiedDonors ?? []
    }

    func openRight(targets: [PhoneRealization], isCoda: Bool) -> Set<EdgeReading> {
        let withoutVoice = process(donors: [.undetermined], targets: targets, canCopyVoice: false)
        if !isCoda || pairs.isEmpty { return withoutVoice }
        return withoutVoice.union(process(donors: [.undetermined], targets: targets, canCopyVoice: true))
    }

    func process(donors: [PhoneRealization], targets: [PhoneRealization], canCopyVoice: Bool) -> Set<EdgeReading> {
        let targetPhones = Set(targets.flatMap(\.phones))
        let canCopy = canCopyVoice && targetPhones.contains { pairs[$0] != nil }
        var possibleDonors: Set<Phone> = []
        if donors.contains(where: \.needsDonorCompletions) {
            targetPhones.forEach {
                if let matches = exact[$0] { possibleDonors.formUnion(matches.keys) }
            }
            if canCopy { possibleDonors.formUnion(voiced.union(voiceless).union(unspecified)) }
        }

        func choices(for donor: Phone) -> Set<EdgeReading.Writes> {
            func writes(_ voice: Voice?) -> EdgeReading.Writes {
                targetPhones.reduce(into: [:]) { result, target in
                    if let explicit = exact[target]?[donor] {
                        result[target] = [explicit]
                    } else if let voice, let pair = pairs[target] {
                        switch voice {
                        case .voiced: result[target] = [pair.voiced]
                        case .voiceless: result[target] = [pair.voiceless]
                        }
                    }
                }
            }

            if canCopy {
                if voiced.contains(donor) { return [writes(.voiced)] }
                if voiceless.contains(donor) { return [writes(.voiceless)] }
                if unspecified.contains(donor) { return [writes(.voiced), writes(.voiceless)] }
            }
            return [writes(nil)]
        }

        return donors.reduce(into: Set<EdgeReading>()) { result, donor in
            let candidates = EdgeDonors(donor, possible: possibleDonors)
            let writes = candidates.phones.map(choices)
            if candidates.unknown {
                result.insert(.identity)
                writes.joined().forEach { result.insert(.init(kind: .fixed, alternatives: [$0])) }
            } else {
                // Choose one compatible voice for each alternative, then assemble
                // the entire licensed or conflicting donor set for this reading.
                let readings = writes.reduce(Set([Set<EdgeReading.Writes>()])) { accumulated, alternatives in
                    Set(accumulated.flatMap { earlier in alternatives.map { earlier.union([$0]) } })
                }
                readings.forEach { result.insert(.init(kind: candidates.kind, alternatives: $0)) }
            }
        }
    }
}

private extension PhraseEdge {
    static func edge(syllableIndex: Int, parts: [(Syllable.Constituent, [PhoneRealization])], initial: Bool) -> Self? {
        guard let (part, phones) = parts.first(where: { !$0.1.isEmpty }),
              let index = initial ? phones.indices.first : phones.indices.last else { return nil }
        return Self(constituent: part, phone: phones[index], segmentIndex: index, syllableIndex: syllableIndex)
    }
}

private extension PhoneRealization {
    static func mergedPhones(_ phones: [Phone], conflicting: Bool) -> Self {
        let ordered = Set(phones).sorted { $0.id < $1.id }
        if ordered.count == 1, let first = ordered.first { return .realized(first) }
        if ordered.isEmpty { return .unmapped }
        return conflicting ? .ambiguous(ordered) : .variants(ordered)
    }

    var isLicensed: Bool {
        switch self {
        case .realized, .variants: true
        default: false
        }
    }

    var isConflict: Bool {
        switch self {
        case .ambiguous: true
        default: false
        }
    }

    var needsDonorCompletions: Bool {
        self == .undetermined || self == .unmapped
    }

    var phones: [Phone] {
        switch self {
        case let .ambiguous(phones), let .variants(phones): phones
        case let .realized(phone): [phone]
        case .undetermined, .unmapped: []
        }
    }

    func writing(_ writes: (Phone) -> Set<Phone>) -> Self {
        if case let .realized(phone) = self {
            let changes = writes(phone)
            if changes.count == 1, let first = changes.first { return .realized(first) }
            return changes.isEmpty ? self : .ambiguous(changes.sorted { $0.id < $1.id })
        }
        if phones.isEmpty { return self }
        let mapped = phones.map { phone -> Set<Phone> in
            let changes = writes(phone)
            return changes.isEmpty ? [phone] : changes
        }
        let conflicting: Bool = switch self {
        case .ambiguous: true
        default: mapped.contains { $0.count > 1 }
        }
        return .mergedPhones(mapped.flatMap { $0 }, conflicting: conflicting)
    }
}

private func collectingPhoneEvidence(
    _ targets: [PhoneRealization], left: Set<EdgeReading>?, right: Set<EdgeReading>?, required: Set<Phone>
) -> (summary: PhoneRealization, evidence: [Phone: PhrasePhoneMatchEvidence]) {
    var possible: Set<Phone> = []
    var hasMissing = false
    // Observe concrete writes inside a reading before summarizing its donor and tier alternatives.
    let summary = rewritten(targets, left: left, right: right) { outcome in
        if outcome.needsDonorCompletions { hasMissing = true }
        possible.formUnion(outcome.phones)
    }
    let evidence = required.reduce(into: [Phone: PhrasePhoneMatchEvidence]()) { result, phone in
        let matches = possible.contains(phone)
        result[phone] = .init(hasMissing: hasMissing, mayDiffer: possible.count > (matches ? 1 : 0), mayMatch: matches)
    }
    return (summary, evidence)
}

private func rewritten(
    _ targets: [PhoneRealization], left: Set<EdgeReading>? = nil, right: Set<EdgeReading>? = nil,
    observing: ((PhoneRealization) -> Void)? = nil
) -> PhoneRealization {
    let leftReadings = left ?? [.identity]
    let rightReadings = right ?? [.identity]
    var common: PhoneRealization?
    // Compare complete readings only after aggregating both directions and
    // all licensed or competing phones within each reading.
    _ = targets.lazy.flatMap { target in
        leftReadings.lazy.flatMap { leftReading in
            rightReadings.lazy.map { rightReading in
                leftReading.evaluate { leftWrites in
                    rightReading.evaluate { rightWrites in
                        let output = target.writing { phone in
                            let leftOutputs = leftWrites[phone, default: []]
                            let rightOutputs = rightWrites[phone, default: []]
                            if left == nil { return rightOutputs }
                            if right == nil { return leftOutputs }
                            let leftChanges = leftOutputs == [phone] ? [] : leftOutputs
                            let rightChanges = rightOutputs == [phone] ? [] : rightOutputs
                            return leftChanges.union(rightChanges)
                        }
                        observing?(output)
                        return output
                    }
                }
            }
        }
    }.first { result in
        common = common.map { .shared([$0, result]) } ?? result
        return common == .undetermined && observing == nil
    }
    return common ?? .undetermined
}
