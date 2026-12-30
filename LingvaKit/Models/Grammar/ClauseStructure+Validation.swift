public extension ClauseStructure {
    /// Validates links and supplied evidence. Agreement can be checked separately for a selected clause.
    func validate(_ reading: ClauseReading) throws {
        _ = try validatedReadingEvidence(in: reading)
    }

    /// Validates clause evidence using exact spoken coverage, including supplied whole-form occurrences.
    func validateCoverage(
        of reading: ClauseReading, in language: Language, wholeForms: [WordStructure.WholeFormCoverage]
    ) throws {
        _ = try validatedReadingEvidence(in: reading, language: language, wholeForms: wholeForms)
    }
}

extension ClauseStructure {
    struct ReadingEvidence {
        let overtWords: Set<String>
        let wordValues: [String: [String: PreparedGrammaticalReading.Feature.Value]]
    }

    func validateDeclarations() throws {
        if relationIDs.contains("") { throw Grammar.ValidationError(path: ["relationIDs"], reason: "empty grammatical relation ID") }
        if roleIDs.contains("") { throw Grammar.ValidationError(path: ["roleIDs"], reason: "empty semantic role ID") }
        _ = try Self.checkedIndices(constructions.map(\.id), path: ["constructions"])
        try constructions.enumerated().forEach { index, construction in
            guard let agreement = construction.agreement else { return }
            let path = ["constructions", String(index), "agreement"]
            if agreement.categories.isEmpty {
                throw Grammar.ValidationError(path: path + ["categories"], reason: "agreement needs at least one category")
            }
            if let unknown = agreement.categories.sorted().first(where: { words.grammar.categories[$0] == nil }) {
                throw Grammar.ValidationError(path: path + ["categories"], reason: "unknown grammatical category `\(unknown)`")
            }
            try agreement.controllers.enumerated().forEach { controllerIndex, controller in
                let field = path + ["controllers", String(controllerIndex)]
                if !relationIDs.contains(controller.relationID) {
                    throw Grammar.ValidationError(path: field + ["relationID"], reason: "unknown grammatical relation")
                }
                try validateFeatures(controller.when.mapValues { .specified($0) }, path: field + ["when"])
            }
            if let values = agreement.defaultValues {
                if Set(values.keys) != agreement.categories {
                    throw Grammar.ValidationError(path: path + ["defaultValues"], reason: "default must assign every agreement category")
                }
                try validateFeatures(values.mapValues { .specified($0) }, path: path + ["defaultValues"])
            }
        }
    }

    func validatedReadingEvidence(in reading: ClauseReading) throws -> ReadingEvidence {
        try words.validate(reading.grammarReading)
        return try readingEvidence(in: reading, withValidatedWholeForms: [])
    }

    func validatedReadingEvidence(
        in reading: ClauseReading, language: Language, wholeForms: [WordStructure.WholeFormCoverage]
    ) throws -> ReadingEvidence {
        try words.validateCoverage(of: reading.grammarReading, in: language, wholeForms: wholeForms)
        return try readingEvidence(in: reading, withValidatedWholeForms: wholeForms)
    }
}

private extension ClauseStructure {
    struct WordExtent {
        let end: (Int, Int)
        let start: (Int, Int)
    }

    static func checkedIndices(_ ids: [String], path: [String]) throws -> [String: Int] {
        try ids.enumerated().reduce(into: [:]) { indices, row in
            let field = path + [String(row.offset), "id"]
            if row.element.isEmpty { throw Grammar.ValidationError(path: field, reason: "empty ID") }
            if indices.updateValue(row.offset, forKey: row.element) != nil {
                throw Grammar.ValidationError(path: field, reason: "duplicate ID `\(row.element)`")
            }
        }
    }

    static func validateWordOrder(
        _ order: [String]?, morphemes: [PreparedGrammaticalReading.MorphemeOccurrence], overtWords: Set<String>,
        wholeForms: [WordStructure.WholeFormCoverage]
    ) throws {
        guard let order else { return }
        var extents = morphemes.reduce(into: [String: WordExtent]()) { result, occurrence in
            occurrence.spans.forEach { span in
                let id = occurrence.grammaticalWordID
                let start = (span.wordIndex, span.segments.lowerBound)
                let end = (span.wordIndex, span.segments.upperBound)
                if let extent = result[id] {
                    result[id] = WordExtent(end: extent.end < end ? end : extent.end,
                                            start: start < extent.start ? start : extent.start)
                } else {
                    result[id] = WordExtent(end: end, start: start)
                }
            }
        }
        wholeForms.forEach { claim in
            guard let first = claim.spokenPositions.first, let last = claim.spokenPositions.last else { return }
            // A whole-form extent ends at the left edge of the next spoken position.
            extents[claim.grammaticalWordID] = WordExtent(end: (last.wordIndex + 1, 0), start: (first.wordIndex, 0))
        }
        var seen: Set<String> = []
        var latestStart: (Int, Int)?
        try order.enumerated().forEach { index, id in
            let path = ["wordOrder", String(index)]
            guard let extent = extents[id] else {
                throw Grammar.ValidationError(path: path, reason: "order requires an overt word occurrence")
            }
            if !seen.insert(id).inserted { throw Grammar.ValidationError(path: path, reason: "repeated word occurrence in order") }
            if let latestStart, extent.end <= latestStart {
                throw Grammar.ValidationError(path: path, reason: "word order contradicts the supplied segment order")
            }
            if latestStart.map({ $0 < extent.start }) ?? true { latestStart = extent.start }
        }
        if seen != overtWords {
            throw Grammar.ValidationError(path: ["wordOrder"], reason: "order does not account for all overt words")
        }
    }

    func readingEvidence(
        in reading: ClauseReading, withValidatedWholeForms wholeForms: [WordStructure.WholeFormCoverage]
    ) throws -> ReadingEvidence {
        let wordIDs = Set(reading.grammarReading.words.map(\.id))
        let morphemes = reading.grammarReading.morphemes
        let overtWords = Set(morphemes.map(\.grammaticalWordID)).union(wholeForms.map(\.grammaticalWordID))
        let clauseIndices = try Self.checkedIndices(reading.clauses.map(\.id), path: ["clauses"])
        let phraseIndices = try Self.checkedIndices(reading.phrases.map(\.id), path: ["phrases"])
        let participantIndices = try Self.checkedIndices(reading.participants.map(\.id), path: ["participants"])
        _ = try Self.checkedIndices(reading.events.map(\.id), path: ["events"])
        try Self.validateWordOrder(reading.wordOrder, morphemes: morphemes, overtWords: overtWords, wholeForms: wholeForms)
        let phrases = try ClausePhraseGraph(phrases: reading.phrases, indices: phraseIndices, wordIDs: wordIDs, overtWords: overtWords)
        let constructionIDs = Set(constructions.map(\.id))
        var wordValues = words.lexicalFeatureValues(in: reading.grammarReading)
        try reading.clauses.enumerated().forEach { index, clause in
            let path = ["clauses", String(index)]
            if !wordIDs.contains(clause.predicateWordID) {
                throw Grammar.ValidationError(path: path + ["predicateWordID"], reason: "unknown predicate word")
            }
            if let construction = clause.constructionID, !constructionIDs.contains(construction) {
                throw Grammar.ValidationError(path: path + ["constructionID"], reason: "unknown construction")
            }
            if let phraseID = clause.phraseID {
                if !phrases.hasPhrase(phraseID) {
                    throw Grammar.ValidationError(path: path + ["phraseID"], reason: "unknown clause phrase")
                }
                if !phrases.contains(.word(clause.predicateWordID), in: phraseID) {
                    throw Grammar.ValidationError(path: path + ["predicateWordID"], reason: "predicate is outside the clause phrase")
                }
            }
            _ = try Self.checkedIndices(clause.arguments.map(\.id), path: path + ["arguments"])
            try clause.arguments.enumerated().forEach { argumentIndex, argument in
                let argumentPath = path + ["arguments", String(argumentIndex)]
                try validateArgument(argument, path: argumentPath, overtWords: overtWords, phrases: phrases,
                                     clausePhraseID: clause.phraseID, wordValues: &wordValues)
            }
        }
        try validateEvents(in: reading, clauseIndices: clauseIndices, participantIDs: Set(participantIndices.keys))
        return ReadingEvidence(overtWords: overtWords, wordValues: wordValues)
    }

    func validateArgument(
        _ argument: ClauseReading.Argument, path: [String], overtWords: Set<String>, phrases: ClausePhraseGraph,
        clausePhraseID: String?, wordValues: inout [String: [String: PreparedGrammaticalReading.Feature.Value]]
    ) throws {
        if !relationIDs.contains(argument.relationID) {
            throw Grammar.ValidationError(path: path + ["relationID"], reason: "unknown grammatical relation")
        }
        try validateFeatures(argument.features, path: path + ["features"])
        switch argument.realization {
        case let .overt(member):
            let field = path + ["realization"]
            switch member {
            case let .word(id):
                if !overtWords.contains(id) {
                    throw Grammar.ValidationError(path: field, reason: "unknown or unexpressed word")
                }
                try argument.features.sorted(by: { $0.key < $1.key }).forEach { category, value in
                    guard value != .unknown else { return }
                    let previous = wordValues[id]?[category]
                    if let previous, previous != .unknown, previous != value {
                        throw Grammar.ValidationError(path: path + ["features", category], reason: "value contradicts the argument word")
                    }
                    wordValues[id, default: [:]][category] = value
                }
            case let .phrase(id):
                if !phrases.hasOvertWords(id) {
                    throw Grammar.ValidationError(path: field, reason: "unknown phrase or phrase without overt words")
                }
            }
            if let clausePhraseID, !phrases.contains(member, in: clausePhraseID) {
                throw Grammar.ValidationError(path: field, reason: "argument is outside the clause phrase")
            }
        case .unexpressed, .unknown:
            break
        }
    }

    func validateEvents(in reading: ClauseReading, clauseIndices: [String: Int], participantIDs: Set<String>) throws {
        try reading.events.enumerated().forEach { index, event in
            let path = ["events", String(index)]
            guard let clauseIndex = clauseIndices[event.clauseID] else {
                throw Grammar.ValidationError(path: path + ["clauseID"], reason: "unknown clause")
            }
            let argumentIDs = Set(reading.clauses[clauseIndex].arguments.map(\.id))
            try event.roles.enumerated().forEach { roleIndex, role in
                let field = path + ["roles", String(roleIndex)]
                if !roleIDs.contains(role.roleID) {
                    throw Grammar.ValidationError(path: field + ["roleID"], reason: "unknown semantic role")
                }
                if !participantIDs.contains(role.participantID) {
                    throw Grammar.ValidationError(path: field + ["participantID"], reason: "unknown participant")
                }
                if let argument = role.argumentID, !argumentIDs.contains(argument) {
                    throw Grammar.ValidationError(path: field + ["argumentID"], reason: "argument does not belong to the event's clause")
                }
            }
        }
    }

    func validateFeatures(_ features: [String: PreparedGrammaticalReading.Feature.Value], path: [String]) throws {
        try features.sorted(by: { $0.key < $1.key }).forEach { category, value in
            guard let allowed = words.grammar.categories[category] else {
                throw Grammar.ValidationError(path: path + [category], reason: "unknown grammatical category")
            }
            switch value {
            case let .specified(id):
                if !allowed.contains(id) {
                    throw Grammar.ValidationError(path: path + [category], reason: "unknown value `\(id)`")
                }
            case .inapplicable, .unknown: break
            }
        }
    }
}
