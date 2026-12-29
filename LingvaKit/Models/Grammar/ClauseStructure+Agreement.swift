public extension ClauseStructure {
    /// Checks the selected construction against the supplied predicate and argument features.
    func checkAgreement(in reading: ClauseReading, clauseID: String) throws -> AgreementCheck {
        let evidence = try validatedReadingEvidence(in: reading)
        return try agreementCheck(in: reading, clauseID: clauseID, wordValues: evidence.wordValues)
    }

    /// Checks agreement on a reading with validated whole-form positions and detailed spans.
    func checkAgreementWithCoverage(
        in reading: ClauseReading, clauseID: String, language: Language, wholeForms: [WordStructure.WholeFormCoverage]
    ) throws -> AgreementCheck {
        let evidence = try validatedReadingEvidence(in: reading, language: language, wholeForms: wholeForms)
        return try agreementCheck(in: reading, clauseID: clauseID, wordValues: evidence.wordValues)
    }
}

extension ClauseStructure {
    func agreementCheck(
        for clause: ClauseReading.Clause, wordValues: [String: [String: PreparedGrammaticalReading.Feature.Value]]
    ) -> AgreementCheck {
        guard let constructionID = clause.constructionID else {
            return AgreementCheck(outcome: .insufficientInformation)
        }
        guard let agreement = constructions.first(where: { $0.id == constructionID })?.agreement else {
            return AgreementCheck(outcome: .notApplicable)
        }
        let target = wordValues[clause.predicateWordID, default: [:]]
        switch Self.selectController(for: clause, agreement: agreement, wordValues: wordValues) {
        case .unresolved:
            return AgreementCheck(outcome: .insufficientInformation)
        case .ineligible:
            guard let defaults = agreement.defaultValues else { return AgreementCheck(outcome: .notApplicable) }
            return Self.compare(target, with: defaults, categories: agreement.categories, source: .defaultValues)
        case let .eligible(id, features):
            let expected = agreement.categories.reduce(into: [String: String]()) { result, category in
                switch features[category] {
                case let .specified(value): result[category] = value
                case .unknown, .inapplicable, nil: break
                }
            }
            if agreement.categories.contains(where: { features[$0] == .inapplicable }) {
                return AgreementCheck(outcome: .conflicts, source: .argument(id), expected: expected)
            }
            return Self.compare(target, with: expected, categories: agreement.categories, source: .argument(id))
        }
    }
}

private extension ClauseStructure {
    enum Selection {
        case eligible(String, [String: PreparedGrammaticalReading.Feature.Value])
        case ineligible
        case unresolved
    }

    static func compare(
        _ supplied: [String: PreparedGrammaticalReading.Feature.Value], with expected: [String: String],
        categories: Set<String>, source: AgreementCheck.Source
    ) -> AgreementCheck {
        let outcomes = expected.map { category, value -> AgreementCheck.Outcome in
            switch supplied[category] {
            case let .specified(actual): actual == value ? .fits : .conflicts
            case .inapplicable: .conflicts
            case .unknown, nil: .insufficientInformation
            }
        }
        if categories.contains(where: { supplied[$0] == .inapplicable }) || outcomes.contains(.conflicts) {
            return AgreementCheck(outcome: .conflicts, source: source, expected: expected)
        }
        let complete = expected.count == categories.count && !outcomes.contains(.insufficientInformation)
        return AgreementCheck(outcome: complete ? .fits : .insufficientInformation, source: source, expected: expected)
    }

    static func features(
        of argument: ClauseReading.Argument, wordValues: [String: [String: PreparedGrammaticalReading.Feature.Value]]
    ) -> [String: PreparedGrammaticalReading.Feature.Value] {
        switch argument.realization {
        case let .overt(.word(id)): wordValues[id, default: [:]]
        case .overt(.phrase), .unknown, .unexpressed: argument.features
        }
    }

    static func selectController(
        for clause: ClauseReading.Clause, agreement: Agreement,
        wordValues: [String: [String: PreparedGrammaticalReading.Feature.Value]]
    ) -> Selection {
        if agreement.controllers.isEmpty { return .ineligible }
        // A partial argument list may omit another candidate of any listed relation.
        if !clause.argumentsComplete { return .unresolved }
        let arguments = Dictionary(grouping: clause.arguments, by: \.relationID)
        return agreement.controllers.lazy.map { controller -> Selection in
            guard let candidates = arguments[controller.relationID] else { return .ineligible }
            let matches = candidates.compactMap { candidate -> Selection? in
                let values = features(of: candidate, wordValues: wordValues)
                let conditions = controller.when.map { category, expected -> Bool? in
                    switch values[category] {
                    case let .specified(value): value == expected
                    case .inapplicable: false
                    case .unknown, nil: nil
                    }
                }
                if conditions.contains(false) { return nil }
                if conditions.contains(nil) { return .unresolved }
                return .eligible(candidate.id, values)
            }
            if matches.count > 1 { return .unresolved }
            return matches.first ?? .ineligible
        }.first { selection in
            switch selection {
            case .eligible, .unresolved: true
            case .ineligible: false
            }
        } ?? .ineligible
    }

    func agreementCheck(
        in reading: ClauseReading, clauseID: String, wordValues: [String: [String: PreparedGrammaticalReading.Feature.Value]]
    ) throws -> AgreementCheck {
        guard let clause = reading.clauses.first(where: { $0.id == clauseID }) else {
            throw Grammar.ValidationError(path: ["clauseID"], reason: "unknown clause `\(clauseID)`")
        }
        return agreementCheck(for: clause, wordValues: wordValues)
    }
}
