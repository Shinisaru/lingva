public extension ClauseStructure {
    /// Resolves one optional primary act per clause of a detailed reading, in reading order.
    func resolveSpeechActs(_ assignments: [SpeechAct.Assignment], in reading: ClauseReading) throws -> [SpeechAct] {
        let evidence = try validatedReadingEvidence(in: reading)
        return try resolveSpeechActs(assignments, in: reading, evidence: evidence)
    }

    /// Resolves primary acts on a reading with validated detailed and whole-form coverage.
    func resolveSpeechActs(
        _ assignments: [SpeechAct.Assignment], in reading: ClauseReading,
        language: Language, wholeForms: [WordStructure.WholeFormCoverage]
    ) throws -> [SpeechAct] {
        let evidence = try validatedReadingEvidence(in: reading, language: language, wholeForms: wholeForms)
        return try resolveSpeechActs(assignments, in: reading, evidence: evidence)
    }
}

private extension ClauseStructure {
    func resolveSpeechActs(
        _ assignments: [SpeechAct.Assignment], in reading: ClauseReading, evidence: ReadingEvidence
    ) throws -> [SpeechAct] {
        let constructions = try selectedConstructionChecks(in: reading, evidence: evidence)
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
