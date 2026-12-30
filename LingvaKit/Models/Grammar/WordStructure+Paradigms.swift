public extension WordStructure {
    struct ParadigmInspection: Equatable, Sendable {
        public let candidates: [WordEntry.ParadigmCell]
        public let entry: WordEntry?
        public let evidence: [String: FeatureEvidence]
        public let formID: String?
        public let selectedCell: WordEntry.ParadigmCell?
        public let wordID: String

        public init(
            wordID: String, entry: WordEntry?, formID: String?, selectedCell: WordEntry.ParadigmCell?,
            candidates: [WordEntry.ParadigmCell], evidence: [String: FeatureEvidence]
        ) {
            self.candidates = candidates
            self.entry = entry
            self.evidence = evidence
            self.formID = formID
            self.selectedCell = selectedCell
            self.wordID = wordID
        }
    }

    /// Reports compatible recorded cells. Even a single candidate does not become a selection.
    func inspectParadigm(on wordID: String, in reading: PreparedGrammaticalReading) throws -> ParadigmInspection {
        try validate(reading)
        return try paradigmInspection(on: wordID, in: reading, wholeFormIndices: nil)
    }

    /// Reports compatible cells after validating detailed spans and explicit whole-form claims against the language.
    /// Coverage supplies spoken positions. Only an explicit cell reference selects a cell.
    func inspectParadigmWithCoverage(
        on wordID: String, in reading: PreparedGrammaticalReading, language: Language, wholeForms: [WholeFormCoverage]
    ) throws -> ParadigmInspection {
        let coverage = try validatedWholeForms(in: reading, language: language, wholeForms: wholeForms)
        return try paradigmInspection(on: wordID, in: reading, wholeFormIndices: coverage.positionsByWord[wordID])
    }
}

extension WordStructure {
    static func conflictWithCell(_ features: [String: PreparedGrammaticalReading.Feature], values: [String: String]) -> String? {
        values.keys.sorted().first { category in
            guard let value = features[category]?.value, value != .unknown, let expected = values[category] else { return false }
            return value != .specified(expected)
        }
    }

    static func constrainFeatures(
        _ features: [String: PreparedGrammaticalReading.Feature], with values: [String: String]
    ) -> [String: PreparedGrammaticalReading.Feature] {
        values.reduce(into: features) { combined, assignment in
            let existing = combined[assignment.key]
            if existing == nil || existing?.value == .unknown {
                combined[assignment.key] = .init(value: .specified(assignment.value), realization: existing?.realization ?? .unasserted)
            }
        }
    }

    func selectedCell(
        for word: PreparedGrammaticalReading.Word, on entry: WordEntry, path: [String]
    ) throws -> WordEntry.ParadigmCell? {
        guard let reference = word.lexicalReference, let id = reference.cellID else { return nil }
        let cellPath = path + ["lexicalReference", "cellID"]
        guard let cell = entry.paradigm?.first(where: { $0.id == id }) else {
            throw Grammar.ValidationError(path: cellPath, reason: "cell does not belong to the selected entry")
        }
        if cell.availability == .unavailable {
            throw Grammar.ValidationError(path: cellPath, reason: "the selected paradigm cell is unavailable")
        }
        if let category = Self.conflictWithCell(word.features, values: cell.values) {
            throw Grammar.ValidationError(path: path + ["features", category, "value"],
                                          reason: "value conflicts with the selected paradigm cell")
        }
        return cell
    }

    func validateParadigm(_ entry: WordEntry, path: [String]) throws {
        guard let cells = entry.paradigm else { return }
        let forms = Dictionary(uniqueKeysWithValues: entry.forms.map { ($0.id, $0) })
        var seenIDs: Set<String> = []
        var seenBundles: Set<[String: String]> = []
        try cells.enumerated().forEach { index, cell in
            let field = path + ["paradigm", String(index)]
            if cell.id.isEmpty {
                throw Grammar.ValidationError(path: field + ["id"], reason: "empty paradigm cell ID")
            }
            if !seenIDs.insert(cell.id).inserted {
                throw Grammar.ValidationError(path: field + ["id"], reason: "duplicate paradigm cell ID")
            }
            if cell.values.isEmpty {
                throw Grammar.ValidationError(path: field + ["values"], reason: "a paradigm cell requires a nonempty bundle")
            }
            try cell.values.sorted { $0.key < $1.key }.forEach { category, value in
                let field = field + ["values", category]
                guard let declared = grammar.categories[category] else {
                    throw Grammar.ValidationError(path: field, reason: "unknown grammatical category `\(category)`")
                }
                if !declared.contains(value) {
                    throw Grammar.ValidationError(path: field, reason: "unknown value `\(value)` for category `\(category)`")
                }
            }
            if !seenBundles.insert(cell.values).inserted {
                throw Grammar.ValidationError(path: field + ["values"], reason: "duplicate paradigm bundle on the entry")
            }
            if cell.availability == .unavailable && !cell.formIDs.isEmpty {
                throw Grammar.ValidationError(path: field + ["formIDs"], reason: "an unavailable cell cannot link forms")
            }
            var seenForms: Set<String> = []
            try cell.formIDs.enumerated().forEach { formIndex, id in
                let link = field + ["formIDs", String(formIndex)]
                if !seenForms.insert(id).inserted {
                    throw Grammar.ValidationError(path: link, reason: "duplicate form link on the cell")
                }
                guard let form = forms[id] else {
                    throw Grammar.ValidationError(path: link, reason: "form does not belong to the cell's entry")
                }
                try validateCellForm(cell, form: form, path: link)
            }
        }
    }
}

private extension WordStructure {
    func isCompatible(
        _ cell: WordEntry.ParadigmCell, with word: PreparedGrammaticalReading.Word, form: WordForm?,
        occurrences: [PreparedGrammaticalReading.MorphemeOccurrence], reading: PreparedGrammaticalReading,
        wordIndex: Int, wholeFormIndices: [Int]?
    ) -> Bool {
        if cell.availability == .unavailable || Self.conflictWithCell(word.features, values: cell.values) != nil { return false }
        guard let form else { return true }
        if !cell.formIDs.contains(form.id) { return false }
        return cellCandidateFits(cell, form: form, on: word, occurrences: occurrences, phrase: reading.phrase,
                                 path: ["words", String(wordIndex)], phonologicalWordIndices: wholeFormIndices)
    }

    func paradigmInspection(
        on wordID: String, in reading: PreparedGrammaticalReading, wholeFormIndices: [Int]?
    ) throws -> ParadigmInspection {
        guard let index = reading.words.firstIndex(where: { $0.id == wordID }) else {
            throw Grammar.ValidationError(path: ["wordID"], reason: "unknown grammatical word `\(wordID)`")
        }
        let word = reading.words[index]
        let site = try featureSite(wordID, in: reading, path: ["wordID"])
        let cells = site.entry?.paradigm ?? []
        let selected = site.cell?.definition
        let candidates: [WordEntry.ParadigmCell]
        if let selected {
            candidates = [selected]
        } else {
            let occurrences = reading.morphemes.filter { $0.grammaticalWordID == wordID }
            candidates = cells.filter { cell in
                isCompatible(cell, with: word, form: site.form?.definition, occurrences: occurrences, reading: reading,
                             wordIndex: index, wholeFormIndices: wholeFormIndices)
            }
        }
        let categories = site.categories.union(cells.flatMap { $0.values.keys })
        let evidence = Dictionary(uniqueKeysWithValues: categories.map { ($0, site.evidence($0)) })
        return .init(wordID: wordID, entry: site.entry, formID: site.formID, selectedCell: selected,
                     candidates: candidates, evidence: evidence)
    }

    func validateCellForm(_ cell: WordEntry.ParadigmCell, form: WordForm, path: [String]) throws {
        if let category = Self.conflictWithCell(form.features, values: cell.values) {
            throw Grammar.ValidationError(path: path, reason: "linked form contradicts the cell value for `\(category)`")
        }
        let constrained = Self.constrainFeatures(form.features, with: cell.values)
        do {
            try grammar.validateExpressions(in: WordForm(id: form.id, features: constrained, morphemes: form.morphemes), path: path)
        } catch let error as Grammar.ValidationError {
            throw Grammar.ValidationError(path: path, reason: "linked form cannot express the cell bundle: \(error.reason)")
        }
    }
}
