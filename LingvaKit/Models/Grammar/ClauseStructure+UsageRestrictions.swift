public extension ClauseStructure {
    /// Checks one explicitly selected restriction against one word of a detailed reading.
    func checkUsageRestriction(
        _ restrictionID: String, restrictions: [UsageRestriction], links: [UsageRestriction.Link],
        for wordID: String, context: UsageContext, in reading: ClauseReading
    ) throws -> UsageRestrictionCheck {
        try validate(reading)
        return try evaluateUsageRestriction(restrictionID, restrictions: restrictions, links: links,
                                            for: wordID, context: context, in: reading)
    }

    /// Checks one explicitly selected restriction on a reading with validated whole-form coverage.
    func checkUsageRestrictionWithCoverage(
        _ restrictionID: String, restrictions: [UsageRestriction], links: [UsageRestriction.Link],
        for wordID: String, context: UsageContext, in reading: ClauseReading,
        language: Language, wholeForms: [WordStructure.WholeFormCoverage]
    ) throws -> UsageRestrictionCheck {
        try validateCoverage(of: reading, in: language, wholeForms: wholeForms)
        return try evaluateUsageRestriction(restrictionID, restrictions: restrictions, links: links,
                                            for: wordID, context: context, in: reading)
    }

    /// Validates shared definitions and their explicit links against this variety's vocabulary.
    func validateUsageRestrictions(_ restrictions: [UsageRestriction], links: [UsageRestriction.Link]) throws {
        _ = try usageRestrictionIndex(restrictions, links: links)
    }
}

extension ClauseStructure {
    struct UsageRestrictionIndex: Sendable {
        let entries: [String: WordEntry]
        let linkOrder: [UsageRestriction.Link: Int]
        let links: [UsageRestriction.Link]
        let restrictions: [String: UsageRestriction]
    }

    func buildStoredUsageRestrictionIndex() throws -> UsageRestrictionIndex {
        try usageRestrictionIndex(usageRestrictions, links: usageRestrictionLinks,
                                  restrictionsField: "usageRestrictions", linksField: "usageRestrictionLinks")
    }

    func checkStoredUsage(in reading: ClauseReading, index: UsageRestrictionIndex) throws -> [UsageRestrictionCheck] {
        let occurrences = Dictionary(uniqueKeysWithValues: reading.grammarReading.words.map { ($0.id, $0) })
        let participants = Dictionary(uniqueKeysWithValues: reading.participants.map { ($0.id, $0) })
        var seen: [String: Set<String>] = [:]
        return try reading.usageSelections.enumerated().map { indexAndSelection in
            let (offset, selection) = indexAndSelection
            let path = ["usageSelections", String(offset)]
            if !seen[selection.wordID, default: []].insert(selection.restrictionID).inserted {
                throw Grammar.ValidationError(path: path + ["restrictionID"], reason: "duplicate restriction selection for this occurrence")
            }
            do {
                let restriction = try selectedUsageRestriction(selection.restrictionID, index: index)
                let (word, reference) = try usageWord(occurrences[selection.wordID])
                return try indexedUsageCheck(restriction, word: word, reference: reference, context: selection.context,
                                             in: reading, index: index, participantsByID: participants)
            } catch let error as Grammar.ValidationError {
                throw Grammar.ValidationError(path: path + error.path, reason: error.reason)
            }
        }
    }
}

private extension ClauseStructure {
    func evaluateUsageRestriction(
        _ restrictionID: String, restrictions: [UsageRestriction], links: [UsageRestriction.Link],
        for wordID: String, context: UsageContext, in reading: ClauseReading
    ) throws -> UsageRestrictionCheck {
        let index = try usageRestrictionIndex(restrictions, links: links)
        let restriction = try selectedUsageRestriction(restrictionID, index: index)
        let (word, reference) = try usageWord(for: wordID, in: reading)
        return try indexedUsageCheck(restriction, word: word, reference: reference, context: context, in: reading, index: index)
    }

    func indexedUsageCheck(
        _ restriction: UsageRestriction, word: PreparedGrammaticalReading.Word, reference: PreparedGrammaticalReading.Word.LexicalReference,
        context: UsageContext, in reading: ClauseReading, index: UsageRestrictionIndex,
        participantsByID: [String: ClauseReading.Participant]? = nil
    ) throws -> UsageRestrictionCheck {
        var candidates = [UsageRestriction.Link(languageID: restriction.languageID, restrictionID: restriction.id, entryID: reference.entryID)]
        if let formID = reference.formID {
            candidates.append(.init(languageID: restriction.languageID, restrictionID: restriction.id, entryID: reference.entryID, formID: formID))
        }
        let matching = candidates.compactMap { index.linkOrder[$0] }.sorted().map { index.links[$0] }
        guard !matching.isEmpty, let entry = index.entries[reference.entryID] else {
            throw Grammar.ValidationError(path: ["restrictionID"], reason: "restriction is not linked to the occurrence's selection")
        }
        let condition = UsageCondition(languageID: restriction.languageID, entryID: entry.id, formID: reference.formID,
                                       requirements: restriction.requirements)
        let check = try usageCheck(condition, word: word, reference: reference, entry: entry, context: context,
                                   in: reading, participantsByID: participantsByID)
        return UsageRestrictionCheck(restriction: restriction, links: matching, check: check)
    }

    func selectedUsageRestriction(_ id: String, index: UsageRestrictionIndex) throws -> UsageRestriction {
        guard let restriction = index.restrictions[id] else {
            throw Grammar.ValidationError(path: ["restrictionID"], reason: "unknown usage restriction")
        }
        return restriction
    }

    func usageRestrictionIndex(
        _ restrictions: [UsageRestriction], links: [UsageRestriction.Link],
        restrictionsField: String = "restrictions", linksField: String = "links"
    ) throws -> UsageRestrictionIndex {
        let languageID = words.grammar.languageID
        let definitions = try restrictions.enumerated().reduce(into: [String: UsageRestriction]()) { index, row in
            let restriction = row.element
            let path = [restrictionsField, String(row.offset)]
            if restriction.languageID != languageID {
                throw Grammar.ValidationError(path: path + ["languageID"], reason: "usage restriction belongs to another variety")
            }
            if restriction.id.allSatisfy(\.isWhitespace) {
                throw Grammar.ValidationError(path: path + ["id"], reason: "blank usage restriction ID")
            }
            if index.updateValue(restriction, forKey: restriction.id) != nil {
                throw Grammar.ValidationError(path: path + ["id"], reason: "duplicate usage restriction ID")
            }
            try validateUsageRequirements(restriction.requirements, path: path + ["requirements"])
        }
        let entries = Dictionary(uniqueKeysWithValues: words.entries.map { ($0.id, $0) })
        var formIDs: [String: Set<String>] = [:]
        let linkOrder = try links.enumerated().reduce(into: [UsageRestriction.Link: Int]()) { index, row in
            let (offset, link) = row
            let path = [linksField, String(offset)]
            if link.languageID != languageID {
                throw Grammar.ValidationError(path: path + ["languageID"], reason: "usage restriction link belongs to another variety")
            }
            if definitions[link.restrictionID] == nil {
                throw Grammar.ValidationError(path: path + ["restrictionID"], reason: "unknown usage restriction")
            }
            guard let entry = entries[link.entryID] else {
                throw Grammar.ValidationError(path: path + ["entryID"], reason: "unknown entry")
            }
            if let formID = link.formID {
                let availableForms = formIDs[entry.id] ?? Set(entry.forms.map(\.id))
                formIDs[entry.id] = availableForms
                if !availableForms.contains(formID) {
                    throw Grammar.ValidationError(path: path + ["formID"], reason: "unknown form on the linked entry")
                }
            }
            if index.updateValue(offset, forKey: link) != nil {
                throw Grammar.ValidationError(path: path, reason: "duplicate usage restriction link")
            }
        }
        return UsageRestrictionIndex(entries: entries, linkOrder: linkOrder, links: links, restrictions: definitions)
    }
}
