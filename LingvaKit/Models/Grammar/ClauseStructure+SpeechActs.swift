public extension ClauseStructure {
    /// Resolves one optional primary act per clause of a detailed reading, in reading order.
    func resolveSpeechActs(_ assignments: [SpeechAct.Assignment], in reading: ClauseReading) throws -> [SpeechAct] {
        let evidence = try validatedReadingEvidence(in: reading)
        let constructions = try selectedConstructionChecks(in: reading, evidence: evidence)
        return try Self.resolveValidatedSpeechActs(assignments, in: reading, constructions: constructions)
    }

    /// Resolves primary acts on a reading with validated detailed and whole-form coverage.
    func resolveSpeechActs(
        _ assignments: [SpeechAct.Assignment], in reading: ClauseReading,
        language: Language, wholeForms: [WordStructure.WholeFormCoverage]
    ) throws -> [SpeechAct] {
        let evidence = try validatedReadingEvidence(in: reading, language: language, wholeForms: wholeForms)
        let constructions = try selectedConstructionChecks(in: reading, evidence: evidence)
        return try Self.resolveValidatedSpeechActs(assignments, in: reading, constructions: constructions)
    }
}

extension ClauseStructure {
    static func resolveValidatedSpeechActs(
        _ assignments: [SpeechAct.Assignment], in reading: ClauseReading, constructions: [SelectedConstructionCheck]
    ) throws -> [SpeechAct] {
        let constructionByClause = Dictionary(uniqueKeysWithValues: constructions.map { ($0.selection.assignment.clauseID, $0) })
        let clauseIDs = Set(reading.clauses.map(\.id))
        var acts: [String: SpeechAct.Kind] = [:]
        try assignments.enumerated().forEach { index, assignment in
            let path = ["speechActs", String(index)]
            let id = assignment.clauseID
            if !clauseIDs.contains(id) {
                throw Grammar.ValidationError(path: path + ["clauseID"], reason: "unknown clause `\(id)`")
            }
            if acts[id] != nil {
                throw Grammar.ValidationError(path: path + ["clauseID"], reason: "duplicate primary speech act for clause `\(id)`")
            }
            if assignment.primary.rawValue.isEmpty {
                throw Grammar.ValidationError(path: path + ["primary"], reason: "empty primary speech act ID")
            }
            acts[id] = assignment.primary
        }
        return reading.clauses.map { clause in
            .init(clause: clause, construction: constructionByClause[clause.id], primary: acts[clause.id])
        }
    }
}
