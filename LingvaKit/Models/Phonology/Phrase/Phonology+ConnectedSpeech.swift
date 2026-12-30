extension Phonology {
    /// Structural rules read the surface phones after the shape-preserving phrase pass.
    /// Every rule reads the same snapshot, and a failed reading applies none of the edits.
    func connectedSpeech(
        _ words: [[SyllableRealization]], in phrase: PhonologicalPhrase, index: ConnectedSpeechRuleIndex,
        evidence: [Int: [Phone: PhrasePhoneMatchEvidence]]
    ) throws -> (syllables: [[SyllableRealization]], alignment: ConnectedSpeechAlignment?) {
        let plans = try ConnectedSpeechPlan.prepare(index, for: words, phrase: phrase, evidence: evidence)
        if plans.isEmpty { return (words, nil) }
        let surface = ConnectedSpeechPlan.apply(plans, to: words)
        return (surface.syllables, surface.alignment)
    }

    var needsConnectedSpeechPhoneEvidence: Bool {
        phrasePhonology?.connectedSpeechRules.contains { $0.edit.guardPhone != nil } == true
    }
}

struct ConnectedSpeechRuleIndex {
    private let byFollowing: [PhonologicalForm.ID: [Int]]
    private let byPreceding: [PhonologicalForm.ID: [Int]]
    private let common: [Int]
    private let followingOnly: [Int]
    private let hasExactGuards: Bool
    private let rules: [ConnectedSpeechRule]

    init(_ rules: [ConnectedSpeechRule]) {
        var byFollowing: [PhonologicalForm.ID: [Int]] = [:]
        var byPreceding: [PhonologicalForm.ID: [Int]] = [:]
        var common: [Int] = []
        var followingOnly: [Int] = []
        rules.enumerated().forEach { index, rule in
            switch (rule.preceding, rule.following) {
            case let (.only(ids), _): ids.forEach { byPreceding[$0, default: []].append(index) }
            case let (_, .only(ids)):
                ids.forEach { byFollowing[$0, default: []].append(index) }
                followingOnly.append(index)
            default: common.append(index)
            }
        }
        self.byFollowing = byFollowing
        self.byPreceding = byPreceding
        self.common = common
        self.followingOnly = followingOnly
        self.hasExactGuards = rules.contains { $0.edit.guardPhone != nil }
        self.rules = rules
    }

    func candidates(at boundary: Int, in phrase: PhonologicalPhrase, after left: SyllableRealization) -> [ConnectedSpeechRule] {
        candidates(preceding: phrase.forms[boundary - 1], following: phrase.forms[boundary]).filter { rule in
            rule.edit.fits(left) && rule.level.flatMap { phrase.allowsJuncture(boundary, in: $0) } != false
        }
    }

    func openRules(after left: SyllableRealization, preceding: PhonologicalForm.ID) -> [ConnectedSpeechRule] {
        candidates(preceding: preceding, following: nil).filter { rule in
            switch rule.edit {
            case .insertOnset: false
            case .elideNucleus, .moveCoda: rule.edit.fits(left)
            }
        }
    }

    func phonesToCheck(in words: [EvaluatedWord], phrase: PhonologicalPhrase) -> [Int: Set<Phone>] {
        if !hasExactGuards { return [:] }
        return (1..<words.count).reduce(into: [:]) { checks, boundary in
            guard phrase.boundaries[boundary - 1] == .word,
                  let left = words[boundary - 1].trace.syllables.last,
                  words[boundary].trace.syllables.first?.onset.isEmpty == true else { return }
            let guards = Set(candidates(at: boundary, in: phrase, after: left).compactMap { $0.edit.guardPhone })
            if !guards.isEmpty { checks[boundary - 1] = guards }
        }
    }
}

private struct ConnectedSpeechPlan {
    private enum Match: Equatable {
        case ambiguous, impossible, known, unresolved
    }

    private let boundary: Int
    private let receivesOnset: Bool
    private let rule: ConnectedSpeechRule

    static func apply(
        _ plans: [Self], to words: [[SyllableRealization]]
    ) -> (syllables: [[SyllableRealization]], alignment: ConnectedSpeechAlignment) {
        let preceding = Dictionary(uniqueKeysWithValues: plans.map { ($0.boundary - 1, $0) })
        let following = Dictionary(uniqueKeysWithValues: plans.map { ($0.boundary, $0) })
        let output = words.enumerated().map { word, syllables -> (
            syllables: [SyllableRealization], origins: [ConnectedSpeechAlignment.Origin], sources: [Int]
        ) in
            let incoming = following[word].map { $0.incoming(from: words[word - 1]) }
            let outgoing = preceding[word]?.rule.edit
            var segment = 0
            return syllables.enumerated().reduce(into: (syllables: [], origins: [], sources: [])) { output, entry in
                let (index, syllable) = entry
                let start = segment
                segment += syllable.onset.count + syllable.nucleus.count + syllable.coda.count
                var coda = syllable.coda
                var end = segment
                if index == syllables.count - 1 {
                    switch outgoing {
                    case .elideNucleus: return
                    case .moveCoda:
                        coda.removeLast()
                        end -= 1
                    case .insertOnset, nil: break
                    }
                }
                let onset = index == 0 ? incoming?.phones ?? syllable.onset : syllable.onset
                if index == 0, let incoming { output.origins.append(contentsOf: incoming.origins) }
                output.origins.append(contentsOf: (start..<end).map { .wordOutput(.init(word: word, segment: $0)) })
                output.syllables.append(.init(coda: coda, nucleus: syllable.nucleus, onset: onset))
                output.sources.append(index)
            }
        }
        let applications = plans.map { ConnectedSpeechAlignment.Application(boundary: $0.boundary, ruleID: $0.rule.id) }
        return (output.map(\.syllables), .init(applications: applications, origins: output.map(\.origins), syllableSources: output.map(\.sources)))
    }

    static func prepare(
        _ index: ConnectedSpeechRuleIndex, for words: [[SyllableRealization]], phrase: PhonologicalPhrase,
        evidence: [Int: [Phone: PhrasePhoneMatchEvidence]]
    ) throws -> [Self] {
        let plans = try (1..<words.count).compactMap { boundary -> Self? in
            guard phrase.boundaries[boundary - 1] == .word,
                  let left = words[boundary - 1].last, let right = words[boundary].first, right.onset.isEmpty else { return nil }
            let candidates = index.candidates(at: boundary, in: phrase, after: left).compactMap { rule -> (rule: ConnectedSpeechRule, matches: Match)? in
                let missingTier = rule.level.map { phrase.allowsJuncture(boundary, in: $0) == nil } == true
                let match = rule.edit.guardPhone.map { Self.match(from: evidence[boundary - 1]?[$0]) } ?? .known
                switch match {
                case .impossible: return nil
                case .known where missingTier: return (rule, .ambiguous)
                case let evidence: return (rule, evidence)
                }
            }
            let known = candidates.compactMap { $0.matches == .known ? $0.rule : nil }
            if known.count > 1 { throw ConnectedSpeechError.conflicting(boundary: boundary, ruleIDs: known.map(\.id)) }
            if let uncertain = candidates.first(where: { $0.matches != .known }) {
                switch uncertain.matches {
                case .ambiguous: throw ConnectedSpeechError.ambiguous(boundary: boundary, ruleID: uncertain.rule.id)
                case .unresolved: throw ConnectedSpeechError.unresolved(boundary: boundary, ruleID: uncertain.rule.id)
                case .impossible, .known: break
                }
            }
            return known.first.map { rule in
                let receivesOnset: Bool = switch rule.edit {
                case .elideNucleus: !left.onset.isEmpty
                case .insertOnset, .moveCoda: true
                }
                return .init(boundary: boundary, receivesOnset: receivesOnset, rule: rule)
            }
        }
        try zip(plans, plans.dropFirst()).forEach { before, after in
            guard after.boundary == before.boundary + 1, before.receivesOnset,
                  words[before.boundary].count == 1 else { return }
            switch after.rule.edit {
            case .elideNucleus:
                throw ConnectedSpeechError.conflicting(boundary: before.boundary, ruleIDs: [before.rule.id, after.rule.id])
            case .insertOnset, .moveCoda: break
            }
        }
        return plans
    }

    private static func match(from evidence: PhrasePhoneMatchEvidence?) -> Match {
        guard let evidence else { return .unresolved }
        if evidence.mayMatch && evidence.mayDiffer { return .ambiguous }
        if evidence.hasMissing { return .unresolved }
        return evidence.mayMatch ? .known : .impossible
    }

    private func incoming(from source: [SyllableRealization]) -> (phones: [PhoneRealization], origins: [ConnectedSpeechAlignment.Origin]) {
        // Selection has already established that this word and the relevant constituent exist.
        let final = source[source.count - 1]
        let total = source.reduce(0) { $0 + $1.onset.count + $1.nucleus.count + $1.coda.count }
        switch rule.edit {
        case let .insertOnset(phone):
            return ([.realized(phone)], [.inserted(ruleID: rule.id, afterWord: boundary - 1)])
        case .elideNucleus:
            let start = total - final.nucleus.count - final.onset.count
            return (final.onset, final.onset.indices.map { .wordOutput(.init(word: boundary - 1, segment: start + $0)) })
        case .moveCoda:
            return (Array(final.coda.suffix(1)), [.wordOutput(.init(word: boundary - 1, segment: total - 1))])
        }
    }
}

extension ConnectedSpeechRule.Edit {
    var guardPhone: Phone? {
        switch self {
        case let .elideNucleus(phone): phone
        case let .moveCoda(phone): phone
        case .insertOnset: nil
        }
    }
}

private extension ConnectedSpeechRuleIndex {
    func candidates(preceding: PhonologicalForm.ID, following: PhonologicalForm.ID?) -> [ConnectedSpeechRule] {
        let precedingMatches = byPreceding[preceding, default: []]
        let followingMatches = following.map { byFollowing[$0, default: []] } ?? followingOnly
        return merged(merged(precedingMatches, followingMatches), common).compactMap { index in
            let rule = rules[index]
            guard rule.preceding.contains(preceding), following.map(rule.following.contains) != false else { return nil }
            return rule
        }
    }

    func merged(_ first: [Int], _ second: [Int]) -> [Int] {
        if first.isEmpty { return second }
        if second.isEmpty { return first }
        var left = 0
        var right = 0
        return (0..<(first.count + second.count)).map { _ in
            if right == second.count || (left < first.count && first[left] < second[right]) {
                defer { left += 1 }
                return first[left]
            }
            defer { right += 1 }
            return second[right]
        }
    }
}

private extension ConnectedSpeechRule.Edit {
    func fits(_ syllable: SyllableRealization) -> Bool {
        switch self {
        case .elideNucleus: syllable.coda.isEmpty && syllable.nucleus.count == 1
        case .insertOnset: true
        case .moveCoda: !syllable.coda.isEmpty
        }
    }
}
