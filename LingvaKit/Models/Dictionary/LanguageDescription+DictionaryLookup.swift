public extension LanguageDescription {
    /// Inspects one entry and its explicitly linked uses. An unknown ID returns nil.
    func inspectDictionaryEntry(_ entryID: String) -> DictionaryEntryInspection? {
        dictionaryEntryMatch(entryID, usageByEntry: savedDictionaryUsageByEntry)
    }

    /// Inspects the lexical references in one registered reading.
    func inspectDictionaryReading(_ readingID: String) -> DictionaryReadingMatch? {
        dictionaryReadingMatch(readingID, usageByEntry: savedDictionaryUsageByEntry)
    }

    /// Finds exact whole spoken sequences on stored forms, registered readings and writing links.
    /// The three result collections retain their separate evidence paths.
    func lookupDictionarySpeech(_ formIDs: [PhonologicalForm.ID]) -> DictionarySpokenLookup {
        dictionarySpeechMatches(formIDs, usageByEntry: savedDictionaryUsageByEntry)
    }

    /// Finds all spellings with canonically equivalent text in the selected system, including unlinked spellings.
    func lookupDictionarySpelling(_ text: String, in systemID: String) -> [DictionarySpellingMatch] {
        dictionarySpellingMatches(text, in: systemID, usageByEntry: savedDictionaryUsageByEntry)
    }
}

extension LanguageDescription {
    func dictionaryEntryMatch(_ entryID: String, usageByEntry: [String: [DictionaryUsageLink]]) -> DictionaryEntryInspection? {
        guard let words, let entry = words.entries.first(where: { $0.id == entryID }) else { return nil }
        let scan = DictionaryScan(description: self, usageByEntry: usageByEntry)
        let base = words.derivations.first { $0.derivedEntryID == entryID }.flatMap { scan.entries[$0.baseEntryID] }
        let derivatives = words.derivations.filter { $0.baseEntryID == entryID }.compactMap { scan.entries[$0.derivedEntryID] }
        let readings = self.readings.filter { reading in
            reading.words.contains { $0.lexicalReference?.entryID == entryID }
        }.map { scan.readingMatch($0, entryID: entryID) }
        let matchesByID = Dictionary(uniqueKeysWithValues: readings.map { ($0.reading.id, $0) })
        let spellings = scan.spellingMatches { link in
            link.grammaticalReadingID.flatMap { matchesByID[$0] }.map { reading in
                scan.spellingLink(link, reading: reading, matchingWordIDs: Set(reading.uses.map(\.word.id)))
            }
        }
        return .withEvidence(languageID: languageID, entry: entry, directBase: base, directDerivatives: derivatives,
                             uses: readings.flatMap(\.uses), spellings: spellings,
                             expressions: scan.expressions.inspections(for: entryID, matches: readings),
                             usageLinks: usageByEntry[entryID, default: []])
    }

    func dictionaryReadingMatch(_ readingID: String, usageByEntry: [String: [DictionaryUsageLink]]) -> DictionaryReadingMatch? {
        let scan = DictionaryScan(description: self, includeSpellingEvidence: false, usageByEntry: usageByEntry)
        return scan.readings[readingID].map { scan.readingMatch($0) }
    }

    func dictionarySpeechMatches(
        _ formIDs: [PhonologicalForm.ID], usageByEntry: [String: [DictionaryUsageLink]]
    ) -> DictionarySpokenLookup {
        if formIDs.isEmpty { return .init(languageID: languageID, forms: [], readings: [], spellings: []) }
        let scan = DictionaryScan(description: self, usageByEntry: usageByEntry)
        let forms = words?.entries.flatMap { entry in
            entry.forms.filter { $0.phonologicalFormIDs == formIDs }.map { form in
                DictionaryFormMatch.withUsageLinks(
                    entryID: entry.id, form: form, candidateCells: entry.paradigm?.filter { $0.formIDs.contains(form.id) },
                    candidateSenses: entry.senses, usageLinks: scan.usageLinks(for: entry.id, formID: form.id)
                )
            }
        } ?? []
        let readings = self.readings.filter { $0.phrase.forms == formIDs }.map { scan.readingMatch($0) }
        let matchesByID = Dictionary(uniqueKeysWithValues: readings.map { ($0.reading.id, $0) })
        let spellings = scan.spellingMatches { link in
            let reading = link.grammaticalReadingID.flatMap { matchesByID[$0] }
            guard link.spokenFormIDs == formIDs || (link.spokenFormIDs == nil && reading != nil) else { return nil }
            return scan.spellingLink(link, reading: reading)
        }
        return .init(languageID: languageID, forms: forms, readings: readings, spellings: spellings)
    }

    func dictionarySpellingMatches(
        _ text: String, in systemID: String, usageByEntry: [String: [DictionaryUsageLink]]
    ) -> [DictionarySpellingMatch] {
        let scan = DictionaryScan(description: self, usageByEntry: usageByEntry)
        guard let writing, let system = writing.systems.first(where: { $0.id == systemID }) else { return [] }
        let linksBySpelling = Dictionary(grouping: writing.links.filter { $0.systemID == systemID }, by: \.spellingID)
        var matchesByID: [String: DictionaryReadingMatch] = [:]
        return writing.spellings(matching: text, in: systemID).map { spelling in
            let links = linksBySpelling[spelling.id, default: []].map { link in
                let reading = link.grammaticalReadingID.flatMap { id -> DictionaryReadingMatch? in
                    if let match = matchesByID[id] { return match }
                    guard let reading = scan.readings[id] else { return nil }
                    let match = scan.readingMatch(reading)
                    matchesByID[id] = match
                    return match
                }
                return scan.spellingLink(link, reading: reading)
            }
            return scan.spellingMatch(spelling, in: system, links: links)
        }
    }
}

private struct DictionaryScan {
    let clauseReadingIDs: Set<String>
    let description: LanguageDescription
    let entries: [String: WordEntry]
    let expressions: DictionaryExpressionScan
    let readings: [String: PreparedGrammaticalReading]

    private let alignmentsByLink: [String: [WritingDescription.StoredAlignment]]
    private let conventionsBySystem: [String: [WritingDescription.SpellingConvention]]
    private let exceptionsByConvention: [String: [String: [WritingDescription.SpellingConvention.Exception]]]

    private let usageByEntry: [String: [LanguageDescription.DictionaryUsageLink]]

    init(
        description: LanguageDescription, includeSpellingEvidence: Bool = true,
        usageByEntry: [String: [LanguageDescription.DictionaryUsageLink]]
    ) {
        let writing = includeSpellingEvidence ? description.writing : nil
        let conventions = writing?.conventions ?? []
        self.alignmentsByLink = Dictionary(grouping: writing?.alignments ?? [], by: \.alignment.linkID)
        self.clauseReadingIDs = Set(description.clauseReadings.filter { !$0.clauses.isEmpty }.map(\.grammarReading.id))
        self.conventionsBySystem = Dictionary(grouping: conventions, by: \.systemID)
        self.description = description
        self.entries = Dictionary(uniqueKeysWithValues: (description.words?.entries ?? []).map { ($0.id, $0) })
        self.exceptionsByConvention = Dictionary(uniqueKeysWithValues: conventions.map {
            ($0.id, Dictionary(grouping: $0.exceptions, by: \.linkID))
        })
        self.expressions = DictionaryExpressionScan(description: description)
        self.readings = Dictionary(uniqueKeysWithValues: description.readings.map { ($0.id, $0) })
        self.usageByEntry = usageByEntry
    }

    func readingMatch(_ reading: PreparedGrammaticalReading, entryID: String? = nil) -> LanguageDescription.DictionaryReadingMatch {
        let morphemes = Dictionary(grouping: reading.morphemes, by: \.grammaticalWordID)
        let wholeForms = description.wholeFormsByReadingID[reading.id, default: []]
        let coverage = Dictionary(uniqueKeysWithValues: wholeForms.map { ($0.grammaticalWordID, $0) })
        let componentEvidenceNeeded = expressions.hasUses(for: reading.id)
        let uses = reading.words.compactMap { word -> LanguageDescription.DictionaryWordUse? in
            guard let reference = word.lexicalReference, componentEvidenceNeeded || entryID == nil || reference.entryID == entryID,
                  let entry = entries[reference.entryID] else { return nil }
            let form = reference.formID.flatMap { id in entry.forms.first { $0.id == id } }
            let cell = reference.cellID.flatMap { id in entry.paradigm?.first { $0.id == id } }
            let selectedSense = reference.senseID.flatMap { id in entry.senses.first { $0.id == id } }
            let senses = selectedSense.map(LanguageDescription.DictionarySenseEvidence.selected) ?? .candidates(entry.senses)
            return .withUsageLinks(entryID: entry.id, readingID: reading.id, word: word, form: form, cell: cell, senses: senses,
                                   morphemes: morphemes[word.id, default: []], wholeForm: coverage[word.id],
                                   usageLinks: usageLinks(for: entry.id, formID: reference.formID))
        }
        let expressionUses = expressions.recordedUses(for: reading, wordUses: uses, wholeForms: wholeForms,
                                                      entryID: entryID, entriesByID: entries)
        return .withExpressionUses(reading: reading, uses: uses.filter { entryID == nil || $0.entryID == entryID },
                                   expressionUses: expressionUses)
    }

    func spellingLink(
        _ link: WritingDescription.Link, reading: LanguageDescription.DictionaryReadingMatch?, matchingWordIDs: Set<String>? = nil
    ) -> LanguageDescription.DictionarySpellingLink {
        let alignments = alignmentsByLink[link.id, default: []].filter { record in
            guard let matchingWordIDs else { return true }
            switch record.target {
            case .direct: return true
            case let .reading(_, wordID): return matchingWordIDs.contains(wordID)
            }
        }
        let conventions = conventionsBySystem[link.systemID, default: []].map { convention in
            LanguageDescription.DictionarySpellingConvention(
                id: convention.id, languageID: convention.languageID, systemID: convention.systemID,
                entryIDs: convention.entryIDs, conditions: convention.conditions, alternatives: convention.alternatives,
                exceptions: exceptionsByConvention[convention.id]?[link.id] ?? []
            )
        }
        let scope: LanguageDescription.DictionarySpellingLink.Scope
        if let reading {
            let isolatedForm = reading.reading.words.count == 1 && reading.uses.first?.form != nil &&
                !clauseReadingIDs.contains(reading.reading.id)
            scope = isolatedForm ? .form : .reading
        } else {
            scope = .speechOnly
        }
        return .withSpellingEvidence(link: link, reading: reading, scope: scope, alignments: alignments, conventions: conventions)
    }

    func spellingMatch(
        _ spelling: WritingSystem.Spelling, in system: WritingSystem, links: [LanguageDescription.DictionarySpellingLink]
    ) -> LanguageDescription.DictionarySpellingMatch {
        .init(languageID: description.languageID, systemID: system.id, direction: system.direction, spelling: spelling, links: links)
    }

    func spellingMatches(
        matching: (WritingDescription.Link) -> LanguageDescription.DictionarySpellingLink?
    ) -> [LanguageDescription.DictionarySpellingMatch] {
        guard let writing = description.writing else { return [] }
        let linksBySystem = Dictionary(grouping: writing.links.compactMap(matching), by: \.link.systemID)
        return writing.systems.flatMap { system in
            let linksBySpelling = Dictionary(grouping: linksBySystem[system.id, default: []], by: \.link.spellingID)
            return system.spellings.compactMap { spelling in
                linksBySpelling[spelling.id].map { spellingMatch(spelling, in: system, links: $0) }
            }
        }
    }

    func usageLinks(for entryID: String, formID: String?) -> [LanguageDescription.DictionaryUsageLink] {
        usageByEntry[entryID, default: []].filter { $0.includes(formID: formID) }
    }
}
