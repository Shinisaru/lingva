public extension Phonology {
    /// Evaluates nonlocal declarations over underlying segments. The optional roots are lists of positions
    /// into the same word. Passing nil evaluates only word rules. Passing an empty list supplies a root
    /// analysis with no roots. Within each listed root, distance uses just its explicitly supplied members.
    func evaluatePhonotactics(of ids: [Phoneme.ID], roots: [[Int]]? = nil) throws -> NonlocalPhonotacticEvaluation {
        let segments = try resolveUnsyllabifiedSegments(ids)
        try validateRoots(roots ?? [], within: segments.indices)

        var penalties: [NonlocalPhonotacticEvaluation.Penalty] = []
        var totalPenalty = 0
        var violations: [NonlocalPhonotacticEvaluation.Match] = []
        let wordIndices = Array(segments.indices)
        try nonlocalRules.forEach { rule in
            let matches: AnySequence<NonlocalPhonotacticEvaluation.Match>
            switch rule.domain {
            case .word:
                matches = self.matches(rule, segments: segments, indices: wordIndices, domain: .word)
            case .root:
                matches = AnySequence((roots ?? []).enumerated().lazy.flatMap { index, root in
                    self.matches(rule, segments: segments, indices: root, domain: .root(index: index))
                })
            }
            switch rule.effect {
            case .forbidden:
                violations.append(contentsOf: matches)
            case let .penalty(weight):
                try matches.forEach { match in
                    let (sum, overflow) = totalPenalty.addingReportingOverflow(weight)
                    if overflow { throw NonlocalPhonotacticEvaluationError.penaltyOverflow(match) }
                    totalPenalty = sum
                    penalties.append(.init(match: match, weight: weight))
                }
            }
        }
        return .init(evaluatedRootScope: roots != nil, penalties: penalties, totalPenalty: totalPenalty, violations: violations)
    }
}

extension Phonology {
    func firstNonlocalViolation(in segments: [Phoneme]) -> NonlocalPhonotacticEvaluation.Match? {
        let rules = nonlocalRules.lazy.filter { $0.domain == .word && $0.effect == .forbidden }
        return rules.lazy.flatMap {
            matches($0, segments: segments, indices: Array(segments.indices), domain: .word)
        }.first { _ in true }
    }

    func resolveUnsyllabifiedSegments(_ ids: [Phoneme.ID]) throws -> [Phoneme] {
        if ids.isEmpty { throw EmptyPhonologicalWordError() }
        return try ids.enumerated().map { index, id in
            guard let phoneme = phonemes[id] else { throw UnknownPhonemeInSequenceError(id: id, index: index) }
            return phoneme
        }
    }

    func validateNonlocalWord(_ word: PhonologicalWord) throws {
        if !nonlocalRules.contains(where: { $0.domain == .word && $0.effect == .forbidden }) { return }
        let segments = try resolveSegments(in: word)
        guard let violation = firstNonlocalViolation(in: segments) else { return }
        let locations = word.enumerated().flatMap { index, syllable in
            [(Syllable.Constituent.onset, syllable.onset.count), (.nucleus, syllable.nucleus.count), (.coda, syllable.coda.count)]
                .flatMap { part, count in (0..<count).map { PhonotacticError.Location(syllableIndex: index, constituent: part, position: $0) } }
        }
        throw NonlocalPhonotacticError(
            violation: violation, left: locations[violation.leftSegmentIndex], right: locations[violation.rightSegmentIndex]
        )
    }
}

private extension Phonology {
    func matches(
        _ rule: NonlocalPhonotacticRule, segments: [Phoneme], indices: [Int], domain: NonlocalPhonotacticEvaluation.DomainOccurrence
    ) -> AnySequence<NonlocalPhonotacticEvaluation.Match> {
        if indices.count < 2 { return AnySequence([]) }
        let leftMatches = indices.map { rule.left.matches(segments[$0], classes: phonemeClasses) }
        let rightMatches = indices.map { rule.right.matches(segments[$0], classes: phonemeClasses) }
        let leftOffsets = indices.indices.filter { leftMatches[$0] }
        let rightOffsets = indices.indices.filter { rightMatches[$0] }
        let eitherOffsets = rule.order == .either
            ? indices.indices.filter { leftMatches[$0] || rightMatches[$0] }
            : leftOffsets

        func eligibleRightOffsets(after left: Int) -> ArraySlice<Int> {
            let remaining = indices.count - left - 1
            if rule.minimumIntervening >= remaining { return [] }

            let offsets: [Int]
            if rule.order == .either && rightMatches[left] {
                offsets = leftMatches[left] ? eitherOffsets : leftOffsets
            } else {
                offsets = rightOffsets
            }
            let first = left + 1 + rule.minimumIntervening
            let last = left + 1 + min(rule.maximumIntervening, remaining - 1)
            return offsets[offsets.lowerBound(for: first)..<offsets.lowerBound(for: last + 1)]
        }

        return AnySequence(eitherOffsets.lazy.flatMap { left in
            eligibleRightOffsets(after: left).lazy.map { right in
                NonlocalPhonotacticEvaluation.Match(
                    ruleID: rule.id, domain: domain, leftSegmentIndex: indices[left], rightSegmentIndex: indices[right],
                    interveningCount: right - left - 1
                )
            }
        })
    }

    func validateRoots(_ roots: [[Int]], within indices: Range<Int>) throws {
        var used: Set<Int> = []
        try roots.enumerated().forEach { rootIndex, root in
            if root.isEmpty { throw NonlocalPhonotacticEvaluationError.emptyRoot(index: rootIndex) }
            try root.enumerated().forEach { position, index in
                if !indices.contains(index) {
                    throw NonlocalPhonotacticEvaluationError.invalidRootSegment(rootIndex: rootIndex, position: position, segmentIndex: index)
                }
                if !used.insert(index).inserted {
                    throw NonlocalPhonotacticEvaluationError.reusedRootSegment(rootIndex: rootIndex, position: position, segmentIndex: index)
                }
                if position > 0 && root[position - 1] > index {
                    throw NonlocalPhonotacticEvaluationError.nonIncreasingRootSegment(rootIndex: rootIndex, position: position, segmentIndex: index)
                }
            }
        }
    }
}

private extension Array where Element == Int {
    func lowerBound(for value: Int) -> Int {
        func search(_ bounds: Range<Int>) -> Int {
            guard !bounds.isEmpty else { return bounds.lowerBound }
            let middle = bounds.lowerBound + bounds.count / 2
            let remaining = self[middle] < value ? (middle + 1)..<bounds.upperBound : bounds.lowerBound..<middle
            return search(remaining)
        }
        return search(indices)
    }
}
