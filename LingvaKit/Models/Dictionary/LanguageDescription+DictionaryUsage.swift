public extension LanguageDescription {
    /// A dictionary view with validated, caller-supplied usage declarations and links.
    struct DictionaryUsage: Sendable {
        private let description: LanguageDescription
        private let usageByEntry: [String: [DictionaryUsageLink]]

        public init(description: LanguageDescription, restrictions: [UsageRestriction], links: [UsageRestriction.Link]) throws {
            let vocabulary = try description.clauses ?? Self.vocabulary(for: description)
            try vocabulary.validateUsageRestrictions(restrictions, links: links)
            self.description = description
            self.usageByEntry = LanguageDescription.dictionaryUsageByEntry(restrictions, links: links)
        }
    }

    /// Supplies usage links for inspection without performing context checks.
    func dictionaryWithUsageRestrictions(_ restrictions: [UsageRestriction], links: [UsageRestriction.Link]) throws -> DictionaryUsage {
        try .init(description: self, restrictions: restrictions, links: links)
    }
}

public extension LanguageDescription.DictionaryUsage {
    func inspectDictionaryEntry(_ entryID: String) -> LanguageDescription.DictionaryEntryInspection? {
        description.dictionaryEntryMatch(entryID, usageByEntry: usageByEntry)
    }

    func inspectDictionaryReading(_ readingID: String) -> LanguageDescription.DictionaryReadingMatch? {
        description.dictionaryReadingMatch(readingID, usageByEntry: usageByEntry)
    }

    func lookupDictionarySpeech(_ formIDs: [PhonologicalForm.ID]) -> LanguageDescription.DictionarySpokenLookup {
        description.dictionarySpeechMatches(formIDs, usageByEntry: usageByEntry)
    }

    func lookupDictionarySpelling(_ text: String, in systemID: String) -> [LanguageDescription.DictionarySpellingMatch] {
        description.dictionarySpellingMatches(text, in: systemID, usageByEntry: usageByEntry)
    }
}

extension LanguageDescription {
    /// Projects already validated definitions and links in authored link order.
    static func dictionaryUsageByEntry(
        _ restrictions: [UsageRestriction], links: [UsageRestriction.Link]
    ) -> [String: [DictionaryUsageLink]] {
        guard !links.isEmpty else { return [:] }
        let definitions = Dictionary(uniqueKeysWithValues: restrictions.map { ($0.id, $0) })
        let evidence = links.compactMap { link in
            definitions[link.restrictionID].map { DictionaryUsageLink(link: link, restriction: $0) }
        }
        return Dictionary(grouping: evidence, by: \.link.entryID)
    }

    var savedDictionaryUsageByEntry: [String: [DictionaryUsageLink]] {
        guard let clauses else { return [:] }
        return Self.dictionaryUsageByEntry(clauses.usageRestrictions, links: clauses.usageRestrictionLinks)
    }
}

private extension LanguageDescription.DictionaryUsage {
    static func vocabulary(for description: LanguageDescription) throws -> ClauseStructure {
        let words = try description.words ?? WordStructure(
            grammar: .init(languageID: description.languageID, categories: [:], morphemes: []), entries: []
        )
        return try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
    }
}
