import Foundation
import LingvaKit

@main
struct IntegratedSavedUsage {
    static func main() throws {
        let path = CommandLine.arguments.dropFirst().first
        let destination = path.map { URL(fileURLWithPath: $0) }
        if let destination, FileManager.default.fileExists(atPath: destination.path) { throw CocoaError(.fileWriteFileExists) }

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }

        let question = try makeQuestionEntry()
        let neighbor = try makeNeighborEntry()
        try checkLegacy([question, neighbor], in: directory)
        let savedNeighbor = try storeNeighborUsage(neighbor)
        let registers: [String?] = ["conversation", "ceremony", nil]
        try registers.indices.forEach { rotation in
            let cues = registers.indices.map { registers[($0 + rotation) % registers.count] }
            let url = directory.appendingPathComponent("rotation-\(rotation).json")
            let saved = try exercise(question: question, neighbor: savedNeighbor, cues: cues, at: url)
            if rotation == 0 {
                try checkFamilySplits(saved, against: url, in: directory)
                if let destination { try saved.save(to: destination) }
            }
        }
        print("Could you give it up? The ability question, request and open intent retain the interrogative and GIVE UP sense.")
        print("Matching, conflicting and missing saved register evidence rotate independently across the three intents.")
        print("Revising the shared rule changes the GIVE checks. The UP check and the neighboring variety keep their evidence.")
        print("The revised interpretation survives reopening. A rejected edit leaves the last valid bytes intact.")
        print("Reassembled schema 32 bytes match, and the schema 31 control still reopens.")
    }
}

private extension IntegratedSavedUsage {
    struct SchemaHeader: Decodable {
        let schemaVersion: Int
    }

    static let questionWords = ["could", "you", "give", "it", "up"]
    static let text = "Could you give it up?"

    static func checkFamilySplits(_ original: LanguageConfiguration, against url: URL, in directory: URL) throws {
        let family = LanguageFamilyHierarchy.Family(id: "english", name: "English examples")
        let association = LanguageFamilyHierarchy.LegacyGroup(familyName: "English examples", familyID: family.id)
        let hierarchy = try LanguageFamilyHierarchy(configuration: original, families: [family], legacyGroups: [association])
        let selections = try original.languages.map { language in
            let split = try hierarchy.selectingVarieties([language.id])
            precondition(split.directMembers(of: family.id)?.map(\.language.id) == [language.id])
            let splitURL = directory.appendingPathComponent("\(language.id).json")
            try split.configuration.save(to: splitURL)
            let reopened = try reopen(splitURL, version: 32)
            precondition(reopened.entries == split.configuration.entries)
            return try LanguageFamilyHierarchy(configuration: reopened, families: split.families, legacyGroups: split.legacyGroups)
        }
        let reassembled = try LanguageFamilyHierarchy.reassembling(selections)
        precondition(reassembled.configuration.entries == original.entries)
        precondition(reassembled.directMembers(of: family.id)?.map(\.language.id) == original.languages.map(\.id))
        let assembledURL = directory.appendingPathComponent("reassembled.json")
        try reassembled.configuration.save(to: assembledURL)
        let originalBytes = try Data(contentsOf: url)
        let reassembledBytes = try Data(contentsOf: assembledURL)
        precondition(reassembledBytes == originalBytes)
    }

    static func checkLegacy(_ entries: [LanguageConfiguration.Entry], in directory: URL) throws {
        let url = directory.appendingPathComponent("v31-control.json")
        try LanguageConfiguration(entries: entries).save(to: url)
        let bytes = try Data(contentsOf: url)
        let reopened = try reopen(url, version: 31)
        precondition(reopened.entries == entries)
        let main = require(reopened.entries[0].description)
        precondition(main.clauses?.usageRestrictions.isEmpty == true)
        let checks = try main.clauseReadings.map { try main.checkSavedUsage(in: $0, language: entries[0].language) }
        precondition(checks.allSatisfy(\.isEmpty))
        try reopened.save(to: url)
        let repeated = try Data(contentsOf: url)
        precondition(repeated == bytes)
    }

    static func exercise(
        question: LanguageConfiguration.Entry, neighbor: LanguageConfiguration.Entry, cues: [String?], at url: URL
    ) throws -> LanguageConfiguration {
        let fixture = require(question.description)
        let clauses = require(fixture.clauses)
        let language = question.language
        let links: [UsageRestriction.Link] = [
            .init(languageID: language.id, restrictionID: "setting", entryID: "give", formID: "base"),
            .init(languageID: language.id, restrictionID: "setting", entryID: "give"),
            .init(languageID: language.id, restrictionID: "particle", entryID: "up")
        ]
        let particle = UsageRestriction(id: "particle", languageID: language.id, requirements: [])
        let initialClauses = try clauses.withUsageRestrictions([setting(for: language, allowed: "conversation"), particle], links: links)
        let interpretations = zip(fixture.clauseReadings, cues).map { interpretation, register in
            interpretation.withUsageSelections([
                .init(restrictionID: "setting", wordID: "give", context: .init(register: register, participants: [.addressee: "listener"])),
                .init(restrictionID: "particle", wordID: "up", context: .init())
            ])
        }
        let authored = try replacing(question, clauses: initialClauses, interpretations: interpretations)
        try LanguageConfiguration(entries: [authored, neighbor]).save(to: url)
        let reopened = try reopen(url, version: 32)
        precondition(reopened.entries == [authored, neighbor])
        let saved = reopened.entries[0]
        let description = require(saved.description)
        let storedClauses = require(description.clauses)
        let before = try inspectQuestion(saved, cues: cues, acts: [.question, .request, nil], allowed: "conversation")
        let neighborBefore = try inspectNeighbor(reopened.entries[1])

        // Use the reopened links and edit only the shared setting rule and the last act.
        let revisedRules = storedClauses.usageRestrictions.map { $0.id == "setting" ? setting(for: saved.language, allowed: "ceremony") : $0 }
        let revisedClauses = try storedClauses.withUsageRestrictions(revisedRules, links: storedClauses.usageRestrictionLinks)
        var revisedReadings = description.clauseReadings
        revisedReadings[2] = revisedReadings[2].withScopeAndActs(
            scopeBindings: revisedReadings[2].scopeBindings, speechActs: [.init(clauseID: "main", primary: .request)]
        )
        let edited = try replacing(saved, clauses: revisedClauses, interpretations: revisedReadings)
        try LanguageConfiguration(entries: [edited, reopened.entries[1]]).save(to: url)
        let validBytes = try Data(contentsOf: url)
        let valid = try reopen(url, version: 32)
        precondition(valid.entries == [edited, neighbor])
        let revisedDescription = require(valid.entries[0].description)
        precondition(revisedDescription.clauseReadings.prefix(2) == description.clauseReadings.prefix(2))
        precondition(revisedDescription.clauseReadings[2].withScopeAndActs() == description.clauseReadings[2])
        precondition(revisedDescription.readings == description.readings && revisedDescription.writing == description.writing)
        precondition(revisedDescription.wholeFormsByReadingID == description.wholeFormsByReadingID)
        let after = try inspectQuestion(valid.entries[0], cues: cues, acts: [.question, .request, .request], allowed: "ceremony")
        precondition(before.map { $0[1] } == after.map { $0[1] })
        let neighborAfter = try inspectNeighbor(valid.entries[1])
        precondition(neighborAfter == neighborBefore)

        var invalid = revisedDescription.clauseReadings
        var selections = invalid[2].usageSelections
        selections[0] = .init(restrictionID: "setting", wordID: "give",
                              context: .init(register: cues[2], participants: [.addressee: "neighbor-listener"]))
        invalid[2] = invalid[2].withUsageSelections(selections)
        do {
            let candidate = try replacing(valid.entries[0], clauses: require(revisedDescription.clauses), interpretations: invalid)
            try LanguageConfiguration(entries: [candidate, valid.entries[1]]).save(to: url)
            preconditionFailure("Expected a foreign participant to fail validation")
        } catch LanguageConfigurationError.invalidField(let owner, let path, let reason) {
            let expected = ["description", "clauseReadings", "2", "usageSelections", "0", "context", "participants", "addressee"]
            precondition(owner == language.id && path == expected && reason == "unknown participant in this reading")
            if cues[0] == "conversation" { print("Rejected \(language.id) at \(path.joined(separator: "/")).") }
        }
        let recovered = try reopen(url, version: 32)
        let recoveredBytes = try Data(contentsOf: url)
        precondition(recovered.entries == valid.entries && recoveredBytes == validBytes)
        let recoveredChecks = try inspectQuestion(recovered.entries[0], cues: cues, acts: [.question, .request, .request], allowed: "ceremony")
        precondition(recoveredChecks == after)
        precondition(recovered.languages.map(\.id) == [question.language.id, neighbor.language.id])
        precondition(recovered.languages.map(\.alias) == ["English", "English"])
        precondition(recovered.languages.allSatisfy { $0.relations == [.init(kind: .dialectOf, targetLanguageID: "en")] })
        precondition(recovered.families.map { $0.members.map(\.id) } == [[question.language.id, neighbor.language.id]])
        return recovered
    }

    static func inspectNeighbor(_ entry: LanguageConfiguration.Entry) throws -> UsageRestrictionCheck {
        let description = require(entry.description)
        let clauses = require(description.clauses)
        let dictionary = try description.dictionaryWithUsageRestrictions(clauses.usageRestrictions, links: clauses.usageRestrictionLinks)
        let word = require(dictionary.inspectDictionaryEntry("give"))
        precondition(word.languageID == entry.language.id && word.entry.senses.first?.gloss == "hand over")
        precondition(word.uses.first?.cell?.id == "imperative")
        precondition(word.usageLinks.map(\.restriction.requirements) == [[.init(.register, allowedValues: ["neighbor"])]])
        precondition(dictionary.lookupDictionarySpelling("Give it.", in: "latin").first?.links.first?.scope == .reading)
        precondition(dictionary.lookupDictionarySpelling(text, in: "latin").isEmpty)
        let interpretation = require(description.clauseReadings.first)
        let checks = try description.checkSavedUsage(in: interpretation, language: entry.language)
        precondition(checks.map(\.check.outcome) == [.fits])
        precondition(checks.first?.check.participants[.addressee]?.id == "neighbor-listener")
        return require(checks.first)
    }

    static func inspectQuestion(
        _ entry: LanguageConfiguration.Entry, cues: [String?], acts: [SpeechAct.Kind?], allowed: String
    ) throws -> [[UsageRestrictionCheck]] {
        let description = require(entry.description)
        let clauses = require(description.clauses)
        let dictionary = try description.dictionaryWithUsageRestrictions(clauses.usageRestrictions, links: clauses.usageRestrictionLinks)
        let give = require(dictionary.inspectDictionaryEntry("give"))
        let selected = require(give.uses.first)
        let reading = require(dictionary.inspectDictionaryReading("utterance"))
        let exact = require(give.usageLinks(forFormID: "base"))
        precondition(exact == give.usageLinks && exact.map(\.link.formID) == ["base", nil])
        precondition(exact.map(\.restriction.requirements) == Array(repeating: [.init(.register, allowedValues: [allowed])], count: 2))
        precondition(give.usageLinks(forFormID: "foreign") == nil)
        precondition(selected.form?.id == "base" && selected.cell?.id == "bare")
        precondition(selected.wholeForm?.spokenPositions == [.init(readingID: "utterance", wordIndex: 2)])
        precondition(selected.usageLinks == exact && reading.uses.first?.usageLinks == exact)
        let spoken = dictionary.lookupDictionarySpeech(questionWords)
        precondition(spoken.forms.isEmpty && spoken.readings == [reading])
        precondition(dictionary.lookupDictionarySpeech(["give"]).forms.map(\.usageLinks) == [exact])
        let spelling = require(dictionary.lookupDictionarySpelling(text, in: "latin").first)
        precondition(spelling.links.map(\.scope) == [.reading] && spelling.links.compactMap(\.reading) == [reading])
        precondition(reading.expressionUses.map(\.interpretationIndex) == Array(acts.indices))
        precondition(reading.expressionUses.allSatisfy {
            $0.resolvedUse.sense.id == "relinquish" && $0.componentUses.first?.usageLinks == exact &&
                $0.resolvedUse.arguments.map(\.argument.realization) == [.overt(.word("it"))]
        })

        precondition(description.clauseReadings.count == acts.count)
        return try description.clauseReadings.enumerated().map { index, interpretation in
            let act = require(try description.resolveSavedSpeechActs(in: interpretation, language: entry.language).first)
            precondition(act.form == .interrogative && act.primary == acts[index] && act.construction?.syntax.outcome == .fits)
            let scope = require(try description.resolveSavedScopes(in: interpretation, language: entry.language).first)
            precondition(interpretation.scopeBindings.isEmpty && scope.scope == .unspecified)
            precondition(scope.event.roles.map(\.participant.id) == ["listener", "possession"])
            precondition(scope.event.roles.map(\.argument?.id) == ["subject", "object"])
            let checks = try description.checkSavedUsage(in: interpretation, language: entry.language)
            let cue = cues[index]
            let expected: UsageCheck.Outcome
            if let cue { expected = cue == allowed ? .fits : .conflicts } else { expected = .insufficientInformation }
            precondition(checks.map(\.check.outcome) == [expected, .unconstrained])
            precondition(checks.first?.check.requirementChecks.map(\.observedValue) == [cue])
            precondition(checks.first?.check.participants[.addressee]?.id == "listener")
            precondition(checks.first?.links == exact.map(\.link))
            return checks
        }
    }

    static func makeEntry(
        language: Language, clauses: ClauseStructure, reading: PreparedGrammaticalReading, interpretations: [ClauseReading], text: String,
        coverage: [String: [WordStructure.WholeFormCoverage]] = [:]
    ) throws -> LanguageConfiguration.Entry {
        let system = WritingSystem(id: "latin", direction: .leftToRight, spellings: [.init(id: "sentence", text: text)])
        let link = WritingDescription.Link(
            id: "sentence-link", systemID: system.id, spellingID: "sentence",
            spokenFormIDs: reading.phrase.forms, grammaticalReadingID: reading.id
        )
        let writing = try WritingDescription.withWholeFormCoverage(
            language: language, words: clauses.words, systems: [system], readings: [reading], links: [link], wholeFormsByReadingID: coverage
        )
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses, readings: [reading], clauseReadings: interpretations,
            writing: writing, wholeFormsByReadingID: coverage
        )
        return try .init(language: language, description: description, familyName: "English examples")
    }

    static func makeLanguage(id: String, name: String, forms: [String]) throws -> Language {
        // Opaque segments keep the fixture focused on coverage and supplied interpretations.
        let segment = Phoneme(id: "token", kind: .vowel(.init(initialQuality: .init(
            height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked
        ))), phonation: .modal, nasality: .oral, quantity: .unmarked)
        let spoken = try forms.map { id in
            (id, try PhonologicalForm(id: id, syllables: [.init(nucleus: [segment.id], stress: .unannotated)]))
        }
        var language = try Language(
            id: id, name: name, phonologicalForms: Dictionary(uniqueKeysWithValues: spoken),
            phonology: .init(phonemes: [segment.id: segment]), relations: [.init(kind: .dialectOf, targetLanguageID: "en")]
        )
        language.alias = "English"
        return language
    }

    static func makeNeighborEntry() throws -> LanguageConfiguration.Entry {
        let surface = ["give", "it"]
        let language = try makeLanguage(id: "en-gb-i01", name: "UK English example", forms: surface)
        let clauses = try makeStructure(for: language, cell: "imperative", gloss: "hand over", question: false)
        let reading = try makeReading(surface, language: language, cell: "imperative", whole: false)
        let clause = ClauseReading.Clause(id: "neighbor", predicateWordID: "give", arguments: [
            .init(id: "object", relationID: "object", realization: .overt(.word("it")))
        ])
        let interpretation = ClauseReading(grammarReading: reading, clauses: [clause],
                                           participants: [.init(id: "neighbor-listener")], wordOrder: surface)
        return try makeEntry(language: language, clauses: clauses, reading: reading, interpretations: [interpretation], text: "Give it.")
    }

    static func makeQuestionEntry() throws -> LanguageConfiguration.Entry {
        let language = try makeLanguage(id: "en-us-i01", name: "US English example", forms: questionWords)
        let clauses = try makeStructure(for: language, cell: "bare", gloss: "transfer possession", question: true)
        let reading = try makeReading(questionWords, language: language, cell: "bare", whole: true)
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "give", phraseID: "sentence", arguments: [
            .init(id: "subject", relationID: "subject", realization: .overt(.word("you"))),
            .init(id: "object", relationID: "object", realization: .overt(.word("it")))
        ], argumentsComplete: true)
        let event = ClauseReading.Event(id: "event", clauseID: clause.id, roles: [
            .init(roleID: "actor", participantID: "listener", argumentID: "subject"),
            .init(roleID: "affected", participantID: "possession", argumentID: "object")
        ])
        let assignment = ClauseStructure.ConstructionAssignment(clauseID: clause.id, form: .interrogative, slots: [
            .init(slotID: "modal", occurrences: [.member(.word("could"))]),
            .init(slotID: "subject", occurrences: [.argument("subject")]),
            .init(slotID: "predicate", occurrences: [.member(.word("give"))]),
            .init(slotID: "object", occurrences: [.argument("object")]),
            .init(slotID: "particle", occurrences: [.member(.word("up"))])
        ])
        let use = MultiwordExpression.Use(id: "use", clauseID: clause.id, expressionID: "give-up", senseID: "relinquish", components: [
            .init(componentID: "verb", wordID: "give"), .init(componentID: "particle", wordID: "up")
        ], arguments: [.init(positionID: "object", argumentID: "object")])
        let interpretation = ClauseReading.withConstructionSelections(
            grammarReading: reading, clauses: [clause], phrases: [.init(id: "sentence", members: questionWords.map(ClauseReading.Member.word))],
            events: [event], participants: [.init(id: "listener"), .init(id: "possession")], wordOrder: questionWords,
            constructionSelections: [.init(patternID: "modal-question", assignment: assignment)]
        ).withMeaningSelections(expressionUses: [use], eventBindings: [.init(eventID: event.id, predicate: .expression(useID: use.id))])
        let claims: [WordStructure.WholeFormCoverage] = [
            .init(grammaticalWordID: "give", spokenPositions: [.init(readingID: reading.id, wordIndex: 2)])
        ]
        return try makeEntry(
            language: language, clauses: clauses, reading: reading, interpretations: [
                interpretation.withScopeAndActs(speechActs: [.init(clauseID: clause.id, primary: .question)]),
                interpretation.withScopeAndActs(speechActs: [.init(clauseID: clause.id, primary: .request)]),
                interpretation
            ], text: text, coverage: [reading.id: claims]
        )
    }

    static func makeReading(
        _ surface: [String], language: Language, cell: String, whole: Bool
    ) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "spoken", forms: surface, boundaries: surface.dropFirst().map { _ in .word })
        let words: [PreparedGrammaticalReading.Word] = surface.map { id in
            switch id {
            case "give":
                .withLexicalReference(id: id, reference: .selectingCell(entryID: "give", cellID: cell, formID: "base", senseID: "transfer"))
            case "up":
                .withLexicalReference(id: id, reference: .init(entryID: "up", formID: "particle"))
            default:
                .init(id: id)
            }
        }
        let morphemes: [PreparedGrammaticalReading.MorphemeOccurrence] = surface.enumerated().compactMap { index, id in
            if whole && id == "give" { return nil }
            return .init(id: "unit-\(id)", morphemeID: "unit", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: 0..<1)])
        }
        return .init(id: "utterance", languageID: language.id, phrase: phrase, words: words, morphemes: morphemes)
    }

    static func makeStructure(for language: Language, cell: String, gloss: String, question: Bool) throws -> ClauseStructure {
        let grammar = try Grammar(languageID: language.id, categories: ["verb-form": ["base"]], morphemes: [.init(id: "unit")])
        let give = WordEntry.withParadigm(id: "give", senses: [.init(id: "transfer", gloss: gloss)], forms: [
            .init(id: "base", phonologicalFormIDs: ["give"])
        ], cells: [.init(id: cell, values: ["verb-form": "base"], formIDs: ["base"])])
        if !question {
            return try ClauseStructure(words: .init(grammar: grammar, entries: [give]), relationIDs: ["object"], roleIDs: [])
        }
        let up = WordEntry(id: "up", senses: [], forms: [.init(id: "particle", phonologicalFormIDs: ["up"])])
        let pattern = ClauseStructure.ClausePattern(id: "modal-question", form: .interrogative, slots: [
            .init(id: "modal", allowedFillers: [.word]),
            .init(id: "subject", allowedFillers: [.word], relationID: "subject"),
            .init(id: "predicate", allowedFillers: [.lexicalEntry("give")]),
            .init(id: "object", allowedFillers: [.word], relationID: "object"),
            .init(id: "particle", allowedFillers: [.lexicalEntry("up")])
        ], orderAlternatives: [.init(id: "modal-before-subject", constraints: [
            .init(earlierSlotID: "modal", laterSlotID: "subject"), .init(earlierSlotID: "subject", laterSlotID: "predicate"),
            .init(earlierSlotID: "predicate", laterSlotID: "object"), .init(earlierSlotID: "object", laterSlotID: "particle")
        ])])
        let clauses = try ClauseStructure.withPatterns(
            words: .init(grammar: grammar, entries: [give, up]), relationIDs: ["subject", "object"], roleIDs: ["actor", "affected"],
            clausePatterns: [pattern]
        )
        return try clauses.withExpressionDeclarations([.init(
            id: "give-up", senses: [.init(id: "relinquish", gloss: "give up possession")],
            components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
            argumentPositions: [.init(id: "object", relationID: "object")]
        )])
    }

    static func reopen(_ url: URL, version: Int) throws -> LanguageConfiguration {
        let header = try JSONDecoder().decode(SchemaHeader.self, from: Data(contentsOf: url))
        precondition(header.schemaVersion == version)
        return try LanguageConfiguration.load(from: url)
    }

    static func replacing(
        _ entry: LanguageConfiguration.Entry, clauses: ClauseStructure, interpretations: [ClauseReading]
    ) throws -> LanguageConfiguration.Entry {
        let old = require(entry.description)
        let updated = try LanguageDescription.withWholeFormCoverage(
            language: entry.language, clauses: clauses, readings: old.readings, clauseReadings: interpretations,
            writing: old.writing, wholeFormsByReadingID: old.wholeFormsByReadingID
        )
        return try .init(language: entry.language, description: updated, familyName: entry.familyName)
    }

    static func require<T>(_ value: T?) -> T {
        guard let value else { preconditionFailure("Expected authored example evidence") }
        return value
    }

    static func setting(for language: Language, allowed: String) -> UsageRestriction {
        .init(id: "setting", languageID: language.id, requirements: [.init(.register, allowedValues: [allowed])])
    }

    static func storeNeighborUsage(_ entry: LanguageConfiguration.Entry) throws -> LanguageConfiguration.Entry {
        let description = require(entry.description)
        let input = setting(for: entry.language, allowed: "neighbor")
        let clauses = try require(description.clauses).withUsageRestrictions([input], links: [
            .init(languageID: entry.language.id, restrictionID: input.id, entryID: "give", formID: "base")
        ])
        let readings = description.clauseReadings.map {
            $0.withUsageSelections([
                .init(restrictionID: input.id, wordID: "give",
                      context: .init(register: "neighbor", participants: [.addressee: "neighbor-listener"]))
            ])
        }
        return try replacing(entry, clauses: clauses, interpretations: readings)
    }
}
