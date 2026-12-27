public extension Phonology {
    /// Realizes the form's phones, including its lexical exceptions, without projecting prosody.
    func realize(form: PhonologicalForm) throws -> [SyllableRealization] {
        let word = try alignedRealization(phonologicalWord: form.syllables, form: form, includingProsody: false)
        return openRightPhones(word.trace.syllables, completions: word.finalCompletions)
    }

    /// Includes lexical phone exceptions and projects the form's stress and tones onto their surface bearers.
    func trace(form: PhonologicalForm) throws -> WordRealizationTrace {
        try openRightTrace(alignedRealization(phonologicalWord: form.syllables, form: form))
    }

    /// Includes the input word's feature changes. Its following phrase context is unknown.
    func trace(phonologicalWord syllables: PhonologicalWord) throws -> WordRealizationTrace {
        try openRightTrace(wordLocalTrace(phonologicalWord: syllables))
    }
}

extension Phonology {
    func alignedRealization(
        phonologicalWord word: PhonologicalWord, form: PhonologicalForm? = nil, includingProsody: Bool = true,
        grammaticalPhones: [Int: PhoneRealization] = [:], retainingFinalPhoneCompletions: Bool = false
    ) throws -> EvaluatedWord {
        try form?.validate(in: self)
        let derivation = try sequenceDerivation(for: word)
        let processWord = ProcessWord(phonology: self, segments: derivation.inputSegments, syllables: word)
        let prosody: AlignedProsody?
        if includingProsody {
            prosody = try sequenceProsody(for: word, syllableTones: form?.syllableTones ?? [:],
                                          moraTones: form?.moraTones ?? [:], derivation: derivation)
        } else {
            try processWord.validateExplicitMoras(in: derivation)
            prosody = nil
        }
        return try processWord.evaluate(derivation: derivation, prosody: prosody, phoneExceptions: form?.phoneExceptions ?? [:],
                                        grammaticalPhones: grammaticalPhones, retainingFinalPhoneCompletions: retainingFinalPhoneCompletions)
    }

    func wordLocalTrace(phonologicalWord syllables: PhonologicalWord) throws -> EvaluatedWord {
        if !sequenceRules.isEmpty { return try alignedRealization(phonologicalWord: syllables) }
        if syllables.isEmpty { throw EmptyPhonologicalWordError() }
        let segments = try resolveSegments(in: syllables)
        return try ProcessWord(phonology: self, segments: segments, syllables: syllables).evaluate()
    }
}

private struct ProcessWord {
    struct Occurrence {
        let onset: Range<Int>
        let position: SegmentPosition
        let syllable: Range<Int>
        let syllableIndex: Int
    }

    struct Stage {
        let input: ProcessStage.Input
        let rules: [Phoneme.ID: [AllophonicRule.FeatureChange]]
    }

    let occurrences: [Occurrence]
    let phonology: Phonology
    let segments: [Phoneme]
    let stages: [Stage]
    let stressLevels: [[AllophonicRule.StressLevel]]
    let syllables: PhonologicalWord

    init(phonology: Phonology, segments: [Phoneme], syllables: PhonologicalWord) {
        self.phonology = phonology
        self.segments = segments
        self.syllables = syllables
        let rulesByStage = Dictionary(grouping: phonology.surfaceProfiles.flatMap { id, profile in
            profile.rules.map { (id: id, rule: $0) }
        }, by: { $0.rule.stageID })
        stages = ([nil] + phonology.processStages.map(Optional.some)).compactMap { stage in
            guard let entries = rulesByStage[stage?.id] else { return nil }
            let rules = Dictionary(grouping: entries, by: \.id)
            return Stage(input: stage?.input ?? .underlying, rules: rules.mapValues {
                $0.map(\.rule).sorted { $0.precedesForEncoding($1) }
            })
        }
        var start = 0
        occurrences = syllables.enumerated().flatMap { syllableIndex, syllable in
            let onset = start..<start + syllable.onset.count
            let nucleus = onset.upperBound..<onset.upperBound + syllable.nucleus.count
            let coda = nucleus.upperBound..<nucleus.upperBound + syllable.coda.count
            let span = start..<coda.upperBound
            start = span.upperBound
            return span.map { index in
                let part: Syllable.Constituent = onset.contains(index) ? .onset : nucleus.contains(index) ? .nucleus : .coda
                func domain(at adjacent: Int) -> AllophonicRule.Neighbour.Domain {
                    if part == .onset && onset.contains(adjacent) { return .sameOnset }
                    return span.contains(adjacent) ? .sameSyllable : .samePhonologicalWord
                }
                return Occurrence(
                    onset: onset, position: SegmentPosition(
                        constituent: part, nextDomain: domain(at: index + 1), previousDomain: domain(at: index - 1)
                    ), syllable: span, syllableIndex: syllableIndex
                )
            }
        }
        stressLevels = syllables.map { syllable in
            switch syllable.stress {
            case .primary: return [.primary]
            case .secondary: return [.secondary]
            case .unstressed: return [.unstressed]
            case .unannotated:
                let ids = Set(syllable.onset + syllable.nucleus + syllable.coda)
                let conditions = Set(ids.compactMap { phonology.surfaceProfiles[$0] }.flatMap { $0.rules.flatMap(\.conditions) })
                return conditions.representativeStressLevels
            }
        }
    }

    func evaluate(
        derivation: SequenceDerivation? = nil, prosody: AlignedProsody? = nil,
        phoneExceptions: [Int: PhonologicalForm.PhoneException] = [:], grammaticalPhones: [Int: PhoneRealization] = [:],
        retainingFinalPhoneCompletions: Bool = false
    ) throws -> EvaluatedWord {
        let retained = derivation.map { plan in
            Set(plan.outputs.compactMap { output -> Int? in
                switch output.material {
                case let .input(index): index
                case .phone: nil
                }
            })
        }
        // An inserted exact phone needs no word-local alternatives, even if it has input sources.
        func retainedInput(_ material: SequenceDerivation.Material?) -> Int? {
            switch material {
            case let .input(index): index
            case .phone, nil: nil
            }
        }
        let first = derivation == nil ? segments.indices.first : retainedInput(derivation?.outputs.first?.material)
        let last = derivation == nil ? segments.indices.last : retainedInput(derivation?.outputs.last?.material)
        let hasPhraseRules = phonology.phrasePhonology?.hasPhoneRules == true
        var completions: [Int: [PhoneRealization]] = [:]
        let evaluation = StageEvaluation(word: self)
        var guaranteed: Set<WordRealizationTrace.Change> = []
        var possible: Set<WordRealizationTrace.Change> = []
        let phones = try segments.indices.map { index -> PhoneRealization in
            let id = segments[index].id
            let needsInitial = hasPhraseRules && index == first
            let needsFinal = (hasPhraseRules || retainingFinalPhoneCompletions) && index == last
            let retainCompletions = needsInitial || needsFinal
            // Both choices supply final transcription only. An explicit lexical phone wins.
            let phoneOverride = phoneExceptions[index].map { PhoneRealization.realized($0.phone) } ?? grammaticalPhones[index]
            guard let profile = phonology.surfaceProfiles[id] else {
                if let phoneOverride { return phoneOverride }
                guard let fixed = phonology.allophonicRules[id] else { return .unmapped }
                let occurrence = occurrences[index]
                let context = RealizationContext(
                    classes: phonology.phonemeClasses, constituent: occurrence.position.constituent, contexts: nil, index: index,
                    inventory: phonology.phonemes, onset: occurrence.onset, segments: segments,
                    stress: syllables[occurrence.syllableIndex].stress, syllable: occurrence.syllable, wordEdgesKnown: true
                )
                if retainCompletions && context.stress == .unannotated {
                    let outcomes = context.completions(of: fixed)
                    if outcomes.count > 1 { completions[index] = outcomes }
                    if hasPhraseRules { return PhoneRealization.shared(outcomes) }
                }
                return context.realize(fixed)
            }
            var summary = StressOutcomes(completions: retainCompletions ? [] : nil)
            try evaluation.visitOutcomes(at: index, profile: profile, transcribe: retained?.contains(index) ?? true,
                                         phoneOverride: phoneOverride, summary: &summary)
            guaranteed.formUnion(summary.commonChanges)
            possible.formUnion(summary.allChanges.subtracting(summary.commonChanges))
            if let outcomes = summary.completions, outcomes.count > 1 { completions[index] = outcomes }
            return try summary.realization()
        }
        if let derivation {
            let surface = derivation.realizedSyllables(using: phones)
            let trace = WordRealizationTrace(syllables: surface, guaranteedChanges: guaranteed, possibleChanges: possible,
                                             alignment: SequenceAlignment(derivation: derivation, inputCount: segments.count), prosody: prosody)
            let applied: [Int: [Int]] = grammaticalPhones.isEmpty ? [:] : derivation.outputs.enumerated().reduce(into: [:]) { outputs, row in
                guard case let .input(index) = row.element.material, phoneExceptions[index] == nil,
                      let selected = grammaticalPhones[index], phones[index] == selected else { return }
                outputs[index, default: []].append(row.offset)
            }
            return EvaluatedWord(finalCompletions: last.flatMap { completions[$0] }, grammaticalOutputs: applied,
                                 initialCompletions: first.flatMap { completions[$0] }, trace: trace)
        }
        var start = 0
        let realized = syllables.map { syllable in
            let onsetEnd = start + syllable.onset.count
            let nucleusEnd = onsetEnd + syllable.nucleus.count
            let end = nucleusEnd + syllable.coda.count
            defer { start = end }
            return SyllableRealization(coda: Array(phones[nucleusEnd..<end]), nucleus: Array(phones[onsetEnd..<nucleusEnd]),
                                       onset: Array(phones[start..<onsetEnd]))
        }
        return EvaluatedWord(finalCompletions: last.flatMap { completions[$0] }, initialCompletions: first.flatMap { completions[$0] },
                          trace: WordRealizationTrace(syllables: realized, guaranteedChanges: guaranteed, possibleChanges: possible))
    }

    /// Explicit origins index a single input segment's moras, independently of earlier bearers in its syllable.
    func validateExplicitMoras(in derivation: SequenceDerivation) throws {
        try derivation.outputs.enumerated().forEach { outputIndex, output in
            guard case let .specified(origins) = output.moraPlan else { return }
            try origins.forEach { origin in
                guard case let .input(segment, mora) = origin else { return }
                let inputIndex = output.matchStart + segment
                if try mora >= localMoraCount(at: inputIndex) {
                    throw SequenceMoraReferenceError(inputIndex: inputIndex, moraIndex: mora, outputIndex: outputIndex)
                }
            }
        }
    }

    private func localMoraCount(at index: Int) throws -> Int {
        guard let analysis = phonology.moraicAnalysis else { throw ProsodyError.missingMoraicAnalysis }
        let occurrence = occurrences[index]
        if occurrence.position.constituent == .onset { return 0 }
        return try analysis.contribution(in: syllables[occurrence.syllableIndex], at: occurrence.syllableIndex,
                                         rimeOffset: index - occurrence.onset.upperBound).count
    }
}

/// A stage reads a fixed snapshot. Memoizing (stage, occurrence) lets independent targets share that evidence.
/// Missing stress branches only when a target or one of its dependencies actually examines it.
private final class StageEvaluation {
    struct Address: Hashable {
        let feature: SurfaceFeature?
        let index: Int
        let stage: Int
    }

    struct MissingStress: Error {
        let syllable: Int
    }

    enum SearchStep {
        case advance, select, stop
    }

    struct State {
        var changes: Set<WordRealizationTrace.Change>
        var segment: Result<SurfaceSegment, SurfaceRealizationError>
    }

    let stresses: [Int: AllophonicRule.StressLevel]
    let word: ProcessWord
    var cache: [Address: State] = [:]

    init(word: ProcessWord, stresses: [Int: AllophonicRule.StressLevel] = [:]) {
        self.stresses = stresses
        self.word = word
    }

    func adjacentIndex(_ selector: AllophonicRule.Neighbour, at index: Int) -> Int? {
        let adjacent = selector.direction == .previous ? index - 1 : index + 1
        return domain(selector.domain, at: index).contains(adjacent) ? adjacent : nil
    }

    func assignment(for rule: AllophonicRule.FeatureChange, at index: Int, reading source: Int) throws
        -> (value: SurfaceFeatureValue, change: WordRealizationTrace.Change)? {
        let occurrence = word.occurrences[index]
        let previous = index > 0 ? word.segments[index - 1] : nil
        let next = index + 1 < word.segments.count ? word.segments[index + 1] : nil
        let classes = word.phonology.phonemeClasses
        let structural = rule.conditions.filter { condition in
            switch condition {
            case .neighbour, .inStressedSyllable, .stress: false
            default: true
            }
        }
        if !occurrence.position.matches(structural, previous: previous, next: next, stress: .unstressed, classes: classes) { return nil }
        var evidence = MatchEvidence()
        let conditionsMatch = try rule.conditions.sortedForEncoding.allSatisfy { condition in
            try evidence.evaluate(assuming: true) {
                switch condition {
                case let .neighbour(selector, test):
                    guard let adjacent = adjacentIndex(selector, at: index) else { return false }
                    return try matches(test, at: adjacent, reading: source)
                case .inStressedSyllable, .stress:
                    let levels = word.stressLevels[occurrence.syllableIndex]
                    guard let stress = stresses[occurrence.syllableIndex] ?? (levels.count == 1 ? levels.first : nil) else {
                        throw MissingStress(syllable: occurrence.syllableIndex)
                    }
                    return occurrence.position.matches([condition], previous: previous, next: next, stress: stress, classes: classes)
                default: return true
                }
            }
        }
        if !conditionsMatch { return nil }
        var trigger: Int?
        if let search = rule.trigger {
            let found = try evidence.evaluate(assuming: true) {
                trigger = try findTrigger(search, at: index, reading: source)
                return trigger != nil
            }
            if !found { return nil }
        }
        try evidence.requireDecision()
        let donor: Int?
        let value: SurfaceFeatureValue
        switch rule.operation {
        case let .set(assignment):
            donor = nil
            value = assignment
        case let .copy(feature, selector):
            guard let adjacent = adjacentIndex(selector, at: index) else {
                throw SurfaceRealizationError.Reason.missingDonor(feature: feature, selector: selector)
            }
            donor = adjacent
            value = try copiedValue(feature, at: adjacent, reading: source)
        case let .copyFromTrigger(feature):
            guard let trigger else { return nil }
            donor = trigger
            value = try copiedValue(feature, at: trigger, reading: source)
        }
        return (value, WordRealizationTrace.Change(rule: rule, targetIndex: index, triggerIndex: trigger, donorIndex: donor))
    }

    func copiedValue(_ feature: SurfaceFeature, at index: Int, reading source: Int) throws -> SurfaceFeatureValue {
        try state(at: index, after: source, observing: feature).segment.get().copiedValue(for: feature, from: word.segments[index].id)
    }

    func domain(_ requested: AllophonicRule.Neighbour.Domain, at index: Int) -> Range<Int> {
        let occurrence = word.occurrences[index]
        switch requested {
        case .sameOnset: return occurrence.position.constituent == .onset ? occurrence.onset : index..<index
        case .samePhonologicalWord: return word.segments.indices
        case .sameSyllable: return occurrence.syllable
        }
    }

    func findTrigger(_ search: SegmentSearch, at index: Int, reading source: Int) throws -> Int? {
        let span = domain(search.domain, at: index)
        let step = search.direction == .next ? 1 : -1
        let boundary = search.direction == .next ? span.upperBound : span.lowerBound - 1
        let blockers = search.blockers.sorted { $0.sortKey < $1.sortKey }
        let transparent = search.transparent.sorted { $0.sortKey < $1.sortKey }
        var selected: Int?
        _ = try stride(from: index + step, to: boundary, by: step).first { candidate in
            let step = try resolvingSearchStep { evaluation in
                if try evaluation.matchesAny(blockers, at: candidate, reading: source) { return .stop }
                if try evaluation.matches(search.eligible, at: candidate, reading: source) { return .select }
                return try evaluation.matchesAny(transparent, at: candidate, reading: source) ? .advance : .stop
            }
            switch step {
            case .advance: return false
            case .select: selected = candidate
            case .stop: break
            }
            return true
        }
        return selected
    }

    func matches(_ test: Phoneme.Match, at index: Int, reading source: Int) throws -> Bool {
        let underlying = word.segments[index]
        func matchesPredicate(_ predicate: Phoneme.Test) throws -> Bool {
            guard let feature = predicate.changeableFeature else { return predicate.matches(underlying) }
            let surface = try state(at: index, after: source, observing: feature).segment.get()
            return predicate.matches(surface.phoneme(id: underlying.id))
        }

        switch test {
        case let .id(id): return underlying.id == id
        case let .feature(predicate): return try matchesPredicate(predicate)
        case let .memberOf(id):
            guard let definition = word.phonology.phonemeClasses[id] else { return false }
            let fixed = definition.predicates.filter { $0.changeableFeature == nil }
            if !fixed.allSatisfy({ $0.matches(underlying) }) { return false }
            var evidence = MatchEvidence()
            let variable = definition.predicates.filter { $0.changeableFeature != nil }.sorted { $0.sortKey < $1.sortKey }
            let match = try variable.allSatisfy { predicate in
                try evidence.evaluate(assuming: true) { try matchesPredicate(predicate) }
            }
            if match { try evidence.requireDecision() }
            return match
        }
    }

    /// One matching alternative suffices even if another alternative has uncertain or unavailable evidence.
    func matchesAny(_ alternatives: [Phoneme.Match], at index: Int, reading source: Int) throws -> Bool {
        var evidence = MatchEvidence()
        let match = try alternatives.contains { alternative in
            try evidence.evaluate(assuming: false) { try matches(alternative, at: index, reading: source) }
        }
        if !match { try evidence.requireDecision() }
        return match
    }

    /// Discharge a stress dependency at this occurrence if every assignment takes the same search step.
    /// A different decision is resolved by the caller with the stress assignment shared across the word.
    func resolvingSearchStep(_ decide: (StageEvaluation) throws -> SearchStep) throws -> SearchStep {
        do {
            return try decide(self)
        } catch let missing as MissingStress {
            func decision(with level: AllophonicRule.StressLevel) throws -> Result<SearchStep, SurfaceRealizationError> {
                let branch = withStress(level, at: missing.syllable)
                do {
                    return .success(try branch.resolvingSearchStep(decide))
                } catch let failure as SurfaceRealizationError {
                    return .failure(failure)
                }
            }
            let levels = word.stressLevels[missing.syllable]
            let first = try decision(with: levels[0])
            guard try levels.dropFirst().allSatisfy({ try decision(with: $0) == first }) else { throw missing }
            return try first.get()
        }
    }

    /// Reading one feature in an earlier snapshot is independent of writes to the other features.
    func state(at index: Int, after stage: Int, observing feature: SurfaceFeature? = nil) throws -> State {
        let target = word.segments[index]
        let underlying = State(changes: [], segment: .success(SurfaceSegment(target)))
        guard stage >= 0, let profile = word.phonology.surfaceProfiles[target.id] else { return underlying }
        if let feature, !profile.features.contains(feature) { return underlying }

        let address = Address(feature: feature, index: index, stage: stage)
        if let result = cache[address] { return result }
        var result = try state(at: index, after: stage - 1, observing: feature)
        if let targetRules = word.stages[stage].rules[target.id] {
            let rules = targetRules.filter { feature == nil || $0.operation.feature == feature }
            do {
                var surface = try result.segment.get()
                let source = word.stages[stage].input == .underlying ? -1 : stage - 1
                let writes = try rules.compactMap { try assignment(for: $0, at: index, reading: source) }
                try surface.apply(Set(writes.map(\.value)), to: target.id)
                result.changes.formUnion(writes.map(\.change))
                result.segment = .success(surface)
            } catch let reason as SurfaceRealizationError.Reason {
                result.segment = .failure(SurfaceRealizationError(target: target.id, index: index, reason: reason))
            } catch let error as SurfaceRealizationError {
                result.segment = .failure(error)
            }
        }
        cache[address] = result
        return result
    }

    func visitOutcomes(at index: Int, profile: SurfaceProfile, transcribe: Bool, phoneOverride: PhoneRealization?,
                       summary: inout StressOutcomes) throws {
        do {
            let state = try state(at: index, after: word.stages.count - 1)
            let phone = state.segment.flatMap { segment in
                Result { () throws(SurfaceRealizationError.Reason) -> PhoneRealization in
                    guard transcribe else { return .unmapped }
                    if let phoneOverride { return phoneOverride }
                    return .realized(try segment.transcribe(using: profile))
                }
                    .mapError { SurfaceRealizationError(target: word.segments[index].id, index: index, reason: $0) }
            }
            summary.record(phone, changes: state.changes)
        } catch let missing as MissingStress {
            try word.stressLevels[missing.syllable].forEach { level in
                try withStress(level, at: missing.syllable).visitOutcomes(at: index, profile: profile, transcribe: transcribe,
                                                                         phoneOverride: phoneOverride, summary: &summary)
            }
        }
    }

    func withStress(_ level: AllophonicRule.StressLevel, at syllable: Int) -> StageEvaluation {
        var assignment = stresses
        assignment[syllable] = level
        return StageEvaluation(word: word, stresses: assignment)
    }
}

/// A false conjunct or a true alternative decides the match even when another read fails.
/// Defer the unknown inputs until all opportunities to decide the match have been tried.
private struct MatchEvidence {
    var failure: SurfaceRealizationError?
    var missing: StageEvaluation.MissingStress?

    mutating func evaluate(assuming value: Bool, _ predicate: () throws -> Bool) throws -> Bool {
        do {
            return try predicate()
        } catch let unknown as StageEvaluation.MissingStress {
            if missing == nil { missing = unknown }
        } catch let error as SurfaceRealizationError {
            if failure == nil { failure = error }
        }
        return value
    }

    func requireDecision() throws {
        if let missing { throw missing }
        if let failure { throw failure }
    }
}

private struct StressOutcomes {
    var allChanges: Set<WordRealizationTrace.Change> = []
    var commonChanges: Set<WordRealizationTrace.Change> = []
    var completions: [PhoneRealization]?
    var first: Result<PhoneRealization, SurfaceRealizationError>?
    var outcomesAgree = true

    func realization() throws -> PhoneRealization {
        guard outcomesAgree, let first else { return .undetermined }
        return try first.get()
    }

    mutating func record(_ phone: Result<PhoneRealization, SurfaceRealizationError>, changes: Set<WordRealizationTrace.Change>) {
        if completions != nil {
            let outcome: PhoneRealization = switch phone {
            case let .success(value): value
            case .failure: .undetermined
            }
            if completions?.contains(outcome) == false { completions?.append(outcome) }
        }
        if let first {
            commonChanges.formIntersection(changes)
            if first != phone { outcomesAgree = false }
        } else {
            self.first = phone
            commonChanges = changes
        }
        allChanges.formUnion(changes)
    }
}

extension Phoneme.Test {
    /// Only these predicates read a feature that an authored change can write.
    var changeableFeature: SurfaceFeature? {
        switch self {
        case .consonant(.primaryPlace): .primaryPlaces
        case .nasality: .nasality
        case .quantity: .quantity
        case .consonant, .isConsonant, .isVowel, .phonation, .vowel: nil
        }
    }
}
