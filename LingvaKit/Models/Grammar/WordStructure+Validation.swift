extension WordStructure {
    func cellCandidateFits(
        _ cell: WordEntry.ParadigmCell, form: WordForm, on word: PreparedGrammaticalReading.Word,
        occurrences: [PreparedGrammaticalReading.MorphemeOccurrence], phrase: PhonologicalPhrase, path: [String],
        phonologicalWordIndices: [Int]?
    ) -> Bool {
        do {
            try validateReference(form, on: word, occurrences: occurrences, phrase: phrase, path: path,
                                  cellValues: cell.values, phonologicalWordIndices: phonologicalWordIndices)
            return true
        } catch {
            return false
        }
    }

    func validateDeclarations() throws {
        let entryIDs = try Self.checkedIDs(entries.map(\.id), path: ["entries"])
        _ = try Self.checkedIDs(patterns.map(\.id), path: ["patterns"])
        _ = try Self.checkedIDs(exceptions.map(\.id), path: ["exceptions"])
        try entries.enumerated().forEach { index, entry in
            let path = ["entries", String(index)]
            _ = try Self.checkedIDs(entry.senses.map(\.id), path: path + ["senses"])
            try entry.senses.enumerated().forEach { senseIndex, sense in
                if sense.gloss.isEmpty {
                    throw Grammar.ValidationError(path: path + ["senses", String(senseIndex), "gloss"], reason: "empty sense gloss")
                }
            }
            _ = try Self.checkedIDs(entry.forms.map(\.id), path: path + ["forms"])
            try entry.forms.enumerated().forEach { formIndex, form in
                try validateForm(form, path: path + ["forms", String(formIndex)])
            }
            try validateParadigm(entry, path: path)
        }
        try patterns.enumerated().forEach { index, pattern in
            let path = ["patterns", String(index)]
            if let unknown = pattern.entryIDs?.subtracting(entryIDs).min() {
                throw Grammar.ValidationError(path: path + ["entryIDs"], reason: "unknown entry `\(unknown)`")
            }
            let (first, second) = pattern.order.morphemeIDs
            if first == second {
                throw Grammar.ValidationError(path: path + ["order"], reason: "an order requires two distinct morphemes")
            }
            if let unknown = [first, second].first(where: { grammar.morphemes[$0] == nil }) {
                throw Grammar.ValidationError(path: path + ["order"], reason: "unknown morpheme `\(unknown)`")
            }
            try pattern.when.sorted(by: { $0.key < $1.key }).forEach { category, value in
                try validateValue(.specified(value), for: category, path: path + ["when", category])
            }
        }
        let entriesByID = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        let patternsByID = Dictionary(uniqueKeysWithValues: patterns.map { ($0.id, $0) })
        try exceptions.enumerated().forEach { index, exception in
            let path = ["exceptions", String(index)]
            guard let entry = entriesByID[exception.entryID] else {
                throw Grammar.ValidationError(path: path + ["entryID"], reason: "unknown exception entry")
            }
            guard let form = entry.forms.first(where: { $0.id == exception.formID }) else {
                throw Grammar.ValidationError(path: path + ["formID"], reason: "unknown exception form on its entry")
            }
            guard let pattern = patternsByID[exception.patternID] else {
                throw Grammar.ValidationError(path: path + ["patternID"], reason: "unknown exception pattern")
            }
            if form.features.values.contains(where: { $0.value == .unknown }) {
                throw Grammar.ValidationError(path: path + ["formID"], reason: "an exception requires a known grammatical value scope")
            }
            if Self.applicability(of: pattern, to: form, on: entry) != .fits {
                throw Grammar.ValidationError(path: path + ["patternID"], reason: "pattern scope must include the exception form")
            }
        }
    }

    func validateReferences(in reading: PreparedGrammaticalReading, wholeFormPositions: [String: [Int]] = [:]) throws {
        if wholeFormPositions.isEmpty && !reading.words.contains(where: { $0.lexicalReference != nil }) { return }
        let entriesByID = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        let morphemesByWord = Dictionary(grouping: reading.morphemes, by: \.grammaticalWordID)
        try reading.words.enumerated().forEach { index, word in
            let path = ["words", String(index)]
            let lexicalPath = path + ["lexicalReference"]
            let positions = wholeFormPositions[word.id]
            guard let reference = word.lexicalReference else {
                if positions != nil {
                    throw Grammar.ValidationError(path: lexicalPath, reason: "whole-form coverage requires a lexical reference")
                }
                return
            }
            guard let entry = entriesByID[reference.entryID] else {
                throw Grammar.ValidationError(path: lexicalPath + ["entryID"], reason: "unknown entry `\(reference.entryID)`")
            }
            if let senseID = reference.senseID, !entry.senses.contains(where: { $0.id == senseID }) {
                throw Grammar.ValidationError(path: lexicalPath + ["senseID"], reason: "sense does not belong to the selected entry")
            }
            let cell = try selectedCell(for: word, on: entry, path: path)
            guard let formID = reference.formID else {
                if positions != nil {
                    throw Grammar.ValidationError(path: lexicalPath + ["formID"], reason: "whole-form coverage requires a selected form")
                }
                return
            }
            guard let form = entry.forms.first(where: { $0.id == formID }) else {
                throw Grammar.ValidationError(path: lexicalPath + ["formID"], reason: "form does not belong to the selected entry")
            }
            if let cell, !cell.formIDs.contains(formID) {
                throw Grammar.ValidationError(path: lexicalPath + ["formID"], reason: "the selected cell does not link this form")
            }
            let occurrences = morphemesByWord[word.id, default: []]
            if positions != nil {
                let formPath = lexicalPath + ["formID"]
                if form.morphemes != nil {
                    throw Grammar.ValidationError(path: formPath, reason: "whole-form coverage requires omitted morpheme membership")
                }
                if !occurrences.isEmpty {
                    throw Grammar.ValidationError(path: formPath, reason: "a whole-form word cannot also supply morpheme spans")
                }
                if form.phonologicalFormIDs == nil {
                    throw Grammar.ValidationError(path: formPath, reason: "whole-form coverage requires declared phonological form IDs")
                }
            }
            do {
                try validateReference(form, on: word, occurrences: occurrences, phrase: reading.phrase,
                                      path: path, cellValues: cell?.values ?? [:], phonologicalWordIndices: positions)
            } catch let error as Grammar.ValidationError {
                guard cell != nil else { throw error }
                // Preserve errors already present in the form and word. Locate an additional constraint at its selection.
                try validateReference(form, on: word, occurrences: occurrences, phrase: reading.phrase,
                                      path: path, phonologicalWordIndices: positions)
                throw Grammar.ValidationError(path: lexicalPath + ["cellID"],
                                              reason: "selected cell conflicts with form and occurrence evidence: \(error.reason)")
            }
        }
    }
}

private extension WordStructure {
    struct PairingCandidate {
        let id: String
        let interchangeable: Bool
    }

    struct PairingCandidates {
        let choices: Int
        let hasLicensedBundles: Bool
        let occurrences: [PairingCandidate]

        init(occurrences: [PairingCandidate], hasLicensedBundles: Bool) {
            let interchangeable = occurrences.lazy.filter(\.interchangeable).count
            choices = occurrences.count - interchangeable + min(interchangeable, 1)
            self.hasLicensedBundles = hasLicensedBundles
            self.occurrences = occurrences
        }
    }

    struct PairingFrame {
        var nextCandidate = 0
        var triedInterchangeable = false
    }

    struct PendingPairing {
        let candidates: PairingCandidates
        let localID: String
    }

    static func checkedIDs(_ ids: [String], path: [String]) throws -> Set<String> {
        try ids.enumerated().reduce(into: Set<String>()) { seen, row in
            let field = path + [String(row.offset), "id"]
            if row.element.isEmpty { throw Grammar.ValidationError(path: field, reason: "empty ID") }
            if !seen.insert(row.element).inserted {
                throw Grammar.ValidationError(path: field, reason: "duplicate ID `\(row.element)`")
            }
        }
    }

    static func counts(_ ids: [String]) -> [String: Int] {
        ids.reduce(into: [:]) { $0[$1, default: 0] += 1 }
    }

    static func distinctRuns(_ ids: [String]) -> [String] {
        ids.reduce(into: []) { ordered, id in
            if ordered.last != id { ordered.append(id) }
        }
    }

    static func hasCompatiblePairing(
        _ pending: [PendingPairing], matches: [String: String], admitsCompletion: ([String: String]) throws -> Bool
    ) throws -> Bool {
        if pending.isEmpty { return true }
        var paired = matches
        var used = Set(matches.values)
        var stack = [PairingFrame()]
        while let index = stack.indices.last {
            let request = pending[index]
            let nextCandidate = stack[index].nextCandidate
            if nextCandidate == request.candidates.occurrences.count {
                stack.removeLast()
                if let previous = stack.indices.last, let supplied = paired.removeValue(forKey: pending[previous].localID) {
                    used.remove(supplied)
                }
                continue
            }
            let supplied = request.candidates.occurrences[nextCandidate]
            stack[index].nextCandidate += 1
            if supplied.interchangeable && stack[index].triedInterchangeable { continue }
            if !used.insert(supplied.id).inserted { continue }
            if supplied.interchangeable { stack[index].triedInterchangeable = true }
            paired[request.localID] = supplied.id
            if try admitsCompletion(paired) {
                if index + 1 == pending.count { return true }
                stack.append(PairingFrame())
            } else {
                paired.removeValue(forKey: request.localID)
                used.remove(supplied.id)
            }
        }
        return false
    }

    func pendingPairings(
        for localIDs: Set<String>, expectedIDs: [String: String], morphemes: [WordForm.Morpheme], reserved: Set<String>,
        features: [String: PreparedGrammaticalReading.Feature]
    ) -> [PendingPairing] {
        if localIDs.isEmpty { return [] }
        let linkedOwners = Set(features.values.compactMap { feature -> String? in
            switch feature.realization {
            case let .morpheme(id): id
            case .unasserted, .zero: nil
            }
        })
        let availableByType = Dictionary(grouping: morphemes.filter { !reserved.contains($0.id) }, by: \.morphemeID)
        let candidatesByType = availableByType.mapValues { occurrences in
            let hasLicensedBundles = occurrences.first.flatMap { grammar.morphemes[$0.morphemeID] }?.licensedBundles.isEmpty == false
            // Unrestricted owners impose the same constraints. Licensed owners are interchangeable only when
            // neither has an overt link in the supplied features. Fixed pairings have already been reserved.
            let candidates = occurrences.map {
                PairingCandidate(id: $0.id, interchangeable: !hasLicensedBundles || !linkedOwners.contains($0.id))
            }
            return PairingCandidates(occurrences: candidates, hasLicensedBundles: hasLicensedBundles)
        }
        let unavailable = PairingCandidates(occurrences: [], hasLicensedBundles: false)
        return localIDs.map { id in
            let candidates = expectedIDs[id].flatMap { candidatesByType[$0] } ?? unavailable
            return PendingPairing(candidates: candidates, localID: id)
        }.sorted { first, second in
            (first.candidates.hasLicensedBundles ? 0 : 1, first.candidates.choices, first.localID) <
                (second.candidates.hasLicensedBundles ? 0 : 1, second.candidates.choices, second.localID)
        }
    }

    func validateReference(
        _ form: WordForm, on word: PreparedGrammaticalReading.Word, occurrences: [PreparedGrammaticalReading.MorphemeOccurrence],
        phrase: PhonologicalPhrase, path: [String], cellValues: [String: String] = [:], phonologicalWordIndices: [Int]? = nil
    ) throws {
        let expectedIDs = Dictionary(uniqueKeysWithValues: (form.morphemes ?? []).map { ($0.id, $0.morphemeID) })
        let suppliedIDs = Dictionary(uniqueKeysWithValues: occurrences.map { ($0.id, $0.morphemeID) })
        let formPath = path + ["lexicalReference", "formID"]
        var matches: [String: String] = [:]
        var reverseMatches: [String: String] = [:]

        func match(_ expected: String, _ supplied: String) -> Bool {
            if expectedIDs[expected] != suppliedIDs[supplied] { return false }
            if let previous = matches[expected], previous != supplied { return false }
            if let previous = reverseMatches[supplied], previous != expected { return false }
            matches[expected] = supplied
            reverseMatches[supplied] = expected
            return true
        }

        if let morphemes = form.morphemes {
            if Self.counts(morphemes.map(\.morphemeID)) != Self.counts(occurrences.map(\.morphemeID)) {
                throw Grammar.ValidationError(path: formPath, reason: "morpheme membership conflicts with the selected form")
            }
            if let order = form.order {
                let contributions = occurrences.flatMap { occurrence in
                    occurrence.spans.map { (id: occurrence.id, word: $0.wordIndex, offset: $0.segments.lowerBound) }
                }.sorted { ($0.word, $0.offset) < ($1.word, $1.offset) }
                let expected = Self.distinctRuns(order)
                let supplied = Self.distinctRuns(contributions.map(\.id))
                if expected.count != supplied.count || !zip(expected, supplied).allSatisfy({ match($0, $1) }) {
                    throw Grammar.ValidationError(path: formPath, reason: "morpheme order conflicts with the selected form")
                }
            }
        }
        try form.features.sorted(by: { $0.key < $1.key }).forEach { category, expected in
            guard let supplied = word.features[category] else { return }
            let field = path + ["features", category]
            if expected.value != .unknown && supplied.value != .unknown && expected.value != supplied.value {
                throw Grammar.ValidationError(path: field + ["value"], reason: "value conflicts with the selected form")
            }
            switch (expected.realization, supplied.realization) {
            case let (.morpheme(formID), .morpheme(readingID)) where !match(formID, readingID):
                throw Grammar.ValidationError(path: field + ["realization"], reason: "expressing morpheme conflicts with the selected form")
            case (.zero, .morpheme), (.morpheme, .zero):
                throw Grammar.ValidationError(path: field + ["realization"], reason: "expression conflicts with the selected form")
            default:
                break
            }
        }
        if let expected = form.phonologicalFormIDs {
            let indices = phonologicalWordIndices ?? Set(occurrences.flatMap(\.spans).map(\.wordIndex)).sorted()
            if expected != indices.map({ phrase.forms[$0] }) {
                throw Grammar.ValidationError(path: formPath, reason: "phonological forms conflict with the selected form")
            }
        }
        try validateCombinedExpressions(form, word: word, expectedIDs: expectedIDs, suppliedIDs: suppliedIDs,
                                        matches: matches, path: path + ["features"], cellValues: cellValues)
    }

    func validateCombinedExpressions(
        _ form: WordForm, word: PreparedGrammaticalReading.Word, expectedIDs: [String: String], suppliedIDs: [String: String],
        matches: [String: String], path: [String], cellValues: [String: String]
    ) throws {
        if form.features.isEmpty { return }
        typealias Feature = PreparedGrammaticalReading.Feature
        var features = word.features
        var additionalLinks: [String: String] = [:]
        form.features.forEach { category, expected in
            let supplied = features[category]
            let value: Feature.Value
            switch supplied?.value {
            case .none, .unknown: value = expected.value
            case let .some(known): value = known
            }
            let realization: Feature.Realization
            switch (supplied?.realization ?? .unasserted, expected.realization) {
            case let (.unasserted, .morpheme(id)):
                additionalLinks[category] = id
                realization = .unasserted
            case (.unasserted, .zero): realization = .zero
            case let (specified, _): realization = specified
            }
            features[category] = Feature(value: value, realization: realization)
        }
        features = Self.constrainFeatures(features, with: cellValues)

        let morphemes = suppliedIDs.keys.sorted().compactMap { id in suppliedIDs[id].map { WordForm.Morpheme(id: id, morphemeID: $0) } }
        let pending = pendingPairings(for: Set(additionalLinks.values).subtracting(matches.keys), expectedIDs: expectedIDs,
                                      morphemes: morphemes, reserved: Set(matches.values), features: features)
        let hasLicensedBundles = morphemes.contains { grammar.morphemes[$0.morphemeID]?.licensedBundles.isEmpty == false }
        var conflict: Grammar.ValidationError?

        func admitsCompletion(using paired: [String: String]) throws -> Bool {
            var combined = features
            additionalLinks.forEach { category, localID in
                if let id = paired[localID], let feature = combined[category] {
                    combined[category] = Feature(value: feature.value, realization: .morpheme(id))
                }
            }
            do {
                try grammar.validateExpressions(in: WordForm(id: word.id, features: combined, morphemes: morphemes), path: path)
                return true
            } catch let error as Grammar.ValidationError {
                if conflict == nil { conflict = error }
                return false
            }
        }

        func admitsExtension(_ paired: [String: String]) throws -> Bool {
            // These links express known values. Without licensed bundles their choice of owner adds no constraints.
            if !hasLicensedBundles { return true }
            // Adding a link restricts the available bundles. Stop when the partial pairing cannot be completed.
            return try admitsCompletion(using: paired)
        }

        if try !admitsCompletion(using: matches) ||
            !Self.hasCompatiblePairing(pending, matches: matches, admitsCompletion: admitsExtension) {
            throw conflict ?? Grammar.ValidationError(path: path, reason: "no compatible links for the selected form's expressions")
        }
    }

    func validateForm(_ form: WordForm, path: [String]) throws {
        let morphemeIDs = try Self.checkedIDs(form.morphemes?.map(\.id) ?? [], path: path + ["morphemes"])
        try form.morphemes?.enumerated().forEach { index, morpheme in
            if grammar.morphemes[morpheme.morphemeID] == nil {
                throw Grammar.ValidationError(path: path + ["morphemes", String(index), "morphemeID"], reason: "unknown morpheme `\(morpheme.morphemeID)`")
            }
        }
        if let order = form.order {
            if form.morphemes == nil {
                throw Grammar.ValidationError(path: path + ["order"], reason: "ordering requires declared morphemes")
            }
            if let unknown = order.enumerated().first(where: { !morphemeIDs.contains($0.element) }) {
                throw Grammar.ValidationError(path: path + ["order", String(unknown.offset)], reason: "unknown form-local morpheme")
            }
            if Set(order) != morphemeIDs {
                throw Grammar.ValidationError(path: path + ["order"], reason: "ordering must account for each declared morpheme")
            }
        }
        try form.phonologicalFormIDs?.enumerated().forEach { index, id in
            if id.isEmpty {
                throw Grammar.ValidationError(path: path + ["phonologicalFormIDs", String(index)], reason: "empty phonological form ID")
            }
        }
        if let morphemes = form.morphemes, let phonologicalForms = form.phonologicalFormIDs,
           morphemes.isEmpty != phonologicalForms.isEmpty {
            throw Grammar.ValidationError(path: path + ["phonologicalFormIDs"],
                                          reason: "overt morphemes and phonological forms disagree about whether the form has overt material")
        }
        try grammar.validateExpressions(in: form, path: path + ["features"])
    }

    func validateValue(_ value: PreparedGrammaticalReading.Feature.Value, for category: String, path: [String]) throws {
        guard let values = grammar.categories[category] else {
            throw Grammar.ValidationError(path: path, reason: "unknown category `\(category)`")
        }
        switch value {
        case let .specified(id):
            if !values.contains(id) {
                throw Grammar.ValidationError(path: path + ["value"], reason: "unknown value `\(id)` for category `\(category)`")
            }
        case .unknown, .inapplicable: break
        }
    }
}
