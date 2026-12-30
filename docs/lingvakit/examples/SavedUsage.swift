import Foundation
import LingvaKit

@main
struct SavedUsage {
    static func main() throws {
        let output = CommandLine.arguments.dropFirst().first
        let destination = output.map { URL(fileURLWithPath: $0) } ?? scratchFile()
        defer {
            if output == nil { try? FileManager.default.removeItem(at: destination) }
        }

        let german = try germanExample()
        let japanese = try japaneseExample()
        let configuration = try LanguageConfiguration(entries: [german, japanese])
        try configuration.save(to: destination)
        let reopened = try LanguageConfiguration.load(from: destination)
        precondition(reopened.entries == configuration.entries)

        let germanChecks = try check(reopened.entries[0])
        precondition(germanChecks.map { $0.map(\.check.outcome) } == [[.fits], [.fits], [.fits], []])
        precondition(germanChecks[2][0].check.context.addresseeCount == nil)
        print("German Sie fits polite address with no recorded addressee count.")

        let japaneseChecks = try check(reopened.entries[1])
        precondition(japaneseChecks.map { $0.map(\.check.outcome) } == [
            [.fits, .insufficientInformation], [.fits, .fits]
        ])
        let first = japaneseChecks[0][1].check
        precondition(first.participants[.addressee]?.id == "guest" && first.participants[.referent]?.id == "guest")
        precondition(first.requirementChecks[0].observedValue == nil)
        print("Japanese listener politeness fits while referent evidence is missing for the same participant.")
        print("A second interpretation of the same reading supplies both cues.")

        let revised = try reviseGerman(reopened.entries[0])
        let revisedURL = scratchFile()
        defer { try? FileManager.default.removeItem(at: revisedURL) }
        try LanguageConfiguration(entries: [revised, reopened.entries[1]]).save(to: revisedURL)
        let reopenedRevision = try LanguageConfiguration.load(from: revisedURL)
        precondition(reopenedRevision.entries == [revised, reopened.entries[1]])
        let revisedChecks = try check(reopenedRevision.entries[0])
        precondition(revisedChecks.map { $0.map(\.check.outcome) } == [[.fits], [.conflicts], [.conflicts], []])
        precondition(revisedChecks[0] == germanChecks[2])
        precondition(revisedChecks[1][0].links == germanChecks[1][0].links)
        precondition(revisedChecks[2][0].links == germanChecks[0][0].links)
        print("After reordering, one revision changes both familiar-address checks for du and ihr. Sie still fits.")

        try reopened.entries.forEach { entry in
            let splitURL = scratchFile()
            defer { try? FileManager.default.removeItem(at: splitURL) }
            try LanguageConfiguration(entries: [entry]).save(to: splitURL)
            let split = try LanguageConfiguration.load(from: splitURL)
            precondition(split.entries == [entry])
        }
        let original = try Data(contentsOf: destination)
        try reopened.save(to: destination)
        let savedAgain = try Data(contentsOf: destination)
        precondition(savedAgain == original)
        print("Single-variety splits and byte-stable saves retain the supplied usage evidence.")
    }
}

private extension SavedUsage {
    static func check(_ entry: LanguageConfiguration.Entry) throws -> [[UsageRestrictionCheck]] {
        guard let description = entry.description, let clauses = description.clauses else {
            preconditionFailure("Expected the saved grammatical description")
        }
        return try description.clauseReadings.map { interpretation in
            let checks = try description.checkSavedUsage(in: interpretation, language: entry.language)
            let adHoc = try interpretation.usageSelections.map { selection in
                if let coverage = description.wholeFormsByReadingID[interpretation.grammarReading.id] {
                    return try clauses.checkUsageRestrictionWithCoverage(
                        selection.restrictionID, restrictions: clauses.usageRestrictions, links: clauses.usageRestrictionLinks,
                        for: selection.wordID, context: selection.context, in: interpretation,
                        language: entry.language, wholeForms: coverage
                    )
                }
                return try clauses.checkUsageRestriction(
                    selection.restrictionID, restrictions: clauses.usageRestrictions, links: clauses.usageRestrictionLinks,
                    for: selection.wordID, context: selection.context, in: interpretation
                )
            }
            precondition(checks == adHoc)
            return checks
        }
    }

    static func germanExample() throws -> LanguageConfiguration.Entry {
        let fixture = try Fixture(id: "de-saved-usage", name: "German", forms: ["du", "ihr", "Sie"])
        let languageID = fixture.language.id
        let familiar = UsageRestriction(id: "familiar", languageID: languageID, requirements: [
            .init(.politeness(.addressee), allowedValues: ["familiar"])
        ])
        let polite = UsageRestriction(id: "polite", languageID: languageID, requirements: [
            .init(.politeness(.addressee), allowedValues: ["polite"])
        ])
        let clauses = try fixture.clauses.withUsageRestrictions([familiar, polite], links: [
            .init(languageID: languageID, restrictionID: familiar.id, entryID: "du"),
            .init(languageID: languageID, restrictionID: familiar.id, entryID: "ihr", formID: "ihr"),
            .init(languageID: languageID, restrictionID: polite.id, entryID: "Sie", formID: "Sie")
        ])
        let familiarContext = UsageContext(politeness: [.addressee: "familiar"])
        let politeContext = UsageContext(participants: [.addressee: "guest"], politeness: [.addressee: "polite"])
        let du = try fixture.reading(form: "du").withUsageSelections([
            .init(restrictionID: familiar.id, wordID: "target", context: familiarContext)
        ])
        let ihr = try fixture.reading(form: "ihr").withUsageSelections([
            .init(restrictionID: familiar.id, wordID: "target", context: familiarContext)
        ])
        let sie = try fixture.reading(form: "Sie")
        let politeSie = sie.withUsageSelections([.init(restrictionID: polite.id, wordID: "target", context: politeContext)])
        let description = try LanguageDescription(
            language: fixture.language, clauses: clauses, readings: [du, ihr, sie].map(\.grammarReading),
            clauseReadings: [du, ihr, politeSie, sie]
        )
        return try .init(language: fixture.language, description: description)
    }

    static func japaneseExample() throws -> LanguageConfiguration.Entry {
        let fixture = try Fixture(id: "ja-saved-usage", name: "Japanese", forms: ["食べます", "召し上がります", "先生"])
        let languageID = fixture.language.id
        let listener = UsageRestriction(id: "polite", languageID: languageID, requirements: [
            .init(.politeness(.addressee), allowedValues: ["polite"])
        ])
        let referent = UsageRestriction(id: "honorific", languageID: languageID, requirements: [
            .init(.politeness(.referent), allowedValues: ["honorific"])
        ])
        let clauses = try fixture.clauses.withUsageRestrictions([listener, referent], links: [
            .init(languageID: languageID, restrictionID: listener.id, entryID: "食べます"),
            .init(languageID: languageID, restrictionID: listener.id, entryID: "召し上がります", formID: "召し上がります"),
            .init(languageID: languageID, restrictionID: referent.id, entryID: "召し上がります")
        ])
        let shared = try fixture.reading(form: "召し上がります", detailedPrefix: "先生")
        let participants: [UsageContext.Role: String] = [.addressee: "guest", .referent: "guest"]
        let listenerOnly = UsageContext(participants: participants, politeness: [.addressee: "polite"])
        let bothCues = UsageContext(participants: participants, politeness: [.addressee: "polite", .referent: "honorific"])
        let interpretations = [listenerOnly, bothCues].map { context in
            shared.withUsageSelections([listener.id, referent.id].map { id in
                .init(restrictionID: id, wordID: "target", context: context)
            })
        }
        let coverage = WordStructure.WholeFormCoverage(
            grammaticalWordID: "target", spokenPositions: [.init(readingID: shared.grammarReading.id, wordIndex: 1)]
        )
        let description = try LanguageDescription.withWholeFormCoverage(
            language: fixture.language, clauses: clauses, readings: [shared.grammarReading], clauseReadings: interpretations,
            wholeFormsByReadingID: [shared.grammarReading.id: [coverage]]
        )
        return try .init(language: fixture.language, description: description)
    }

    static func reviseGerman(_ entry: LanguageConfiguration.Entry) throws -> LanguageConfiguration.Entry {
        guard let saved = entry.description, let clauses = saved.clauses else {
            preconditionFailure("Expected the saved German description")
        }
        let definitions = clauses.usageRestrictions.map { restriction in
            restriction.id == "familiar"
                ? UsageRestriction(id: restriction.id, languageID: entry.language.id,
                                   requirements: [.init(.politeness(.addressee), allowedValues: ["informal"])])
                : restriction
        }
        let revised = try clauses.withUsageRestrictions(definitions, links: clauses.usageRestrictionLinks)
        let reordered = [2, 1, 0, 3].map { saved.clauseReadings[$0] }
        let description = try LanguageDescription(
            language: entry.language, clauses: revised, readings: saved.readings, clauseReadings: reordered
        )
        return try .init(language: entry.language, description: description)
    }

    static func scratchFile() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("saved-usage-\(UUID().uuidString).json")
    }
}

private struct Fixture {
    let clauses: ClauseStructure
    let language: Language

    init(id: String, name: String, forms: [String]) throws {
        // Opaque segments isolate the usage checks from phonological analysis.
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let segment = Phoneme(id: "p", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                              quantity: .unmarked)
        let phonology = try Phonology(phonemes: [segment.id: segment])
        let spoken = try forms.map { try PhonologicalForm(id: $0, syllables: [.init(nucleus: [segment.id], stress: .unannotated)]) }
        language = try Language(id: id, name: name, phonologicalForms: Dictionary(uniqueKeysWithValues: spoken.map { ($0.id, $0) }),
                                phonology: phonology)
        let grammar = try Grammar(languageID: id, categories: [:], morphemes: [.init(id: "word-unit")])
        let entries = forms.map { WordEntry(id: $0, senses: [], forms: [.init(id: $0, phonologicalFormIDs: [$0])]) }
        clauses = try ClauseStructure(words: WordStructure(grammar: grammar, entries: entries), relationIDs: [], roleIDs: [])
    }
}

private extension Fixture {
    func reading(form: String, detailedPrefix: String? = nil) throws -> ClauseReading {
        let forms = [detailedPrefix, form].compactMap { $0 }
        let phrase = try PhonologicalPhrase(id: form, forms: forms, boundaries: detailedPrefix == nil ? [] : [.word])
        let words = forms.enumerated().map { index, id in
            PreparedGrammaticalReading.Word.withLexicalReference(
                id: index == forms.count - 1 ? "target" : "prefix", reference: .init(entryID: id, formID: id)
            )
        }
        let detailedWordID = words[0].id
        let reading = PreparedGrammaticalReading(id: form, languageID: language.id, phrase: phrase, words: words, morphemes: [
            .init(id: "word-material", morphemeID: "word-unit", grammaticalWordID: detailedWordID,
                  spans: [.init(wordIndex: 0, segments: 0..<1)])
        ])
        return ClauseReading(grammarReading: reading, clauses: [.init(id: "clause", predicateWordID: "target")],
                             participants: [.init(id: "guest")], wordOrder: words.map(\.id))
    }
}
