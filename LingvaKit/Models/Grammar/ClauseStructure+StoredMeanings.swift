extension ClauseStructure {
    /// Indexes the validated declarations and vocabulary once for the description's interpretations.
    struct StoredMeaningIndex {
        let entries: [String: WordEntry]
        let expressions: [String: MultiwordExpression]

        init(_ clauses: ClauseStructure) {
            entries = Dictionary(uniqueKeysWithValues: clauses.words.entries.map { ($0.id, $0) })
            expressions = Dictionary(uniqueKeysWithValues: clauses.expressions.map { ($0.id, $0) })
        }
    }

    func resolveStoredMeanings(
        in reading: ClauseReading, evidence: ReadingEvidence, index: StoredMeaningIndex
    ) throws -> ClauseReading.ResolvedMeanings {
        let expressions = try resolveIndexedExpressionUses(
            reading.expressionUses, expressions: index.expressions, in: reading, overtWords: evidence.overtWords, at: ["expressionUses"]
        )
        let events = try resolveValidatedEventBindings(reading.eventBindings, in: reading, expressions: expressions, entriesByID: index.entries)
        return .init(expressionUses: expressions, eventMeanings: events)
    }
}

extension ClauseReading {
    var hasMeaningSelections: Bool {
        !expressionUses.isEmpty || !eventBindings.isEmpty
    }
}
