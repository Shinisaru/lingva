import Foundation
import LingvaKit
import XCTest

final class MixedEventMeaningTests: XCTestCase {
    func testActiveAndPassiveWordBindingsKeepParticipantsWhileRelationsChange() throws {
        let fixture = try Fixture()
        try [Voice.active, .passive].forEach { voice in
            let sample = try fixture.opening(voice: voice)
            let detailed = try fixture.opening(voice: voice, wholeWords: [])
            let result = try XCTUnwrap(fixture.resolve([openBinding], sample).first)
            XCTAssertEqual([result], try fixture.clauses.resolveEventMeanings([openBinding], in: detailed.reading))
            XCTAssertEqual(try fixture.resolve([openBinding], detailed), [result])
            let word = try XCTUnwrap(sample.reading.grammarReading.words.first { $0.id == "opened" })
            XCTAssertEqual(result.predicate, .word(word: word, sense: .init(id: "unfasten", gloss: "make open")))
            XCTAssertEqual(word.lexicalReference?.formID, voice == .active ? "past" : "past-participle")
            XCTAssertEqual(result.roles.map(\.role.roleID), ["actor", "affected"])
            XCTAssertEqual(result.roles.map(\.participant.id), ["child", "door"])
            XCTAssertEqual(result.roles.compactMap(\.argument?.relationID),
                           voice == .active ? ["subject", "object"] : ["oblique", "subject"])
        }
    }

    func testCoverageMustValidateEvenWithoutAnyExpressionOrEventBindings() throws {
        let fixture = try Fixture()
        let sample = try fixture.givingUp()
        let foreign = MeaningBinding(eventID: "unknown-event", predicate: .word(wordID: "unknown", senseID: "unknown"))
        let path = ["wholeForms", "0", "spokenPositions", "0"]
        let cases: [([Claim], [String], String)] = [
            ([claim("gave", readingID: "another-reading", at: 1)], path + ["readingID"], "spoken position belongs to another reading"),
            ([claim("gave", at: 2)], path, "spoken position overlaps a morpheme span"),
            ([claim("gave", at: Int.max)], path + ["wordIndex"], "spoken position is outside the phrase")
        ]
        cases.forEach { claims, field, reason in
            assertGrammarError(field, reason: reason) { try fixture.resolve([foreign], sample, claims: claims) }
            assertGrammarError(field, reason: reason) { try fixture.resolve([], sample, claims: claims) }
        }

        let gap = try fixture.givingUp(objectSpan: nil, objectRealization: .unknown)
        assertAnalysisError(["forms", "2", "segments", "0"], reason: "input segment has no morpheme owner") {
            try fixture.resolve([], gap)
        }
        let malformed = try fixture.givingUp(objectSpan: 0..<2)
        assertAnalysisError(["morphemes", "1", "spans", "0", "segments"], reason: "span extends past the input segments of word 2") {
            try fixture.resolve([foreign], malformed)
        }
        let foreignLanguage = try Language(id: "foreign", name: "Foreign", phonologicalForms: fixture.language.phonologicalForms,
                                           phonology: fixture.language.phonology)
        assertGrammarError(["languageID"], reason: "phonology belongs to another variety") {
            try fixture.clauses.resolveEventMeaningsWithCoverage([], in: sample.reading, language: foreignLanguage, wholeForms: sample.claims)
        }
    }

    func testExpressionBindingPreservesPastCellSenseAndSeparateObject() throws {
        let fixture = try Fixture()
        let mixed = try fixture.givingUp()
        let detailed = try fixture.givingUp(wholeWords: [])
        let binding = MeaningBinding(eventID: "giving-up", predicate: .expression(useID: "use"))
        let resolved = try XCTUnwrap(fixture.resolve([binding], mixed, uses: [use()], declarations: [giveUp]).first)
        XCTAssertEqual([resolved], try fixture.clauses.resolveEventMeanings(
            [binding], expressionUses: [use()], expressionDeclarations: [giveUp], in: detailed.reading
        ))
        XCTAssertEqual(try fixture.resolve([binding], detailed, uses: [use()], declarations: [giveUp]), [resolved])
        let expression = try expressionPredicate(in: resolved)
        XCTAssertEqual(expression.sense.id, "abandon")
        XCTAssertEqual(expression.components.map(\.word.id), ["gave", "up"])
        let gave = try XCTUnwrap(expression.components.first?.word)
        let reference = try XCTUnwrap(gave.lexicalReference)
        XCTAssertEqual(reference.entryID, "give")
        XCTAssertEqual(reference.formID, "gave")
        XCTAssertEqual(reference.cellID, "past")
        XCTAssertEqual(expression.arguments.first?.argument.id, "theme")
        XCTAssertEqual(expression.arguments.first?.argument.realization, .overt(.word("it")))
        XCTAssertEqual(resolved.roles.map(\.participant.id), ["woman", "effort"])
        XCTAssertTrue(try fixture.resolve([], mixed, uses: [use()], declarations: [giveUp]).isEmpty)
        let ordinary = try XCTUnwrap(fixture.resolve([.init(eventID: "giving-up", predicate: .word(wordID: "gave", senseID: "transfer"))],
                                                     mixed).first)
        XCTAssertEqual(ordinary.predicate, .word(word: gave, sense: .init(id: "transfer", gloss: "transfer possession")))
    }

    func testForeignEventPredicateAndRoleReferencesStayInterpretationLocal() throws {
        let fixture = try Fixture()
        let sample = try fixture.givingUp()
        let usePath = ["eventBindings", "0", "predicate", "useID"]
        let selection = MeaningBinding(eventID: "giving-up", predicate: .expression(useID: "use"))
        assertGrammarError(usePath, reason: "expression use does not belong to the event's clause") {
            try fixture.resolve([selection], sample)
        }
        assertGrammarError(usePath, reason: "expression use does not belong to the event's clause") {
            try fixture.resolve([selection], sample, uses: [use(clauseID: "other")], declarations: [giveUp])
        }
        let matches = try fixture.resolve(
            [MeaningBinding(eventID: "other-event", predicate: .expression(useID: "use")), selection],
            sample, uses: [use(clauseID: "other", senseID: "relinquish"), use()], declarations: [giveUp]
        )
        XCTAssertEqual(matches.map(\.event.id), ["other-event", "giving-up"])
        XCTAssertEqual(try matches.map { try expressionPredicate(in: $0).sense.id }, ["relinquish", "abandon"])
        XCTAssertEqual(try matches.map { try expressionPredicate(in: $0).arguments.first?.argument.realization },
                       [.unknown, .overt(.word("it"))])

        assertGrammarError(["uses", "0", "senseID"], reason: "sense does not belong to selected expression") {
            try fixture.resolve([selection], sample, uses: [use(senseID: "transfer")], declarations: [giveUp])
        }
        let opening = try fixture.opening()
        let predicatePath = ["eventBindings", "0", "predicate"]
        let rows: [(String, [String], String)] = [
            ("shut", predicatePath + ["senseID"], "sense does not belong to the predicate's lexical entry"),
            ("begin", predicatePath + ["senseID"], "sense conflicts with the predicate word's selected sense")
        ]
        rows.forEach { sense, path, reason in
            assertGrammarError(path, reason: reason) {
                try fixture.resolve([.init(eventID: "opening", predicate: .word(wordID: "opened", senseID: sense))], opening)
            }
        }

        let badRole = ClauseReading.Event(id: "giving-up", clauseID: "main", roles: [
            .init(roleID: "affected", participantID: "effort", argumentID: "other-only")
        ])
        let source = sample.reading
        let badReading = ClauseReading(grammarReading: source.grammarReading, clauses: source.clauses, phrases: source.phrases,
                                       events: [badRole], participants: source.participants, wordOrder: source.wordOrder)
        assertGrammarError(["events", "0", "roles", "0", "argumentID"], reason: "argument does not belong to the event's clause") {
            try fixture.resolve([selection], .init(claims: sample.claims, reading: badReading), uses: [use()], declarations: [giveUp])
        }
    }

    func testRepeatedSpokenFormIDsStillRequireTheExactPredicateOccurrence() throws {
        let fixture = try Fixture()
        let sample = try fixture.opening(wholeWords: ["opened", "other-opened"], selectedSense: nil)
        XCTAssertEqual(sample.reading.grammarReading.phrase.forms.filter { $0 == "opened" }.count, 2)
        XCTAssertEqual(sample.claims.flatMap(\.spokenPositions).map(\.wordIndex), [2, 5])
        let wrong = MeaningBinding(eventID: "opening", predicate: .word(wordID: "other-opened", senseID: "begin"))
        assertGrammarError(["eventBindings", "0", "predicate", "wordID"], reason: "word is not the event clause's predicate") {
            try fixture.resolve([wrong], sample)
        }
        let other = MeaningBinding(eventID: "other-open", predicate: .word(wordID: "other-opened", senseID: "begin"))
        let valid = try fixture.resolve([other, openBinding], sample)
        XCTAssertEqual(valid.map(\.binding), [other, openBinding])
        XCTAssertEqual(valid.map(\.clause.predicateWordID), ["other-opened", "opened"])
    }

    func testSchema28ReopenKeepsReusedInterpretationIdsAndExplicitBindingsSeparate() throws {
        let fixture = try Fixture()
        let first = try fixture.givingUp(patternID: "first-pattern")
        let second = try fixture.givingUp(swapped: true, patternID: "second-pattern")
        XCTAssertEqual(first.reading.grammarReading, second.reading.grammarReading)
        XCTAssertEqual(first.reading.events.map(\.id), second.reading.events.map(\.id))
        XCTAssertEqual(first.claims, second.claims)
        let prepared = first.reading.grammarReading
        let binding = MeaningBinding(eventID: "giving-up", predicate: .expression(useID: "use"))

        try Schema26TestDocument.withDirectory { directory in
            try [[first.reading, second.reading], [second.reading, first.reading]].enumerated().forEach { index, readings in
                let description = try LanguageDescription.withWholeFormCoverage(
                    language: fixture.language, clauses: fixture.clauses, readings: [prepared], clauseReadings: readings,
                    wholeFormsByReadingID: [prepared.id: first.claims]
                )
                let entry = try LanguageConfiguration.Entry(language: fixture.language, description: description)
                let file = directory.appendingPathComponent("mixed-event-\(index).json")
                let bytes = try Schema26TestDocument.save([entry], at: file, version: 28)
                let reopened = try LanguageConfiguration.load(from: file)
                let loadedEntry = try XCTUnwrap(reopened.entries.first)
                let loaded = try XCTUnwrap(loadedEntry.description)
                let clauses = try XCTUnwrap(loaded.clauses)
                let claims = try XCTUnwrap(loaded.wholeFormsByReadingID[prepared.id])
                XCTAssertEqual(loaded.clauseReadings, readings)
                XCTAssertEqual(claims, first.claims)
                try loaded.clauseReadings.forEach { reading in
                    let firstInterpretation = reading.constructionSelections.first?.patternID == "first-pattern"
                    let selection = use(senseID: firstInterpretation ? "abandon" : "relinquish")
                    let result = try XCTUnwrap(clauses.resolveEventMeaningsWithCoverage(
                        [binding], expressionUses: [selection], expressionDeclarations: [giveUp],
                        in: reading, language: loadedEntry.language, wholeForms: claims
                    ).first)
                    XCTAssertEqual(try expressionPredicate(in: result).sense.id, selection.senseID)
                    XCTAssertEqual(result.roles.first { $0.role.roleID == "actor" }?.participant.id,
                                   firstInterpretation ? "woman" : "effort")
                    XCTAssertEqual(result.roles.first { $0.role.roleID == "affected" }?.participant.id,
                                   firstInterpretation ? "effort" : "woman")
                    XCTAssertTrue(try clauses.resolveEventMeaningsWithCoverage(
                        [], in: reading, language: loadedEntry.language, wholeForms: claims
                    ).isEmpty)
                }
                XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: file, version: 28), bytes)
            }
        }
    }

    func testUnspecifiedActorUnlinkedParticipantAndUnexpressedArgumentStayDistinct() throws {
        let fixture = try Fixture()
        try [Actor.unspecified, .unlinked, .unexpressed, .unknown].forEach { actor in
            let sample = try fixture.opening(voice: .passive, actor: actor)
            let result = try XCTUnwrap(fixture.resolve([openBinding], sample).first)
            XCTAssertEqual(result.roles.first { $0.role.roleID == "affected" }?.participant.id, "door")
            let actorRole = result.roles.first { $0.role.roleID == "actor" }
            switch actor {
            case .unspecified:
                XCTAssertNil(actorRole)
            case .unlinked:
                XCTAssertEqual(actorRole?.participant.id, "child")
                XCTAssertNil(actorRole?.argument)
            case .unexpressed:
                XCTAssertEqual(actorRole?.participant.id, "child")
                XCTAssertEqual(actorRole?.argument?.realization, .unexpressed)
            case .unknown:
                XCTAssertEqual(actorRole?.participant.id, "child")
                XCTAssertEqual(actorRole?.argument?.realization, .unknown)
            case .overt:
                XCTFail("Overt actor is covered by the active and passive controls")
            }
        }
    }
}

private typealias Claim = WordStructure.WholeFormCoverage
private typealias MeaningBinding = EventMeaning.Binding
private typealias Reading = PreparedGrammaticalReading

private enum Actor {
    case overt, unexpressed, unknown, unlinked, unspecified
}

private enum Voice {
    case active, passive
}

private struct Sample {
    let claims: [Claim]
    let reading: ClauseReading
}

private struct Fixture {
    let clauses: ClauseStructure
    let language: Language

    init() throws {
        let phonology = try Phonology(phonemes: ["placeholder": PhonemeFixture.vowel(id: "placeholder")])
        let ids = ["she", "gave", "it", "up", "the", "child", "opened", "door", "was", "by"]
        let forms = try ids.map { try PhonologicalForm(id: $0, syllables: [.init(nucleus: ["placeholder"], stress: .unannotated)]) }
        let language = try Language(id: "mixed-event-controls", name: "English event controls",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
        let grammar = try Grammar(languageID: language.id, categories: ["tense": ["past"]], morphemes: [.init(id: "token")])
        let words = try WordStructure(grammar: grammar, entries: [
            .withParadigm(id: "give", senses: [.init(id: "transfer", gloss: "transfer possession")], forms: [
                .init(id: "gave", phonologicalFormIDs: ["gave"])
            ], cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["gave"])]),
            .init(id: "up", senses: [], forms: [.init(id: "up", phonologicalFormIDs: ["up"])]),
            .init(id: "open", senses: [.init(id: "unfasten", gloss: "make open"), .init(id: "begin", gloss: "begin")], forms: [
                .init(id: "past", phonologicalFormIDs: ["opened"]), .init(id: "past-participle", phonologicalFormIDs: ["opened"])
            ]),
            .init(id: "close", senses: [.init(id: "shut", gloss: "make shut")], forms: [])
        ])
        clauses = try ClauseStructure.withPatterns(
            words: words, relationIDs: ["subject", "object", "oblique"], roleIDs: ["actor", "affected"],
            clausePatterns: ["first-pattern", "second-pattern"].map {
                .init(id: $0, slots: [.init(id: "verb", allowedFillers: [.lexicalEntry("give")])])
            }
        )
        self.language = language
    }
}

private extension Fixture {
    func givingUp(
        wholeWords: Set<String> = ["gave"], objectSpan: Range<Int>? = 0..<1,
        objectRealization: ClauseReading.Argument.Realization = .overt(.word("it")), swapped: Bool = false, patternID: String? = nil
    ) throws -> Sample {
        let ids = ["she", "gave", "it", "up"]
        let references: [String: Reading.Word.LexicalReference] = [
            "gave": .selectingCell(entryID: "give", cellID: "past", formID: "gave", senseID: "transfer"),
            "up": .init(entryID: "up", formID: "up")
        ]
        let prepared = try prepare(ids, references: references, wholeWords: wholeWords, objectSpan: objectSpan)
        let clauses: [ClauseReading.Clause] = [
            .init(id: "main", predicateWordID: "gave", phraseID: "sentence", arguments: [
                .init(id: "subject", relationID: "subject", realization: .overt(.word("she"))),
                .init(id: "theme", relationID: "object", realization: objectRealization)
            ], argumentsComplete: true),
            .init(id: "other", predicateWordID: "gave", phraseID: "sentence", arguments: [
                .init(id: "theme", relationID: "object", realization: .unknown),
                .init(id: "other-only", relationID: "oblique", realization: .unknown)
            ])
        ]
        let reading = ClauseReading.withConstructionSelections(
            grammarReading: prepared.reading, clauses: clauses, phrases: [
                .init(id: "sentence", members: [.word("she"), .phrase("predicate-group")]),
                .init(id: "predicate-group", members: [.word("gave"), .word("it"), .word("up")])
            ], events: [
                .init(id: "giving-up", clauseID: "main", roles: [
                    .init(roleID: swapped ? "affected" : "actor", participantID: "woman", argumentID: "subject"),
                    .init(roleID: swapped ? "actor" : "affected", participantID: "effort", argumentID: "theme")
                ]),
                .init(id: "other-event", clauseID: "other", roles: [.init(roleID: "affected", participantID: "effort", argumentID: "theme")])
            ], participants: [.init(id: "woman"), .init(id: "effort")], wordOrder: objectSpan == nil ? ["she", "gave", "up"] : ids,
            constructionSelections: patternID.map { [.init(patternID: $0, assignment: .init(clauseID: "main", slots: [
                .init(slotID: "verb", occurrences: [.member(.word("gave"))])
            ]))] } ?? []
        )
        return .init(claims: prepared.claims, reading: reading)
    }

    func opening(
        voice: Voice = .active, actor: Actor = .overt, wholeWords: Set<String> = ["opened"], selectedSense: String? = "unfasten"
    ) throws -> Sample {
        let child = ["the-child", "child"]
        let door = ["the-door", "door"]
        let spokenActor = actor == .overt
        let surface = voice == .active ? child + ["opened"] + door : door + ["was", "opened"] + (spokenActor ? ["by"] + child : [])
        let ids = surface + ["other-opened"]
        let prepared = try prepare(ids, references: [
            "opened": .init(entryID: "open", formID: voice == .active ? "past" : "past-participle", senseID: selectedSense),
            "other-opened": .init(entryID: "open", formID: "past")
        ], wholeWords: wholeWords)
        let actorRealization: ClauseReading.Argument.Realization?
        switch actor {
        case .overt: actorRealization = .overt(.phrase("child-phrase"))
        case .unexpressed: actorRealization = .unexpressed
        case .unknown: actorRealization = .unknown
        case .unlinked, .unspecified: actorRealization = nil
        }
        let arguments: [ClauseReading.Argument] = (actorRealization.map { [
            .init(id: "child-arg", relationID: voice == .active ? "subject" : "oblique", realization: $0)
        ] } ?? []) + [
            .init(id: "door-arg", relationID: voice == .active ? "object" : "subject", realization: .overt(.phrase("door-phrase")))
        ]
        let actorRole: [ClauseReading.Role] = actor == .unspecified ? [] : [
            .init(roleID: "actor", participantID: "child", argumentID: actorRealization == nil ? nil : "child-arg")
        ]
        let members: [ClauseReading.Member] = surface.filter { ["was", "opened", "by"].contains($0) }.map(ClauseReading.Member.word)
            + [.phrase("door-phrase")] + (spokenActor ? [.phrase("child-phrase")] : [])
        let phrases: [ClauseReading.Phrase] = [
            .init(id: "sentence", members: members), .init(id: "door-phrase", members: door.map(ClauseReading.Member.word))
        ] + (spokenActor ? [.init(id: "child-phrase", members: child.map(ClauseReading.Member.word))] : [])
        let reading = ClauseReading(grammarReading: prepared.reading, clauses: [
            .init(id: "opening-clause", predicateWordID: "opened", phraseID: "sentence", arguments: arguments, argumentsComplete: true),
            .init(id: "other-opening", predicateWordID: "other-opened")
        ], phrases: phrases, events: [
            .init(id: "opening", clauseID: "opening-clause", roles: actorRole + [.init(roleID: "affected", participantID: "door", argumentID: "door-arg")]),
            .init(id: "other-open", clauseID: "other-opening", roles: [])
        ], participants: [.init(id: "door")] + (actor == .unspecified ? [] : [.init(id: "child")]), wordOrder: ids)
        return .init(claims: prepared.claims, reading: reading)
    }

    func prepare(
        _ ids: [String], references: [String: Reading.Word.LexicalReference], wholeWords: Set<String>, objectSpan: Range<Int>? = 0..<1
    ) throws -> (claims: [Claim], reading: Reading) {
        let repeatedForms = ["other-opened": "opened", "the-child": "the", "the-door": "the"]
        let phrase = try PhonologicalPhrase(id: "spoken", forms: ids.map { repeatedForms[$0] ?? $0 }, boundaries: ids.dropFirst().map { _ in .word })
        let reading = Reading(id: "prepared", languageID: language.id, phrase: phrase, words: ids.map { id in
            references[id].map { .withLexicalReference(id: id, reference: $0) } ?? .init(id: id)
        }, morphemes: ids.enumerated().compactMap { index, id in
            if wholeWords.contains(id) { return nil }
            let segments = id == "it" ? objectSpan : 0..<1
            return segments.map { .init(id: "m-\(id)", morphemeID: "token", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: $0)]) }
        })
        let claims = ids.enumerated().compactMap { index, id in wholeWords.contains(id) ? claim(id, at: index) : nil }
        return (claims, reading)
    }

    func resolve(
        _ bindings: [MeaningBinding], _ sample: Sample, uses: [MultiwordExpression.Use] = [],
        declarations: [MultiwordExpression] = [], claims: [Claim]? = nil
    ) throws -> [EventMeaning] {
        try clauses.resolveEventMeaningsWithCoverage(bindings, expressionUses: uses, expressionDeclarations: declarations,
                                                     in: sample.reading, language: language, wholeForms: claims ?? sample.claims)
    }
}

private var giveUp: MultiwordExpression {
    .init(id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort"), .init(id: "relinquish", gloss: "give up possession")],
          components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
          argumentPositions: [.init(id: "object", relationID: "object")])
}

private var openBinding: MeaningBinding {
    .init(eventID: "opening", predicate: .word(wordID: "opened", senseID: "unfasten"))
}

private func assertAnalysisError<T>(
    _ path: [String], reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> T
) {
    XCTAssertThrowsError(try operation(), file: file, line: line) {
        XCTAssertEqual($0 as? AnalyzedPhonologicalPhrase.ValidationError, .init(path: path, reason: reason), file: file, line: line)
    }
}

private func assertGrammarError<T>(
    _ path: [String], reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> T
) {
    XCTAssertThrowsError(try operation(), file: file, line: line) {
        XCTAssertEqual($0 as? Grammar.ValidationError, .init(path: path, reason: reason), file: file, line: line)
    }
}

private func claim(_ id: String, readingID: String = "prepared", at index: Int) -> Claim {
    .init(grammaticalWordID: id, spokenPositions: [.init(readingID: readingID, wordIndex: index)])
}

private func expressionPredicate(in meaning: EventMeaning) throws -> MultiwordExpression.ResolvedUse {
    switch meaning.predicate {
    case let .expression(use): return use
    case .word: return try XCTUnwrap(nil as MultiwordExpression.ResolvedUse?, "Expected an expression predicate")
    }
}

private func use(clauseID: String = "main", senseID: String = "abandon") -> MultiwordExpression.Use {
    .init(id: "use", clauseID: clauseID, expressionID: "give-up", senseID: senseID,
          components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "up")],
          arguments: [.init(positionID: "object", argumentID: "theme")])
}
