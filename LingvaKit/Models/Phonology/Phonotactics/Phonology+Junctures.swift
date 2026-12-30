extension Phonology {
    func firstJunctureViolation(in word: PhonologicalWord, edgesKnown: Bool) -> PhonotacticError? {
        if forbiddenJunctures.isEmpty { return nil }
        func violation(
            _ kind: ForbiddenJuncture.Kind, from left: [Phoneme.ID], to right: [Phoneme.ID],
            leftIndex: Int, rightIndex: Int, leftPart: Syllable.Constituent, rightPart: Syllable.Constituent
        ) -> PhonotacticError? {
            guard let last = left.last, let first = right.first, let lhs = phonemes[last], let rhs = phonemes[first],
                  let index = forbiddenJunctureIndex(kind, left: lhs, right: rhs, initial: edgesKnown && leftIndex == 0,
                                                     final: edgesKnown && rightIndex == word.count - 1) else { return nil }
            let location = PhonotacticError.Location(syllableIndex: leftIndex, constituent: leftPart, position: left.count - 1)
            return PhonotacticError(syllableIndex: rightIndex, constituent: rightPart, position: 0,
                                    reason: .forbiddenJuncture(declarationIndex: index, left: location))
        }
        return word.indices.lazy.compactMap { index -> PhonotacticError? in
            let syllable = word[index]
            if index > 0, let contact = violation(.codaOnset, from: word[index - 1].coda, to: syllable.onset,
                                                  leftIndex: index - 1, rightIndex: index, leftPart: .coda, rightPart: .onset) {
                return contact
            }
            return violation(.onsetNucleus, from: syllable.onset, to: syllable.nucleus,
                             leftIndex: index, rightIndex: index, leftPart: .onset, rightPart: .nucleus)
                ?? violation(.nucleusCoda, from: syllable.nucleus, to: syllable.coda,
                             leftIndex: index, rightIndex: index, leftPart: .nucleus, rightPart: .coda)
        }.first
    }

    func forbids(_ kind: ForbiddenJuncture.Kind, left: Phoneme, right: Phoneme, initial: Bool, final: Bool) -> Bool {
        forbiddenJunctureIndex(kind, left: left, right: right, initial: initial, final: final) != nil
    }

    /// Members that fit exactly the same slots and forbidden pairs are interchangeable
    /// on a path. Expand their identities again before evaluating any allophonic condition.
    func licensedMargins(for fragment: Syllable) -> [LicensedSyllableContexts.Margins] {
        let matches = Set(syllablePatterns.values.joined().joined())
            .union(forbiddenJunctures.flatMap { [$0.left, $0.right] })
            .union(hardWordRules.flatMap { [$0.left, $0.right] })
        let exactIDs = Set(fragment.onset + fragment.nucleus + fragment.coda).union(matches.compactMap { match -> Phoneme.ID? in
            switch match {
            case let .id(id): id
            case .feature, .memberOf: nil
            }
        })
        let predicates = matches.filter { match in
            switch match {
            case .id: false
            case .feature, .memberOf: true
            }
        }
        let groups = Dictionary(grouping: phonemes.values) { phoneme -> Set<Phoneme.Match> in
            if exactIDs.contains(phoneme.id) { return [.id(phoneme.id)] }
            return predicates.filter { $0.matches(phoneme, classes: phonemeClasses) }
        }
        let members = Dictionary(uniqueKeysWithValues: groups.values.compactMap { group in
            group.first.map { ($0, group) }
        })
        func expand(_ side: LicensedSyllableContexts.Neighbours) -> LicensedSyllableContexts.Neighbours {
            let phonemes = side.phonemes.reduce(into: Set<Phoneme>()) { result, representative in
                if let group = members[representative] { result.formUnion(group) }
            }
            return .init(domain: side.domain, phonemes: phonemes, wordEdge: side.wordEdge)
        }
        let graph = LicensedJunctureContexts(self, inventory: Array(members.keys))
        return graph.margins(for: fragment).map { .init(next: expand($0.next), previous: expand($0.previous)) }
    }

    func validate(fragment: Syllable) throws {
        if let error = fragment.firstUnknownPhoneme(in: self, syllableIndex: 0)
            ?? fragment.firstPatternViolation(in: self, syllableIndex: 0)
            ?? firstJunctureViolation(in: [fragment], edgesKnown: false) {
            throw error
        }
        try validateNonlocalWord([fragment])
        // A legal one-syllable word already witnesses a position for this fragment.
        if firstJunctureViolation(in: [fragment], edgesKnown: true) != nil
            && licensedMargins(for: fragment).isEmpty {
            throw Syllable.ValidationError.noLicensedWordPosition
        }
    }
}

private extension Phonology {
    func forbiddenJunctureIndex(
        _ kind: ForbiddenJuncture.Kind, left: Phoneme, right: Phoneme, initial: Bool, final: Bool
    ) -> Int? {
        forbiddenJunctures.firstIndex { rule in
            guard rule.kind == kind, rule.left.matches(left, classes: phonemeClasses),
                  rule.right.matches(right, classes: phonemeClasses) else { return false }
            switch rule.scope {
            case .anywhere: return true
            case .wordInitial: return initial
            case .wordFinal: return final
            }
        }
    }
}
