public extension ClauseStructure {
    /// Checks an explicit assignment on a validated detailed reading.
    /// Broken declarations, reading evidence and assignment references throw validation errors.
    func checkConstruction(
        _ pattern: ClausePattern, assignment: ConstructionAssignment,
        phrasePatterns: [PhrasePattern] = [], in reading: ClauseReading
    ) throws -> ConstructionCheck {
        let evidence = try validatedReadingEvidence(in: reading)
        return try evaluateConstruction(pattern, assignment: assignment, phrasePatterns: phrasePatterns,
                                        in: reading, overtWords: evidence.overtWords)
    }

    /// Checks assignments and explicit order evidence over validated mixed or fully detailed coverage.
    func checkConstructionWithCoverage(
        _ pattern: ClausePattern, assignment: ConstructionAssignment, phrasePatterns: [PhrasePattern] = [],
        in reading: ClauseReading, language: Language, wholeForms: [WordStructure.WholeFormCoverage]
    ) throws -> ConstructionCheck {
        let evidence = try validatedReadingEvidence(in: reading, language: language, wholeForms: wholeForms)
        return try evaluateConstruction(pattern, assignment: assignment, phrasePatterns: phrasePatterns,
                                        in: reading, overtWords: evidence.overtWords)
    }
}

extension ClauseStructure {
    func selectedConstructionChecks(in reading: ClauseReading, evidence: ReadingEvidence) throws -> [SelectedConstructionCheck] {
        guard !reading.constructionSelections.isEmpty else { return [] }
        let overtPhraseIDs = try validatedOvertPhraseIDs(phrasePatterns: phrasePatterns, clausePatterns: clausePatterns)
        let patterns = Dictionary(uniqueKeysWithValues: clausePatterns.enumerated().map { ($0.element.id, $0) })
        let clauses = Dictionary(uniqueKeysWithValues: reading.clauses.map { ($0.id, $0) })
        let index = ConstructionReadingIndex(reading, overtWords: evidence.overtWords)
        var selectedClauses: Set<String> = []
        return try reading.constructionSelections.enumerated().map { offset, selection in
            let path = ["constructionSelections", String(offset)]
            let assignment = selection.assignment
            let clausePath = path + ["assignment", "clauseID"]
            guard let pattern = patterns[selection.patternID] else {
                throw Grammar.ValidationError(path: path + ["patternID"], reason: "unknown clause pattern `\(selection.patternID)`")
            }
            guard let clause = clauses[assignment.clauseID] else {
                throw Grammar.ValidationError(path: clausePath, reason: "unknown clause `\(assignment.clauseID)`")
            }
            if !selectedClauses.insert(clause.id).inserted {
                throw Grammar.ValidationError(path: clausePath, reason: "duplicate pattern selection for clause `\(clause.id)`")
            }
            let syntax: ConstructionCheck
            do {
                let evaluator = try ConstructionEvaluator(assignment: assignment, clause: clause, index: index,
                                                          overtPhraseIDs: overtPhraseIDs, phrasePatterns: phrasePatterns)
                syntax = try evaluator.check(pattern.element, assignment: assignment, patternIndex: pattern.offset)
            } catch let error as Grammar.ValidationError {
                throw Grammar.ValidationError(path: path + error.path, reason: error.reason)
            }
            return SelectedConstructionCheck(
                agreement: agreementCheck(for: clause, wordValues: evidence.wordValues),
                clauseAgreementConstructionID: clause.constructionID,
                patternAgreementConstructionID: pattern.element.agreementConstructionID,
                selection: selection, syntax: syntax
            )
        }
    }
}

private extension ClauseStructure {
    func evaluateConstruction(
        _ pattern: ClausePattern, assignment: ConstructionAssignment, phrasePatterns: [PhrasePattern],
        in reading: ClauseReading, overtWords: Set<String>
    ) throws -> ConstructionCheck {
        let overtPhraseIDs = try validatedOvertPhraseIDs(phrasePatterns: phrasePatterns, clausePatterns: [pattern])
        guard let clause = reading.clauses.first(where: { $0.id == assignment.clauseID }) else {
            throw Grammar.ValidationError(path: ["assignment", "clauseID"], reason: "unknown clause `\(assignment.clauseID)`")
        }
        let index = ConstructionReadingIndex(reading, overtWords: overtWords)
        let evaluator = try ConstructionEvaluator(assignment: assignment, clause: clause, index: index,
                                                  overtPhraseIDs: overtPhraseIDs, phrasePatterns: phrasePatterns)
        return try evaluator.check(pattern, assignment: assignment)
    }
}

private struct ConstructionEvaluator {
    typealias Finding = ClauseStructure.ConstructionFinding
    typealias Occurrence = ClauseStructure.SlotOccurrence
    typealias Outcome = ClauseStructure.ConstructionOutcome
    typealias ScopeCheck = ClauseStructure.ConstructionScopeCheck
    typealias Slot = ClauseStructure.Slot

    struct PhraseUse {
        let assignment: ClauseStructure.PhraseAssignment
        let index: Int
        let pattern: ClauseStructure.PhrasePattern
        let patternIndex: Int
        let phrase: ClauseReading.Phrase
    }

    struct Scope {
        let argumentsComplete: Bool
        let assignmentPath: [String]
        let members: Set<ClauseReading.Member>?
        let patternPath: [String]
        let phraseID: String?
    }

    struct SlotEvidence {
        var contribution = ConstructionReadingIndex.Contribution()
        var occurrences: [Occurrence] = []
    }

    let arguments: [String: ClauseReading.Argument]
    let clause: ClauseReading.Clause
    let index: ConstructionReadingIndex
    let overtPhraseIDs: Set<String>
    let phrases: [String: PhraseUse]

    init(
        assignment: ClauseStructure.ConstructionAssignment, clause: ClauseReading.Clause, index: ConstructionReadingIndex,
        overtPhraseIDs: Set<String>, phrasePatterns: [ClauseStructure.PhrasePattern]
    ) throws {
        self.arguments = Dictionary(uniqueKeysWithValues: clause.arguments.map { ($0.id, $0) })
        self.clause = clause
        self.index = index
        self.overtPhraseIDs = overtPhraseIDs
        let patterns = Dictionary(uniqueKeysWithValues: phrasePatterns.enumerated().map { ($0.element.id, $0) })
        self.phrases = try assignment.phraseAssignments.enumerated().reduce(into: [:]) { result, row in
            let (offset, use) = row
            let path = ["assignment", "phraseAssignments", String(offset)]
            guard let phrase = index.phrases[use.phraseID] else {
                throw Grammar.ValidationError(path: path + ["phraseID"], reason: "unknown phrase `\(use.phraseID)`")
            }
            if result[use.phraseID] != nil {
                throw Grammar.ValidationError(path: path + ["phraseID"], reason: "duplicate assignment for phrase `\(use.phraseID)`")
            }
            guard let pattern = patterns[use.patternID] else {
                throw Grammar.ValidationError(path: path + ["patternID"], reason: "unknown phrase pattern `\(use.patternID)`")
            }
            result[use.phraseID] = PhraseUse(assignment: use, index: offset, pattern: pattern.element,
                                            patternIndex: pattern.offset, phrase: phrase)
        }
    }

    func check(
        _ pattern: ClauseStructure.ClausePattern, assignment: ClauseStructure.ConstructionAssignment, patternIndex: Int = 0
    ) throws -> ClauseStructure.ConstructionCheck {
        let root = Scope(argumentsComplete: clause.argumentsComplete, assignmentPath: ["assignment"],
                         members: clause.phraseID.map(index.descendants(of:)),
                         patternPath: ["clausePatterns", String(patternIndex)], phraseID: nil)
        let clauseCheck = try checkScope(
            patternID: pattern.id, slots: pattern.slots, alternatives: pattern.orderAlternatives, assignments: assignment.slots,
            scope: root, initialFindings: formFindings(expected: pattern.form, supplied: assignment.form)
        )

        var reachable: Set<String> = []
        var pending = nestedPhraseIDs(in: assignment.slots)
        while let id = pending.popLast() {
            if reachable.insert(id).inserted, let use = phrases[id] {
                pending.append(contentsOf: nestedPhraseIDs(in: use.assignment.slots))
            }
        }
        let phraseChecks = try phrases.values.sorted { $0.index < $1.index }.map { use in
            let path = ["assignment", "phraseAssignments", String(use.index)]
            if !reachable.contains(use.phrase.id) {
                throw Grammar.ValidationError(path: path + ["phraseID"], reason: "phrase assignment is outside the selected construction")
            }
            let scope = Scope(argumentsComplete: true, assignmentPath: path, members: Set(use.phrase.members),
                              patternPath: ["phrasePatterns", String(use.patternIndex)], phraseID: use.phrase.id)
            return try checkScope(patternID: use.pattern.id, slots: use.pattern.slots, alternatives: use.pattern.orderAlternatives,
                                  assignments: use.assignment.slots, scope: scope)
        }
        return .init(assignment: assignment, clause: clauseCheck,
                     outcome: combined([clauseCheck.outcome] + phraseChecks.map(\.outcome)), phrases: phraseChecks)
    }
}

private extension ConstructionEvaluator {
    func assignedMember(_ occurrence: Occurrence) -> ClauseReading.Member? {
        switch occurrence {
        case let .member(member): return member
        case let .argument(id):
            switch arguments[id]?.realization {
            case let .overt(member): return member
            case .unexpressed, .unknown, nil: return nil
            }
        }
    }

    func checkOrders(
        _ alternatives: [ClauseStructure.OrderAlternative], evidence: [String: SlotEvidence], path: [String]
    ) -> [ClauseStructure.ConstructionOrderCheck] {
        alternatives.enumerated().map { offset, alternative in
            let findings = alternative.constraints.enumerated().compactMap { index, constraint -> Finding? in
                let earlier = evidence[constraint.earlierSlotID, default: SlotEvidence()]
                let later = evidence[constraint.laterSlotID, default: SlotEvidence()]
                let left = earlier.contribution
                let right = later.contribution
                let affected = [constraint.earlierSlotID, constraint.laterSlotID]
                let occurrences = earlier.occurrences + later.occurrences
                let field = path + [String(offset), "constraints", String(index)]
                if let first = left.bounds, let second = right.bounds, first.upperBound >= second.lowerBound {
                    return .init(outcome: .conflicts, path: field, reason: "assigned overt material violates precedence",
                                 slotIDs: affected, occurrences: occurrences)
                }
                let leftPossible = left.hasOvertWord || left.unresolved
                let rightPossible = right.hasOvertWord || right.unresolved
                if leftPossible && rightPossible && (left.unresolved || right.unresolved) {
                    return .init(outcome: .insufficientInformation, path: field, reason: "precedence lacks explicit order or expression evidence",
                                 slotIDs: affected, occurrences: occurrences)
                }
                return nil
            }
            return .init(id: alternative.id, outcome: combined(findings.map(\.outcome)), findings: findings)
        }
    }

    func checkScope(
        patternID: String, slots: [Slot], alternatives: [ClauseStructure.OrderAlternative],
        assignments: [ClauseStructure.SlotAssignment], scope: Scope, initialFindings: [Finding] = []
    ) throws -> ScopeCheck {
        let indices = Dictionary(uniqueKeysWithValues: slots.enumerated().map { ($0.element.id, $0.offset) })
        var evidence: [String: SlotEvidence] = [:]
        var findings = initialFindings
        var assigned: Set<Occurrence> = []
        try assignments.enumerated().forEach { slotIndex, assignment in
            let path = scope.assignmentPath + ["slots", String(slotIndex)]
            guard let index = indices[assignment.slotID] else {
                throw Grammar.ValidationError(path: path + ["slotID"], reason: "unknown slot `\(assignment.slotID)`")
            }
            if evidence[assignment.slotID] != nil {
                throw Grammar.ValidationError(path: path + ["slotID"], reason: "duplicate assignment for slot `\(assignment.slotID)`")
            }
            let slot = slots[index]
            var supplied = SlotEvidence(occurrences: assignment.occurrences)
            try assignment.occurrences.enumerated().forEach { occurrenceIndex, occurrence in
                let field = path + ["occurrences", String(occurrenceIndex)]
                if !assigned.insert(occurrence).inserted {
                    throw Grammar.ValidationError(path: field, reason: "an occurrence can be assigned only once in this pattern")
                }
                supplied.contribution.include(try evaluate(occurrence, for: slot, scope: scope, path: field, findings: &findings))
            }
            evidence[assignment.slotID] = supplied
        }

        slots.enumerated().forEach { offset, slot in
            let path = scope.patternPath + ["slots", String(offset), "cardinality"]
            let partial = slot.relationID != nil && !scope.argumentsComplete
            let occurrences = evidence[slot.id]?.occurrences ?? []
            let count = occurrences.count
            let maximum = slot.cardinality.maximum
            if let maximum, count > maximum {
                findings.append(.init(outcome: .conflicts, path: path + ["maximum"], reason: "too many assigned occurrences",
                                      slotIDs: [slot.id], occurrences: occurrences))
            } else if count < slot.cardinality.minimum {
                findings.append(.init(outcome: partial ? .insufficientInformation : .conflicts, path: path + ["minimum"],
                                      reason: partial ? "the partial argument list may supply a required occurrence" : "too few assigned occurrences",
                                      slotIDs: [slot.id], occurrences: occurrences))
            } else if partial {
                let field = maximum == nil ? scope.patternPath + ["slots", String(offset)] : path + ["maximum"]
                let reason = maximum == nil
                    ? "the partial argument list may include unchecked fillers"
                    : "the partial argument list leaves the upper bound unresolved"
                findings.append(.init(outcome: .insufficientInformation, path: field, reason: reason,
                                      slotIDs: [slot.id], occurrences: occurrences))
            }
            if partial && slot.expression != .unexpressed && maximum != 0 {
                evidence[slot.id, default: SlotEvidence()].contribution.unresolved = true
            }
        }

        if scope.phraseID == nil {
            let slotsByRelation = Dictionary(grouping: slots.filter { $0.relationID != nil }, by: \.relationID)
            clause.arguments.forEach { argument in
                let occurrence = Occurrence.argument(argument.id)
                guard !assigned.contains(occurrence), let relationSlots = slotsByRelation[argument.relationID] else { return }
                findings.append(.init(outcome: .conflicts, path: ["assignment", "slots"], reason: "argument of a declared relation has no slot assignment",
                                      slotIDs: relationSlots.map(\.id), occurrences: [occurrence]))
            }
        } else if let phraseID = scope.phraseID, let phrase = index.phrases[phraseID] {
            let represented = Set(assigned.compactMap(assignedMember))
            let authored = phrase.members.filter { !represented.contains($0) }
            if !authored.isEmpty {
                findings.append(.init(outcome: .conflicts, path: scope.assignmentPath + ["slots"],
                                      reason: "phrase member has no slot assignment", occurrences: authored.map(Occurrence.member)))
            }
        }

        let orders = checkOrders(alternatives, evidence: evidence, path: scope.patternPath + ["orderAlternatives"])
        let orderOutcome: Outcome
        if orders.isEmpty || orders.contains(where: { $0.outcome == .fits }) {
            orderOutcome = .fits
        } else if orders.contains(where: { $0.outcome == .insufficientInformation }) {
            orderOutcome = .insufficientInformation
        } else {
            orderOutcome = .conflicts
        }
        return .init(patternID: patternID, phraseID: scope.phraseID, outcome: combined(findings.map(\.outcome) + [orderOutcome]),
                     findings: findings, orderAlternatives: orders)
    }

    func combined(_ values: [Outcome]) -> Outcome {
        if values.contains(.conflicts) { return .conflicts }
        return values.contains(.insufficientInformation) ? .insufficientInformation : .fits
    }

    func evaluate(
        _ occurrence: Occurrence, for slot: Slot, scope: Scope, path: [String], findings: inout [Finding]
    ) throws -> ConstructionReadingIndex.Contribution {
        let realization: ClauseReading.Argument.Realization
        switch occurrence {
        case let .argument(id):
            guard let argument = arguments[id] else {
                throw Grammar.ValidationError(path: path, reason: "argument `\(id)` does not belong to the selected clause")
            }
            if scope.phraseID != nil || argument.relationID != slot.relationID {
                findings.append(.init(outcome: .conflicts, path: path, reason: "argument does not have the slot's relation in this scope",
                                      slotIDs: [slot.id], occurrences: [occurrence]))
            }
            realization = argument.realization
        case let .member(member):
            if !index.hasMember(member) {
                throw Grammar.ValidationError(path: path, reason: "unknown word or phrase occurrence")
            }
            if slot.relationID != nil {
                findings.append(.init(outcome: .conflicts, path: path, reason: "a relation slot requires an argument occurrence",
                                      slotIDs: [slot.id], occurrences: [occurrence]))
            }
            realization = index.contribution(of: member).hasOvertWord ? .overt(member) : .unknown
        }

        var fillerConflict = false
        if let member = assignedMember(occurrence) {
            if let members = scope.members, !members.contains(member) {
                findings.append(.init(outcome: .conflicts, path: path, reason: "assigned member is outside this scope",
                                      slotIDs: [slot.id], occurrences: [occurrence]))
            }
            if slot.expression != .unexpressed, let finding = fillerFinding(member, slot: slot, occurrence: occurrence, path: path) {
                findings.append(finding)
                fillerConflict = finding.outcome == .conflicts
            }
        }
        switch realization {
        case .unexpressed:
            if slot.expression == .overt {
                findings.append(.init(outcome: .conflicts, path: path, reason: "slot requires overt expression",
                                      slotIDs: [slot.id], occurrences: [occurrence]))
            }
            return .init()
        case .unknown:
            if !fillerConflict {
                findings.append(.init(outcome: .insufficientInformation, path: path, reason: "expression is unknown",
                                      slotIDs: [slot.id], occurrences: [occurrence]))
            }
            return .init(unresolved: true)
        case let .overt(member):
            if slot.expression == .unexpressed {
                findings.append(.init(outcome: .conflicts, path: path, reason: "slot requires unexpressed expression",
                                      slotIDs: [slot.id], occurrences: [occurrence]))
            }
            return index.contribution(of: member)
        }
    }

    func fillerFinding(
        _ member: ClauseReading.Member, slot: Slot, occurrence: Occurrence, path: [String]
    ) -> Finding? {
        let outcome: Outcome
        let reason: String
        switch member {
        case let .word(id):
            if slot.allowedFillers.contains(.word) { return nil }
            let entries = slot.allowedFillers.compactMap { filler -> String? in
                switch filler {
                case let .lexicalEntry(entry): entry
                case .word, .phrase: nil
                }
            }
            if let entry = index.words[id]?.lexicalReference?.entryID {
                if entries.contains(entry) { return nil }
            } else if !entries.isEmpty {
                return .init(outcome: .insufficientInformation, path: path, reason: "word has no selected lexical entry",
                             slotIDs: [slot.id], occurrences: [occurrence])
            }
            outcome = .conflicts
            reason = "word is not an allowed filler"
        case let .phrase(id):
            if let use = phrases[id] {
                outcome = .conflicts
                if !slot.allowedFillers.contains(.phrase(use.pattern.id)) {
                    reason = "selected phrase pattern is not an allowed filler"
                } else if !overtPhraseIDs.contains(use.pattern.id) {
                    reason = "selected phrase pattern cannot contribute an overt word"
                } else {
                    return nil
                }
            } else {
                let allowsOvertPhrase = slot.allowedFillers.contains { filler in
                    switch filler {
                    case let .phrase(patternID): overtPhraseIDs.contains(patternID)
                    case .word, .lexicalEntry: false
                    }
                }
                outcome = allowsOvertPhrase ? .insufficientInformation : .conflicts
                reason = allowsOvertPhrase ? "phrase has no selected pattern" : "slot allows no overt phrase filler"
            }
        }
        return .init(outcome: outcome, path: path, reason: reason, slotIDs: [slot.id], occurrences: [occurrence])
    }

    func formFindings(expected: ClauseStructure.ClauseForm?, supplied: ClauseStructure.ClauseForm?) -> [Finding] {
        guard let expected, supplied != expected else { return [] }
        return [.init(outcome: supplied == nil ? .insufficientInformation : .conflicts, path: ["assignment", "form"],
                      reason: supplied == nil ? "clause form is unknown" : "clause form conflicts with the selected pattern")]
    }

    func nestedPhraseIDs(in slots: [ClauseStructure.SlotAssignment]) -> [String] {
        slots.flatMap(\.occurrences).compactMap { occurrence in
            switch assignedMember(occurrence) {
            case let .phrase(id): id
            case .word, nil: nil
            }
        }
    }
}
