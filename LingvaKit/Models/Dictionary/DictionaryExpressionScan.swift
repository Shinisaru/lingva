/// Reads the expression selections of the already validated description.
struct DictionaryExpressionScan {
    private struct UseAddress: Hashable {
        let clauseID: String
        let useID: String
    }

    private let clauses: ClauseStructure?
    private let declarations: [String: MultiwordExpression]
    private let interpretations: [String: [(offset: Int, element: ClauseReading)]]

    init(description: LanguageDescription) {
        self.clauses = description.clauses
        self.declarations = Dictionary(uniqueKeysWithValues: (description.clauses?.expressions ?? []).map { ($0.id, $0) })
        self.interpretations = Dictionary(grouping: description.clauseReadings.enumerated().filter {
            !$0.element.expressionUses.isEmpty
        }, by: \.element.grammarReading.id)
    }

    func hasUses(for readingID: String) -> Bool {
        interpretations[readingID] != nil
    }

    func inspections(
        for entryID: String, matches: [LanguageDescription.DictionaryReadingMatch]
    ) -> [LanguageDescription.DictionaryExpressionInspection] {
        let ordered = matches.flatMap(\.expressionUses).sorted { $0.interpretationIndex < $1.interpretationIndex }
        let usesByExpression = Dictionary(grouping: ordered, by: \.resolvedUse.use.expressionID)
        return (clauses?.expressions ?? []).compactMap { declaration in
            guard declaration.components.contains(where: { $0.entryID == entryID }) else { return nil }
            return .init(declaration: declaration, uses: usesByExpression[declaration.id, default: []])
        }
    }

    func recordedUses(
        for reading: PreparedGrammaticalReading, wordUses: [LanguageDescription.DictionaryWordUse],
        wholeForms: [WordStructure.WholeFormCoverage], entryID: String?, entriesByID: [String: WordEntry]
    ) -> [LanguageDescription.DictionaryExpressionUse] {
        guard let clauses, let selected = interpretations[reading.id] else { return [] }
        let overtWords = Set(reading.morphemes.map(\.grammaticalWordID)).union(wholeForms.map(\.grammaticalWordID))
        let words = Dictionary(uniqueKeysWithValues: wordUses.map { ($0.word.id, $0) })
        return selected.flatMap { index, interpretation in
            do {
                let uses = try clauses.resolveIndexedExpressionUses(
                    interpretation.expressionUses, expressions: declarations, in: interpretation,
                    overtWords: overtWords, at: ["expressionUses"]
                )
                let events = try clauses.resolveValidatedEventBindings(
                    interpretation.eventBindings, in: interpretation, expressions: uses, entriesByID: entriesByID
                )
                let eventsByUse = expressionEventsByUse(events)
                return uses.compactMap { use -> LanguageDescription.DictionaryExpressionUse? in
                    let components = use.components.compactMap { words[$0.word.id] }
                    guard entryID == nil || components.contains(where: { $0.entryID == entryID }) else { return nil }
                    let address = UseAddress(clauseID: use.clause.id, useID: use.use.id)
                    return .init(readingID: reading.id, interpretationIndex: index, resolvedUse: use,
                                 componentUses: components, eventMeanings: eventsByUse[address, default: []])
                }
            } catch {
                assertionFailure("A validated expression selection failed to resolve: \(error)")
                return []
            }
        }
    }
}

private extension DictionaryExpressionScan {
    private func expressionEventsByUse(_ meanings: [EventMeaning]) -> [UseAddress: [EventMeaning]] {
        meanings.reduce(into: [:]) { index, meaning in
            switch meaning.predicate {
            case let .expression(use):
                index[.init(clauseID: use.clause.id, useID: use.use.id), default: []].append(meaning)
            case .word:
                break
            }
        }
    }
}
