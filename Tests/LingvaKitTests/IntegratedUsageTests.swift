import Foundation
import LingvaKit
import XCTest

final class IntegratedUsageTests: XCTestCase {
    func testReopenedUsageAndIntentKeepTheirOwnEvidence() throws {
        let expectedActs: [SpeechAct.Kind?] = [.question, .request, nil]
        let main = try makeEntry(id: "main-variety", clauseID: "main", cellID: "bare", acts: expectedActs)
        let neighbor = try makeEntry(id: "neighbor-variety", clauseID: "neighbor", cellID: "neighbor-bare", acts: [.request])
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("examples.json")
            try [[main, neighbor], [neighbor, main]].forEach { entries in
                let original = try Schema26TestDocument.save(entries, at: url, version: 31)
                let reopened = try LanguageConfiguration.load(from: url)
                XCTAssertEqual(reopened.entries, entries)
                XCTAssertEqual(reopened.languages.map(\.alias), ["English", "English"])
                XCTAssertEqual(reopened.entries.map(\.familyName), ["English examples", "English examples"])
                XCTAssertEqual(reopened.families.map { family in family.members.map(\.id) }, [entries.map(\.language.id)])
                let question = try XCTUnwrap(reopened.entries.first { $0.language.id == main.language.id })
                let comparison = try XCTUnwrap(reopened.entries.first { $0.language.id == neighbor.language.id })
                XCTAssertEqual(comparison.language.relations, [.init(kind: .dialectOf, targetLanguageID: "english")])
                XCTAssertEqual(question.language.relations, [.init(kind: .descendsFrom, targetLanguageID: "older-english")])

                try inspect(question, cellID: "bare", acts: expectedActs, allowedRegister: "conversation")
                try inspect(comparison, cellID: "neighbor-bare", acts: [.request], allowedRegister: "ceremony")
                XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: url, version: 31), original)
            }
        }
    }

    func testRevisingAnInterpretationRejectsForeignClauseAndPreservesSavedBytes() throws {
        let main = try makeEntry(id: "main-variety", clauseID: "main", cellID: "bare", acts: [.question, .request, nil])
        let neighbor = try makeEntry(id: "neighbor-variety", clauseID: "neighbor", cellID: "neighbor-bare", acts: [.request])
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("last-valid.json")
            let candidateURL = directory.appendingPathComponent("invalid-candidate.json")
            try [[main, neighbor], [neighbor, main]].forEach { entries in
                let oldBytes = try Schema26TestDocument.save(entries, at: url, version: 31)
                let reopened = try LanguageConfiguration.load(from: url)
                let index = try XCTUnwrap(reopened.entries.firstIndex { $0.language.id == main.language.id })
                var revised = reopened.entries
                revised[index] = try replacingAct(in: revised[index], at: 2, clauseID: "main")
                let validBytes = try Schema26TestDocument.save(revised, at: url, version: 31)
                XCTAssertNotEqual(validBytes, oldBytes)

                let saved = try LanguageConfiguration.load(from: url)
                let before = try XCTUnwrap(reopened.entries[index].description)
                let after = try XCTUnwrap(saved.entries[index].description)
                XCTAssertEqual(saved.entries, revised)
                XCTAssertEqual(saved.entries[1 - index], neighbor)
                XCTAssertEqual(after.clauseReadings.prefix(2), before.clauseReadings.prefix(2))
                XCTAssertEqual(after.clauseReadings[2].withScopeAndActs(), before.clauseReadings[2])
                XCTAssertEqual(after.readings, before.readings)
                XCTAssertEqual(after.writing, before.writing)
                XCTAssertEqual(after.wholeFormsByReadingID, before.wholeFormsByReadingID)
                try inspect(saved.entries[index], cellID: "bare", acts: [.question, .request, .request], allowedRegister: "conversation")

                let field = ["description", "clauseReadings", "2", "speechActs", "0", "clauseID"]
                XCTAssertThrowsError(try {
                    var candidate = saved.entries
                    candidate[index] = try replacingAct(in: candidate[index], at: 2, clauseID: "neighbor")
                    try LanguageConfiguration(entries: candidate).save(to: url)
                }()) { error in
                    switch error {
                    case let LanguageConfigurationError.invalidField(owner, path, reason):
                        XCTAssertEqual(owner, main.language.id)
                        XCTAssertEqual(path, field)
                        XCTAssertEqual(reason, "unknown clause `neighbor`")
                    default:
                        XCTFail("Expected an indexed clause reference error, got \(error)")
                    }
                }

                // Loading an independently written invalid candidate adds the collection index.
                let indexedField = ["data", String(index)] + field
                let candidate = try Schema26TestDocument.replacing(
                    indexedField, with: "neighbor", in: Schema26TestDocument.object(from: validBytes)
                )
                try Schema26TestDocument.write(candidate, to: candidateURL)
                Schema26TestDocument.assertInvalid(candidateURL, owner: main.language.id, path: indexedField,
                                                   reason: "unknown clause `neighbor`")

                XCTAssertEqual(try Data(contentsOf: url), validBytes)
                let recovered = try LanguageConfiguration.load(from: url)
                XCTAssertEqual(recovered.entries, saved.entries)
                try inspect(recovered.entries[index], cellID: "bare", acts: [.question, .request, .request], allowedRegister: "conversation")
            }
        }
    }
}

private extension IntegratedUsageTests {
    static let sentence = "Could you give it up?"

    func inspect(
        _ entry: LanguageConfiguration.Entry, cellID: String, acts: [SpeechAct.Kind?], allowedRegister: String
    ) throws {
        let description = try XCTUnwrap(entry.description)
        let clauses = try XCTUnwrap(description.clauses)
        let prepared = try XCTUnwrap(description.readings.first)
        let claims = try XCTUnwrap(description.wholeFormsByReadingID[prepared.id])
        let word = try XCTUnwrap(description.inspectDictionaryEntry("give"))
        let reading = try XCTUnwrap(description.inspectDictionaryReading(prepared.id))
        XCTAssertEqual(word.languageID, entry.language.id)
        XCTAssertEqual(word.uses.map(\.form?.id), ["give"])
        XCTAssertEqual(word.uses.map(\.cell?.id), [cellID])
        XCTAssertEqual(word.uses.compactMap(\.wholeForm), claims)
        XCTAssertEqual(claims.first?.spokenPositions, [.init(readingID: prepared.id, wordIndex: 2)])
        XCTAssertEqual(reading.reading, prepared)
        XCTAssertEqual(prepared.phrase.forms, ["could", "you", "give", "it", "up"])
        let speech = description.lookupDictionarySpeech(prepared.phrase.forms)
        XCTAssertTrue(speech.forms.isEmpty)
        XCTAssertEqual(speech.readings, [reading])
        XCTAssertEqual(description.lookupDictionarySpeech(["give"]).forms.map(\.form.id), ["give"])
        let spelling = try XCTUnwrap(description.lookupDictionarySpelling(Self.sentence, in: "latin").first)
        XCTAssertEqual(spelling.links.map(\.scope), [.reading])
        XCTAssertEqual(spelling.links.compactMap(\.reading), [reading])
        XCTAssertEqual(word.spellings.map(\.spelling.text), [Self.sentence])
        XCTAssertEqual(word.spellings.flatMap(\.links).map(\.scope), [.reading])
        XCTAssertEqual(reading.expressionUses.map(\.interpretationIndex), Array(acts.indices))
        XCTAssertEqual(reading.expressionUses.map(\.resolvedUse.sense.id), Array(repeating: "abandon", count: acts.count))

        let restriction = UsageRestriction(id: "setting", languageID: entry.language.id, requirements: [
            .init(.register, allowedValues: [allowedRegister])
        ])
        let links: [UsageRestriction.Link] = [
            .init(languageID: entry.language.id, restrictionID: restriction.id, entryID: "give", formID: "give")
        ]
        let actualActs = try description.clauseReadings.map { interpretation in
            let act = try XCTUnwrap(description.resolveSavedSpeechActs(in: interpretation, language: entry.language).first)
            XCTAssertEqual(act.form, .interrogative)
            XCTAssertEqual(act.construction?.syntax.outcome, .fits)
            XCTAssertTrue(interpretation.scopeBindings.isEmpty)
            let scope = try XCTUnwrap(description.resolveSavedScopes(in: interpretation, language: entry.language).first)
            XCTAssertEqual(scope.scope, .unspecified)
            XCTAssertEqual(scope.event.roles.map(\.participant.id), ["listener", "effort"])
            XCTAssertEqual(scope.event.roles.map(\.argument?.id), ["subject", "theme"])
            switch scope.event.predicate {
            case let .expression(use):
                XCTAssertEqual(use.sense.id, "abandon")
                XCTAssertEqual(use.components.map(\.word.id), ["give", "up"])
                XCTAssertEqual(use.arguments.map(\.argument.realization), [.overt(.word("it"))])
            case .word:
                XCTFail("Expected the selected expression predicate")
            }
            let registers: [String?] = ["conversation", "ceremony", nil]
            let results = try registers.map { register in
                let context = UsageContext(register: register, participants: [.addressee: "listener"])
                let result = try clauses.checkUsageRestrictionWithCoverage(
                    restriction.id, restrictions: [restriction], links: links, for: "give", context: context,
                    in: interpretation, language: entry.language, wholeForms: claims
                )
                XCTAssertEqual(result.check.participants[.addressee]?.id, "listener")
                XCTAssertEqual(result.check.requirementChecks.map(\.observedValue), [register])
                return result.check.outcome
            }
            XCTAssertEqual(results, registers.map { register in
                guard let register else { return .insufficientInformation }
                return register == allowedRegister ? .fits : .conflicts
            })
            return act.primary
        }
        XCTAssertEqual(actualActs, acts)
    }

    func makeEntry(id: String, clauseID: String, cellID: String, acts: [SpeechAct.Kind?]) throws -> LanguageConfiguration.Entry {
        let fixture = try SavedScopeAndActsFixture(languageID: id)
        let sample = try fixture.givingUp(mixed: true, clauseID: clauseID)
        let base = fixture.clauses
        let question = sample.reading
        let prepared = question.grammarReading
        let relations: [LanguageRelation] = switch clauseID {
        case "main": [.init(kind: .descendsFrom, targetLanguageID: "older-english")]
        default: [.init(kind: .dialectOf, targetLanguageID: "english")]
        }
        // The labels and typed relations here supply fixture metadata.
        var language = try Language(id: id, name: id, phonologicalForms: fixture.language.phonologicalForms,
                                    phonology: fixture.language.phonology, relations: relations)
        language.alias = "English"

        let grammar = try Grammar(languageID: id, categories: ["verb-form": ["base"]], morphemes: [.init(id: "unit")])
        let entries = base.words.entries.map { entry in
            guard entry.id == "give" else { return entry }
            return WordEntry.withParadigm(id: entry.id, senses: entry.senses, forms: entry.forms, cells: [
                .init(id: cellID, values: ["verb-form": "base"], formIDs: ["give"])
            ])
        }
        let words = try WordStructure(grammar: grammar, entries: entries)
        let clauses = try ClauseStructure.withPatterns(
            words: words, relationIDs: base.relationIDs, roleIDs: base.roleIDs, clausePatterns: base.clausePatterns
        ).withExpressionDeclarations(base.expressions)
        let reading = PreparedGrammaticalReading(
            id: prepared.id, languageID: id, phrase: prepared.phrase, words: prepared.words.map { word in
                guard word.id == "give" else { return word }
                return .withLexicalReference(id: word.id, reference: .selectingCell(entryID: "give", cellID: cellID, formID: "give"))
            }, morphemes: prepared.morphemes
        )
        let interpretation = ClauseReading.withConstructionSelections(
            grammarReading: reading, clauses: question.clauses, phrases: question.phrases, events: question.events,
            participants: question.participants, wordOrder: question.wordOrder, constructionSelections: question.constructionSelections
        ).withMeaningSelections(expressionUses: question.expressionUses, eventBindings: question.eventBindings)
        let coverage = [reading.id: sample.wholeForms]
        let writing = try WritingDescription.withWholeFormCoverage(
            language: language, words: words, systems: [.init(id: "latin", spellings: [.init(id: "sentence", text: Self.sentence)])],
            readings: [reading], links: [
                .init(id: "use", systemID: "latin", spellingID: "sentence", spokenFormIDs: prepared.phrase.forms,
                      grammaticalReadingID: reading.id)
            ], wholeFormsByReadingID: coverage
        )
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses, readings: [reading], clauseReadings: acts.map { primary in
                interpretation.withScopeAndActs(speechActs: primary.map { [.init(clauseID: clauseID, primary: $0)] } ?? [])
            }, writing: writing, wholeFormsByReadingID: coverage
        )
        return try .init(language: language, description: description, familyName: "English examples")
    }

    func replacingAct(in entry: LanguageConfiguration.Entry, at index: Int, clauseID: String) throws -> LanguageConfiguration.Entry {
        let old = try XCTUnwrap(entry.description)
        var interpretations = old.clauseReadings
        interpretations[index] = interpretations[index].withScopeAndActs(speechActs: [.init(clauseID: clauseID, primary: .request)])
        let edited = try LanguageDescription.withWholeFormCoverage(
            language: entry.language, words: old.words, clauses: old.clauses, readings: old.readings, clauseReadings: interpretations,
            writing: old.writing, wholeFormsByReadingID: old.wholeFormsByReadingID
        )
        return try .init(language: entry.language, description: edited, familyName: entry.familyName)
    }
}
