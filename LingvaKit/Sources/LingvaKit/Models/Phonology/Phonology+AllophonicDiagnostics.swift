public extension Phonology {
    /// An authored declaration. A class rule keeps its original target even after expansion.
    enum RuleDeclaration: Equatable {
        case phoneme(AllophonicRule)
        case phonemeClass(id: PhonemeClass.ID, rule: ClassAllophonicRule)
        case variation(AllophonicVariation)
    }
}

extension Phonology {
    func conflictingOutputs(for target: Phoneme, occurrences: [LicensedSyllableContexts.Occurrence]?) -> [Diagnostic] {
        let declarations = outputDeclarations(for: target)
        var overlap: [Set<AllophonicRule.Condition>: Bool] = [:]
        return declarations.indices.flatMap { index in
            let first = declarations[index]
            return declarations.dropFirst(index + 1).compactMap { second -> Diagnostic? in
                if first.outputs == second.outputs { return nil }
                let combined = first.conditions.union(second.conditions)
                if combined.requiresDifferentIDsOnOneNeighbour { return nil }
                let coapply: Bool
                if let cached = overlap[combined] {
                    coapply = cached
                } else {
                    coapply = hasMatchingContext(for: combined, occurrences: occurrences)
                    overlap[combined] = coapply
                }
                return coapply ? .conflictingOutputs(target: target.id, first: first.source, second: second.source) : nil
            }
        }
    }

    func coversEveryContext(
        _ rules: [Set<AllophonicRule.Condition>], occurrences: [LicensedSyllableContexts.Occurrence]?
    ) -> Bool {
        if rules.contains(where: \.isEmpty) { return true }
        return allRuleContexts(observing: Set(rules.joined()), occurrences: occurrences) { position, previous, next, stress in
            rules.contains { position.matches($0, previous: previous, next: next, stress: stress, classes: phonemeClasses) }
        }
    }

    func hasMatchingContext(
        for conditions: Set<AllophonicRule.Condition>, occurrences: [LicensedSyllableContexts.Occurrence]?
    ) -> Bool {
        !allRuleContexts(observing: conditions, occurrences: occurrences) { position, previous, next, stress in
            !position.matches(conditions, previous: previous, next: next, stress: stress, classes: phonemeClasses)
        }
    }
}

private extension Phonology {
    struct OutputDeclaration {
        let conditions: Set<AllophonicRule.Condition>
        let outputs: Set<Phone>
        let source: RuleDeclaration
    }

    func allRuleContexts(
        observing conditions: Set<AllophonicRule.Condition>, occurrences: [LicensedSyllableContexts.Occurrence]?,
        satisfy: (SegmentPosition, Phoneme?, Phoneme?, AllophonicRule.StressLevel) -> Bool
    ) -> Bool {
        let previousTests = conditions.neighbourTests(.previous)
        let nextTests = conditions.neighbourTests(.next)
        let stressLevels = conditions.representativeStressLevels

        func covered(_ position: SegmentPosition, previous: [Phoneme], next: [Phoneme]) -> Bool {
            let left: [Phoneme?] = position.previousDomain == .samePhonologicalWord ? [nil] + previous : previous
            let right: [Phoneme?] = position.nextDomain == .samePhonologicalWord ? [nil] + next : next
            return left.allSatisfy { before in
                right.allSatisfy { after in
                    stressLevels.allSatisfy { stress in
                        satisfy(position, before, after, stress)
                    }
                }
            }
        }

        if let occurrences {
            return occurrences.allSatisfy { occurrence in
                let position = SegmentPosition(
                    constituent: occurrence.constituent, nextDomain: occurrence.next.domain, previousDomain: occurrence.previous.domain
                )
                return covered(
                    position, previous: occurrence.previous.phonemes.representatives(for: previousTests, classes: phonemeClasses),
                    next: occurrence.next.phonemes.representatives(for: nextTests, classes: phonemeClasses)
                )
            }
        }
        let previous = phonemes.values.representatives(for: previousTests, classes: phonemeClasses)
        let next = phonemes.values.representatives(for: nextTests, classes: phonemeClasses)
        return SegmentPosition.all.allSatisfy { covered($0, previous: previous, next: next) }
    }

    func outputDeclarations(for target: Phoneme) -> [OutputDeclaration] {
        let individual = (phonemeRules[target.id] ?? []).sorted { $0.precedesForEncoding($1) }.map {
            OutputDeclaration(conditions: $0.conditions, outputs: [$0.output], source: .phoneme($0))
        }
        let classes = classRules.keys.sorted().flatMap { id -> [OutputDeclaration] in
            guard phonemeClasses[id]?.contains(target) == true, let rules = classRules[id] else { return [] }
            return rules.sorted { $0.precedesForEncoding($1) }.compactMap { rule in
                let phone: Phone?
                switch rule.output {
                case let .fixed(fixed): phone = fixed
                case let .byMember(table): phone = table[target.id]
                }
                return phone.map { OutputDeclaration(conditions: rule.conditions, outputs: [$0], source: .phonemeClass(id: id, rule: rule)) }
            }
        }
        let variations = (variationRules[target.id] ?? []).sorted { $0.precedesForEncoding($1) }.map {
            OutputDeclaration(conditions: $0.conditions, outputs: $0.outputs, source: .variation($0))
        }
        return individual + classes + variations
    }
}

private extension Set where Element == AllophonicRule.Condition {
    /// Matching selectors on the same side always address a single adjacent occurrence, even across domains.
    var requiresDifferentIDsOnOneNeighbour: Bool {
        var ids: [AllophonicRule.Neighbour.Direction: Phoneme.ID] = [:]
        return contains { condition in
            switch condition {
            case let .neighbour(selector, .id(id)):
                if let previous = ids[selector.direction] { return previous != id }
                ids[selector.direction] = id
                return false
            default: return false
            }
        }
    }
}
