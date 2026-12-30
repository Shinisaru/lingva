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

private extension ClauseStructure {
    func evaluateUsageRestriction(
        _ restrictionID: String, restrictions: [UsageRestriction], links: [UsageRestriction.Link],
        for wordID: String, context: UsageContext, in reading: ClauseReading
    ) throws -> UsageRestrictionCheck {
        let index = try usageRestrictionIndex(restrictions, links: links)
        guard let restriction = index.restrictions[restrictionID] else {
            throw Grammar.ValidationError(path: ["restrictionID"], reason: "unknown usage restriction")
        }
        let (word, reference) = try usageWord(for: wordID, in: reading)
        let matching = links.filter {
            $0.restrictionID == restrictionID && $0.entryID == reference.entryID && ($0.formID == nil || $0.formID == reference.formID)
        }
        guard !matching.isEmpty, let entry = index.entries[reference.entryID] else {
            throw Grammar.ValidationError(path: ["restrictionID"], reason: "restriction is not linked to the occurrence's selection")
        }
        let condition = UsageCondition(languageID: restriction.languageID, entryID: entry.id, formID: reference.formID,
                                       requirements: restriction.requirements)
        let check = try usageCheck(condition, word: word, reference: reference, entry: entry, context: context, in: reading)
        return UsageRestrictionCheck(restriction: restriction, links: matching, check: check)
    }

    func usageRestrictionIndex(
        _ restrictions: [UsageRestriction], links: [UsageRestriction.Link]
    ) throws -> (entries: [String: WordEntry], restrictions: [String: UsageRestriction]) {
        let languageID = words.grammar.languageID
        let definitions = try restrictions.enumerated().reduce(into: [String: UsageRestriction]()) { index, row in
            let restriction = row.element
            let path = ["restrictions", String(row.offset)]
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
        var seen: Set<UsageRestriction.Link> = []
        try links.enumerated().forEach { index, link in
            let path = ["links", String(index)]
            if link.languageID != languageID {
                throw Grammar.ValidationError(path: path + ["languageID"], reason: "usage restriction link belongs to another variety")
            }
            if definitions[link.restrictionID] == nil {
                throw Grammar.ValidationError(path: path + ["restrictionID"], reason: "unknown usage restriction")
            }
            guard let entry = entries[link.entryID] else {
                throw Grammar.ValidationError(path: path + ["entryID"], reason: "unknown entry")
            }
            if let formID = link.formID, !entry.forms.contains(where: { $0.id == formID }) {
                throw Grammar.ValidationError(path: path + ["formID"], reason: "unknown form on the linked entry")
            }
            if !seen.insert(link).inserted {
                throw Grammar.ValidationError(path: path, reason: "duplicate usage restriction link")
            }
        }
        return (entries, definitions)
    }
}
