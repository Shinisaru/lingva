public extension WordStructure {
    /// An overt marker declared on the form, with no identified occurrence in the reading.
    struct FormMorphemeEvidence: Equatable, Sendable {
        public let localID: String
        public let morphemeID: String
        /// Coordinates of the morpheme declaration in the word structure.
        public let path: [String]

        public init(localID: String, morphemeID: String, path: [String]) {
            self.localID = localID
            self.morphemeID = morphemeID
            self.path = path
        }
    }

    /// What an explicitly linked occurrence contributes in the supplied reading.
    struct OvertEvidence: Equatable, Sendable {
        public let morphemeID: String
        public let occurrenceID: String
        /// Coordinates of the occurrence in the supplied reading.
        public let path: [String]
        public let phonemeIDs: [Phoneme.ID]
        /// The occurrence's own spans in phrase order.
        public let spans: [PreparedGrammaticalReading.Span]

        public init(
            occurrenceID: String, morphemeID: String, path: [String], phonemeIDs: [Phoneme.ID],
            spans: [PreparedGrammaticalReading.Span]
        ) {
            self.morphemeID = morphemeID
            self.occurrenceID = occurrenceID
            self.path = path
            self.phonemeIDs = phonemeIDs
            self.spans = spans
        }
    }

    struct RealizationCheck: Equatable, Sendable {
        public enum Observation: Equatable, Sendable {
            case overt(OvertEvidence)
            /// The form records an overt marker. The reading leaves its occurrence unresolved.
            case unlinkedOvert(FormMorphemeEvidence)
            case unresolved
            case zero
        }

        public typealias Outcome = FeatureCheck.Outcome

        public enum Reason: Equatable, Sendable {
            case conditionMismatch
            case entryExcluded
            case expressionMismatch
            case matches
            case morphemeMismatch
            case phonemeMismatch
            case unlinkedOvert
            case unresolvedExpression
            case unresolvedScope
        }

        public let cellID: String?
        /// Includes the target category and any additional conditions, sorted by category.
        public let conditions: [FeatureMatch]
        public let entryID: String?
        public let entryIDs: Set<String>?
        public let expected: RealizationRule.Expectation
        public let formID: String?
        /// Nil when applicability has yet to be established or the rule is outside scope.
        public let observed: Observation?
        public let outcome: Outcome
        public let readingID: String
        public let reason: Reason
        public let ruleID: String
        public let target: FeatureEvidence
        public let wordID: String

        public init(
            ruleID: String, wordID: String, readingID: String, entryID: String?, cellID: String?, formID: String?,
            entryIDs: Set<String>?, conditions: [FeatureMatch], target: FeatureEvidence, expected: RealizationRule.Expectation,
            observed: Observation?, reason: Reason, outcome: Outcome
        ) {
            self.cellID = cellID
            self.conditions = conditions
            self.entryID = entryID
            self.entryIDs = entryIDs
            self.expected = expected
            self.formID = formID
            self.observed = observed
            self.outcome = outcome
            self.readingID = readingID
            self.reason = reason
            self.ruleID = ruleID
            self.target = target
            self.wordID = wordID
        }
    }

    struct RealizationRule: Equatable, Identifiable, Sendable {
        public enum Expectation: Equatable, Sendable {
            case overt(phonemeIDs: [Phoneme.ID], morphemeID: String? = nil)
            case zero
        }

        public let category: String
        public let entryIDs: Set<String>?
        public let expected: Expectation
        public let id: String
        public let value: String
        public let when: [String: String]

        public init(
            id: String, category: String, value: String, entryIDs: Set<String>? = nil,
            when: [String: String] = [:], expected: Expectation
        ) {
            self.category = category
            self.entryIDs = entryIDs
            self.expected = expected
            self.id = id
            self.value = value
            self.when = when
        }
    }

    /// Checks one named rule against the supplied word and its validated phonological projection.
    func checkRealization(
        ruleID: String, on wordID: String, in reading: PreparedGrammaticalReading, using language: Language
    ) throws -> RealizationCheck {
        let projection = try project(reading, in: language)
        guard let rule = realizationRules[ruleID] else {
            throw Grammar.ValidationError(path: ["ruleID"], reason: "unknown realization rule `\(ruleID)`")
        }
        try validateRealizationBinding(to: language)
        let site = try featureSite(wordID, in: reading, path: ["wordID"])
        let conditions = rule.scopeValues.sorted { $0.key < $1.key }.map { category, value in
            Self.featureMatch(site.evidence(category), allowed: [value], outsideScopeOnMismatch: true)
        }
        let target = site.evidence(rule.category)
        let entryScope = Self.realizationEntryScope(site.entry?.id, allowed: rule.entryIDs)

        func result(
            _ outcome: RealizationCheck.Outcome, reason: RealizationCheck.Reason, observed: RealizationCheck.Observation? = nil
        ) -> RealizationCheck {
            .init(ruleID: ruleID, wordID: wordID, readingID: reading.id, entryID: site.entry?.id,
                  cellID: site.cell?.definition.id, formID: site.formID, entryIDs: rule.entryIDs, conditions: conditions,
                  target: target, expected: rule.expected, observed: observed, reason: reason, outcome: outcome)
        }

        if entryScope == .notApplicable { return result(.notApplicable, reason: .entryExcluded) }
        if conditions.contains(where: { $0.outcome == .notApplicable }) {
            return result(.notApplicable, reason: .conditionMismatch)
        }
        if entryScope == .insufficientInformation || conditions.contains(where: { $0.outcome == .insufficientInformation }) {
            return result(.insufficientInformation, reason: .unresolvedScope)
        }
        let observed = try Self.observeRealization(target, form: site.form, in: projection, using: language)
        let (outcome, reason) = Self.compareRealization(rule.expected, observed: observed)
        return result(outcome, reason: reason, observed: observed)
    }
}

public extension WordStructure.RealizationCheck {
    /// Coordinates of the named rule in the word structure.
    var rulePath: [String] { ["realizationRules", ruleID] }
}

extension WordStructure {
    static func indexRealizationRules(_ rules: [RealizationRule]) throws -> [String: RealizationRule] {
        try rules.enumerated().reduce(into: [:]) { index, item in
            let (offset, rule) = item
            let path = ["realizationRules", String(offset), "id"]
            if rule.id.isEmpty {
                throw Grammar.ValidationError(path: path, reason: "empty realization rule ID")
            }
            if index.updateValue(rule, forKey: rule.id) != nil {
                throw Grammar.ValidationError(path: path, reason: "duplicate realization rule ID `\(rule.id)`")
            }
        }
    }

    func validateRealizationBinding(to language: Language) throws {
        try realizationRules.values.sorted { $0.id < $1.id }.forEach { rule in
            switch rule.expected {
            case let .overt(ids, _):
                if let missing = ids.enumerated().first(where: { language.phonology.phonemes[$0.element] == nil }) {
                    throw Grammar.ValidationError(
                        path: ["realizationRules", rule.id, "expected", "phonemeIDs", String(missing.offset)],
                        reason: "unknown underlying phoneme `\(missing.element)`"
                    )
                }
            case .zero:
                break
            }
        }
    }

    func validateRealizationRules(_ rules: [RealizationRule]) throws {
        if rules.isEmpty { return }
        let entryIDs = Set(entries.map(\.id))
        try rules.enumerated().forEach { index, rule in
            let path = ["realizationRules", String(index)]
            let values = try localFeatureValues(rule.category, at: path + ["category"])
            if !values.contains(rule.value) {
                throw Grammar.ValidationError(path: path + ["value"], reason: "undeclared value `\(rule.value)`")
            }
            if let restricted = rule.entryIDs {
                if restricted.isEmpty {
                    throw Grammar.ValidationError(path: path + ["entryIDs"], reason: "entry restriction requires at least one entry")
                }
                if let unknown = restricted.subtracting(entryIDs).min() {
                    throw Grammar.ValidationError(path: path + ["entryIDs"], reason: "unknown entry `\(unknown)`")
                }
            }
            try rule.when.sorted { $0.key < $1.key }.forEach { category, value in
                let field = path + ["when", category]
                let declared = try localFeatureValues(category, at: field)
                if !declared.contains(value) {
                    throw Grammar.ValidationError(path: field, reason: "undeclared value `\(value)`")
                }
                if category == rule.category && value != rule.value {
                    throw Grammar.ValidationError(path: field, reason: "condition contradicts the realization rule's target")
                }
            }
            switch rule.expected {
            case let .overt(ids, morphemeID):
                if ids.isEmpty {
                    throw Grammar.ValidationError(
                        path: path + ["expected", "phonemeIDs"], reason: "an overt marker requires at least one underlying phoneme"
                    )
                }
                if let empty = ids.firstIndex(where: \.isEmpty) {
                    throw Grammar.ValidationError(
                        path: path + ["expected", "phonemeIDs", String(empty)], reason: "empty underlying phoneme ID"
                    )
                }
                if let morphemeID, grammar.morphemes[morphemeID] == nil {
                    throw Grammar.ValidationError(path: path + ["expected", "morphemeID"], reason: "unknown morpheme `\(morphemeID)`")
                }
            case .zero:
                break
            }
        }
    }
}

extension WordStructure.RealizationRule {
    var scopeValues: [String: String] {
        var scope = when
        scope[category] = value
        return scope
    }
}

private extension WordStructure {
    static func compareRealization(
        _ expected: RealizationRule.Expectation, observed: RealizationCheck.Observation
    ) -> (RealizationCheck.Outcome, RealizationCheck.Reason) {
        switch (expected, observed) {
        case (_, .unresolved):
            return (.insufficientInformation, .unresolvedExpression)
        case let (.overt(_, morphemeID), .unlinkedOvert(marker)):
            if let morphemeID, morphemeID != marker.morphemeID { return (.conflicts, .morphemeMismatch) }
            return (.insufficientInformation, .unlinkedOvert)
        case (.zero, .unlinkedOvert), (.zero, .overt), (.overt, .zero):
            return (.conflicts, .expressionMismatch)
        case (.zero, .zero):
            return (.fits, .matches)
        case let (.overt(ids, morphemeID), .overt(material)):
            if let morphemeID, morphemeID != material.morphemeID { return (.conflicts, .morphemeMismatch) }
            if ids != material.phonemeIDs { return (.conflicts, .phonemeMismatch) }
            return (.fits, .matches)
        }
    }

    static func observeRealization(
        _ target: FeatureEvidence, form: FeatureSite.Form?, in projection: Grammar.Projection, using language: Language
    ) throws -> RealizationCheck.Observation {
        switch target.occurrence.feature?.realization {
        case let .morpheme(id):
            return .overt(try overtMaterial(id, at: target.occurrence.path + ["realization"], in: projection, using: language))
        case .zero:
            return .zero
        case .unasserted, .none:
            guard let form else { return .unresolved }
            let category = target.endpoint.category
            switch form.definition.features[category]?.realization {
            case let .morpheme(id):
                guard let morphemes = form.definition.morphemes,
                      let index = morphemes.firstIndex(where: { $0.id == id }) else {
                    throw Grammar.ValidationError(
                        path: form.path + ["features", category, "realization"], reason: "unknown form-local morpheme `\(id)`"
                    )
                }
                return .unlinkedOvert(.init(localID: id, morphemeID: morphemes[index].morphemeID,
                                           path: form.path + ["morphemes", String(index)]))
            case .zero: return .zero
            case .unasserted, .none: return .unresolved
            }
        }
    }

    static func overtMaterial(
        _ id: String, at path: [String], in projection: Grammar.Projection, using language: Language
    ) throws -> OvertEvidence {
        guard let index = projection.overlayIndex(for: id),
              let authoredIndex = projection.reading.morphemes.firstIndex(where: { $0.id == id }) else {
            throw Grammar.ValidationError(path: path, reason: "unknown projected occurrence `\(id)`")
        }
        let occurrence = projection.analysis.morphemes[index]
        let spansByWord = Dictionary(grouping: occurrence.spans, by: \.wordIndex)
        let phonemes = try spansByWord.sorted { $0.key < $1.key }.flatMap { wordIndex, spans in
            let formID = projection.analysis.phrase.forms[wordIndex]
            guard let form = language.phonologicalForms[formID] else {
                throw Grammar.ValidationError(path: ["phrase", "forms", String(wordIndex)], reason: "unknown phonological form `\(formID)`")
            }
            let underlying = form.syllables.flatMap { $0.onset + $0.nucleus + $0.coda }
            return spans.flatMap { underlying[$0.segments] }
        }
        return .init(occurrenceID: id, morphemeID: occurrence.morphemeID, path: ["morphemes", String(authoredIndex)],
                     phonemeIDs: phonemes, spans: occurrence.spans.map { .init(wordIndex: $0.wordIndex, segments: $0.segments) })
    }

    static func realizationEntryScope(_ entryID: String?, allowed: Set<String>?) -> RealizationCheck.Outcome {
        guard let allowed else { return .fits }
        guard let entryID else { return .insufficientInformation }
        return allowed.contains(entryID) ? .fits : .notApplicable
    }
}
