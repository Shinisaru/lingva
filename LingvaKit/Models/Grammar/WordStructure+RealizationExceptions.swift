public extension WordStructure {
    /// An alternative form in one entry, grammatical cell, and realization rule.
    struct RealizationException: Equatable, Identifiable, Sendable {
        public typealias Effect = Exception.Effect

        public let cellID: String
        public let effect: Effect
        public let entryID: String
        public let formID: String
        public let id: String
        public let ruleID: String

        public init(id: String, entryID: String, cellID: String, formID: String, ruleID: String, effect: Effect) {
            self.cellID = cellID
            self.effect = effect
            self.entryID = entryID
            self.formID = formID
            self.id = id
            self.ruleID = ruleID
        }
    }

    struct RealizationExceptionCheck: Equatable, Sendable {
        public enum Reason: Equatable, Sendable {
            case licensedByException
            case missingSelection
            case regular
            case regularScope
            case replacementBlocks
            case unresolvedException
        }

        /// Complete exceptions contributing to the effective result, in ID order.
        public let exceptionIDs: [String]
        public let outcome: Check.Outcome
        public let reason: Reason
        public let regular: RealizationCheck
        /// Incomplete declarations in the selected scope, in ID order.
        public let unresolvedExceptionIDs: [String]

        public init(
            regular: RealizationCheck, outcome: Check.Outcome, reason: Reason,
            exceptionIDs: [String], unresolvedExceptionIDs: [String]
        ) {
            self.exceptionIDs = exceptionIDs
            self.outcome = outcome
            self.reason = reason
            self.regular = regular
            self.unresolvedExceptionIDs = unresolvedExceptionIDs
        }
    }

    /// Preserves the regular check and checks whether the selected form is licensed or blocked.
    func checkRealizationWithExceptions(
        ruleID: String, on wordID: String, in reading: PreparedGrammaticalReading, using language: Language
    ) throws -> RealizationExceptionCheck {
        let regular = try checkRealization(ruleID: ruleID, on: wordID, in: reading, using: language)
        let regularOutcome: Check.Outcome = switch regular.outcome {
        case .conflicts: .conflicts
        case .fits: .fits
        case .insufficientInformation: .insufficientInformation
        case .notApplicable: .notApplicable
        }

        func result(
            _ reason: RealizationExceptionCheck.Reason, outcome: Check.Outcome? = nil,
            contributors: [String] = [], unresolved: [String] = []
        ) -> RealizationExceptionCheck {
            .init(regular: regular, outcome: outcome ?? regularOutcome, reason: reason,
                  exceptionIDs: contributors, unresolvedExceptionIDs: unresolved)
        }

        if regular.outcome == .notApplicable { return result(.regularScope) }
        guard let entryIndex = entries.firstIndex(where: { $0.id == regular.entryID }),
              let cell = entries[entryIndex].paradigm?.first(where: { $0.id == regular.cellID }),
              let formID = regular.formID else {
            return result(.missingSelection)
        }
        if regular.reason == .unresolvedScope { return result(.regularScope) }
        guard let rule = realizationRules[ruleID] else {
            throw Grammar.ValidationError(path: ["ruleID"], reason: "unknown realization rule `\(ruleID)`")
        }
        let entry = entries[entryIndex]
        let scoped = realizationExceptions.values.filter {
            $0.entryID == entry.id && $0.cellID == cell.id && $0.ruleID == rule.id
        }.sorted { $0.id < $1.id }
        if scoped.isEmpty { return result(.regular) }

        let forms = Dictionary(uniqueKeysWithValues: entry.forms.enumerated().map { ($0.element.id, $0) })
        let scope = rule.scopeValues
        let checked = try scoped.map { exception in
            guard let (formIndex, form) = forms[exception.formID] else {
                throw Grammar.ValidationError(
                    path: ["realizationExceptions", exception.id, "formID"], reason: "form does not belong to the selected entry"
                )
            }
            try form.validatePhonologicalFormReferences(in: language, path: ["entries", String(entryIndex), "forms", String(formIndex)])
            return (exception: exception, complete: hasCompleteEvidence(form, cell: cell, scope: scope))
        }
        let complete = checked.filter(\.complete).map(\.exception)
        let unresolved = checked.filter { !$0.complete }.map(\.exception)
        let unresolvedIDs = unresolved.map(\.id)
        if let direct = complete.first(where: { $0.formID == formID }) {
            return result(.licensedByException, outcome: .licensedByException, contributors: [direct.id], unresolved: unresolvedIDs)
        }
        let blockers = complete.filter { $0.effect == .replacement }.map(\.id)
        if unresolved.contains(where: { $0.formID == formID }) {
            if regularOutcome == .fits && blockers.isEmpty { return result(.unresolvedException, unresolved: unresolvedIDs) }
            return result(.unresolvedException, outcome: .insufficientInformation,
                          contributors: regularOutcome == .fits ? blockers : [], unresolved: unresolvedIDs)
        }
        if !blockers.isEmpty {
            return result(.replacementBlocks, outcome: .conflicts, contributors: blockers, unresolved: unresolvedIDs)
        }
        return result(.regular, unresolved: unresolvedIDs)
    }
}

extension WordStructure {
    static func indexRealizationExceptions(_ declarations: [RealizationException]) throws -> [String: RealizationException] {
        var effects: [[String]: RealizationException.Effect] = [:]
        return try declarations.enumerated().reduce(into: [:]) { index, item in
            let (offset, exception) = item
            let path = ["realizationExceptions", String(offset)]
            if exception.id.isEmpty {
                throw Grammar.ValidationError(path: path + ["id"], reason: "empty realization exception ID")
            }
            if index.updateValue(exception, forKey: exception.id) != nil {
                throw Grammar.ValidationError(path: path + ["id"], reason: "duplicate realization exception ID `\(exception.id)`")
            }
            let reference = [exception.entryID, exception.cellID, exception.ruleID, exception.formID]
            if let previous = effects.updateValue(exception.effect, forKey: reference) {
                if previous != exception.effect {
                    throw Grammar.ValidationError(path: path + ["effect"], reason: "contradictory exception effects for the same form and scope")
                }
                throw Grammar.ValidationError(path: path + ["formID"], reason: "duplicate exception for the same form and scope")
            }
        }
    }

    func validateRealizationExceptions(_ declarations: [RealizationException]) throws {
        if declarations.isEmpty { return }
        let entriesByID = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        try declarations.enumerated().forEach { index, exception in
            let path = ["realizationExceptions", String(index)]
            guard let entry = entriesByID[exception.entryID] else {
                throw Grammar.ValidationError(path: path + ["entryID"], reason: "unknown entry `\(exception.entryID)`")
            }
            guard let cell = entry.paradigm?.first(where: { $0.id == exception.cellID }) else {
                throw Grammar.ValidationError(path: path + ["cellID"], reason: "cell does not belong to the selected entry")
            }
            if cell.availability == .unavailable {
                throw Grammar.ValidationError(path: path + ["cellID"], reason: "the exception requires an available cell")
            }
            guard let rule = realizationRules[exception.ruleID] else {
                throw Grammar.ValidationError(path: path + ["ruleID"], reason: "unknown realization rule `\(exception.ruleID)`")
            }
            if let allowed = rule.entryIDs, !allowed.contains(entry.id) {
                throw Grammar.ValidationError(path: path + ["entryID"], reason: "the realization rule excludes this entry")
            }
            guard cell.formIDs.contains(exception.formID), let form = entry.forms.first(where: { $0.id == exception.formID }) else {
                throw Grammar.ValidationError(path: path + ["formID"], reason: "the selected cell does not link this form")
            }
            try validateExceptionScope(rule.scopeValues, cell: cell, form: form, path: path)
        }
    }
}

private extension WordStructure {
    func hasCompleteEvidence(_ form: WordForm, cell: WordEntry.ParadigmCell, scope: [String: String]) -> Bool {
        if !scope.allSatisfy({ category, expected in
            cell.values[category] == expected || form.features[category]?.value == .specified(expected)
        }) { return false }
        // A cell can supply a value, while any required expression link must already be on the form.
        return (try? grammar.validateExpressions(in: form, path: ["features"], allowsIncomplete: false)) != nil
    }

    func validateExceptionScope(
        _ scope: [String: String], cell: WordEntry.ParadigmCell, form: WordForm, path: [String]
    ) throws {
        if let category = cell.values.keys.sorted().first(where: { scope[$0] != nil && scope[$0] != cell.values[$0] }) {
            throw Grammar.ValidationError(path: path + ["cellID"], reason: "cell value conflicts with rule condition `\(category)`")
        }
        if let category = Self.conflictWithCell(form.features, values: scope) {
            throw Grammar.ValidationError(path: path + ["formID"], reason: "form value conflicts with rule condition `\(category)`")
        }
        let recorded = Self.constrainFeatures(form.features, with: cell.values)
        let constrained = Self.constrainFeatures(recorded, with: scope)
        if constrained == recorded { return }
        // Check whether the missing conditions can coexist with the stored analysis without filling them in.
        let candidate = WordForm(id: form.id, features: constrained, morphemes: form.morphemes)
        do {
            try grammar.validateExpressions(in: candidate, path: path + ["ruleID"])
        } catch let error as Grammar.ValidationError {
            throw Grammar.ValidationError(path: path + ["ruleID"], reason: "rule scope conflicts with stored expression: \(error.reason)")
        }
    }
}
