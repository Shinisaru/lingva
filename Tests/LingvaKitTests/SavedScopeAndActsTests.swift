import Foundation
import LingvaKit
import XCTest

final class SavedScopeAndActsTests: XCTestCase {
    func testDeepScopeRoundTripAndCyclicOperandReportsItsAuthoredIndex() throws {
        let fixture = try SavedScopeAndActsFixture()
        let sample = try fixture.leaving(mixed: true)
        let count = 8_192
        let operators = (0..<count).reversed().map { index in
            MeaningScope.Operator(id: "op-\(index)", kind: index.isMultiple(of: 2) ? .obligation : .negation,
                                  operand: index + 1 == count ? .event("leaving") : .operation("op-\(index + 1)"))
        }
        let analysis = MeaningScope.Analysis(root: .operation("op-0"), operators: operators)
        let scope = MeaningScope.Binding(eventID: "leaving", scope: .analyses([analysis]))
        let selected = sample.selecting(scopeBindings: [scope])
        let entry = try fixture.makeEntry([selected])
        let operandPath = [
            "description", "clauseReadings", "0", "scopeBindings", "0", "scope", "analyses", "0", "operators", "0", "operand"
        ]
        let cycleTarget = "op-\(count / 2)"
        var cyclicOperators = operators
        cyclicOperators[0] = .init(id: "op-\(count - 1)", kind: .negation, operand: .operation(cycleTarget))
        let invalid = sample.selecting(scopeBindings: [
            .init(eventID: "leaving", scope: .analyses([.init(root: analysis.root, operators: cyclicOperators)]))
        ])
        assertInvalid(owner: fixture.language.id, path: operandPath, reason: "scope operand closes a cycle") {
            try fixture.makeEntry([invalid])
        }

        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("deep.json")
            let damaged = directory.appendingPathComponent("cycle.json")
            let bytes = try Schema26TestDocument.save([entry], at: good, version: 31)
            let reopened = try LanguageConfiguration.load(from: good)
            let saved = try XCTUnwrap(reopened.entries.first)
            let description = try XCTUnwrap(saved.description)
            let reading = try XCTUnwrap(description.clauseReadings.first)
            XCTAssertEqual(reading.scopeBindings, [scope])
            XCTAssertEqual(try description.resolveSavedScopes(in: reading, language: saved.language).map(\.scope), [.analyses([analysis])])
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: good, version: 31), bytes)

            let object = try Schema26TestDocument.object(from: bytes)
            let path = ["data"] + operandPath
            let cyclicOperand = ["kind": "operation", "id": cycleTarget]
            try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: cyclicOperand, in: object), to: damaged)
            Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id, path: path, reason: "scope operand closes a cycle")
            XCTAssertEqual(try Data(contentsOf: good), bytes)
        }
    }

    func testExplicitAlternativesBareUnspecifiedAndOmittedScopeRoundTripSeparately() throws {
        let fixture = try SavedScopeAndActsFixture()
        let sample = try fixture.leaving(mixed: true)
        let bare = MeaningScope.Analysis(root: .event("leaving"))
        let alternatives: [MeaningScope.Analysis] = [
            analysis(outer: .obligation), bare, analysis(outer: .negation)
        ]
        let authored: [[MeaningScope.Binding]] = [
            [.init(eventID: "leaving", scope: .analyses(alternatives))],
            [.init(eventID: "leaving", scope: .analyses([bare]))],
            [.init(eventID: "leaving", scope: .unspecified)],
            []
        ]
        let resolved: [MeaningScope.Selection] = [.analyses(alternatives), .analyses([bare]), .unspecified, .unspecified]
        let entry = try fixture.makeEntry(authored.map { sample.selecting(scopeBindings: $0) })

        try withReopened(entry) { description, language in
            XCTAssertEqual(description.readings, [sample.reading.grammarReading])
            XCTAssertEqual(description.clauseReadings.map(\.scopeBindings), authored)
            XCTAssertEqual(description.clauseReadings.map(\.eventBindings), Array(repeating: sample.reading.eventBindings, count: authored.count))
            XCTAssertEqual(try description.clauseReadings.map { reading in
                try XCTUnwrap(description.resolveSavedScopes(in: reading, language: language).first).scope
            }, resolved)
        }
    }

    func testForeignAndDuplicateTargetsNameTheirOwningInterpretation() throws {
        let fixture = try SavedScopeAndActsFixture(languageID: "scope-diagnostics")
        let pair = try [
            fixture.givingUp(mixed: true, eventID: "neighbor-event", clauseID: "neighbor-clause"),
            fixture.givingUp(mixed: true)
        ]
        XCTAssertEqual(pair[0].reading.grammarReading, pair[1].reading.grammarReading)
        let foreignScope = MeaningScope.Binding(eventID: "neighbor-event", scope: .unspecified)
        let foreignAct = SpeechAct.Assignment(clauseID: "neighbor-clause", primary: .request)
        let localScope = MeaningScope.Binding(eventID: "giving-up", scope: .unspecified)
        let localAct = SpeechAct.Assignment(clauseID: "main", primary: .question)
        let subject = pair[1]
        typealias BadSelection = (sample: SavedScopeAndActsFixture.Sample, path: [String], reason: String)
        let cases: [BadSelection] = [
            (subject.selecting(scopeBindings: [foreignScope]), ["scopeBindings", "0", "eventID"], "event has no resolved predicate"),
            (subject.selecting(scopeBindings: [localScope, localScope]), ["scopeBindings", "1", "eventID"], "duplicate scope binding"),
            (subject.selecting(speechActs: [localAct, foreignAct]), ["speechActs", "1", "clauseID"], "unknown clause"),
            (subject.selecting(speechActs: [localAct, localAct]), ["speechActs", "1", "clauseID"], "duplicate primary speech act")
        ]
        cases.forEach { row in
            assertInvalid(owner: fixture.language.id, path: ["description", "clauseReadings", "1"] + row.path, reason: row.reason) {
                try fixture.makeEntry([pair[0].selecting(scopeBindings: [foreignScope], speechActs: [foreignAct]), row.sample])
            }
        }

        let unbound = subject.reading.withMeaningSelections(expressionUses: subject.reading.expressionUses)
        let orphan = SavedScopeAndActsFixture.Sample(reading: unbound, wholeForms: subject.wholeForms).selecting(scopeBindings: [localScope])
        assertInvalid(owner: fixture.language.id, path: ["description", "clauseReadings", "0", "scopeBindings", "0", "eventID"],
                      reason: "event has no resolved predicate") {
            try fixture.makeEntry([orphan])
        }
    }

    func testInterrogativeIntentSurvivesReorderingSharedInterpretations() throws {
        let fixture = try SavedScopeAndActsFixture()
        let detailed = try fixture.givingUp()
        let mixed = try fixture.givingUp(mixed: true)
        let custom = SpeechAct.Kind(rawValue: "local-ability-check")
        let candidates: [SpeechAct.Kind?] = [.question, .request, nil, custom]
        let scopes: [MeaningScope.Binding] = [.init(eventID: "giving-up", scope: .analyses([.init(root: .event("giving-up"))]))]
        let mixedSamples = candidates.map { primary in
            mixed.selecting(scopeBindings: primary == .request ? scopes : [], speechActs: primary.map {
                [.init(clauseID: "main", primary: $0)]
            } ?? [])
        }
        let detailedRequest = detailed.selecting(scopeBindings: scopes, speechActs: [.init(clauseID: "main", primary: .request)])
        let samples = [detailedRequest] + mixedSamples
        let expected = [.request] + candidates
        let orderings = [(samples, expected), (Array(samples.reversed()), Array(expected.reversed()))]
        try orderings.forEach { samples, expected in
            try withReopened(fixture.makeEntry(samples)) { description, language in
                XCTAssertEqual(description.readings.count, 2)
                XCTAssertEqual(description.clauseReadings.map { $0.events.map(\.id) }, Array(repeating: ["giving-up"], count: samples.count))
                let results = try description.clauseReadings.map { reading in
                    let saved = try description.resolveSavedSpeechActs(in: reading, language: language)
                    let adHoc = try fixture.clauses.resolveSpeechActs([], in: reading, language: language,
                                                                      wholeForms: description.wholeFormsByReadingID[reading.grammarReading.id] ?? [])
                    XCTAssertEqual(adHoc.map(\.primary), [nil])
                    let scope = try description.resolveSavedScopes(in: reading, language: language)
                    let meaning = try XCTUnwrap(scope.first?.event)
                    switch meaning.predicate {
                    case let .expression(expression):
                        XCTAssertEqual(expression.sense.id, "abandon")
                        let predicate = try XCTUnwrap(expression.components.first?.word.lexicalReference)
                        XCTAssertEqual(predicate.entryID, "give")
                        XCTAssertEqual(predicate.formID, "give")
                        XCTAssertNil(predicate.cellID)
                        XCTAssertEqual(expression.arguments.first?.argument.realization, .overt(.word("it")))
                    case .word:
                        XCTFail("Expected the saved GIVE UP expression predicate")
                    }
                    XCTAssertEqual(meaning.roles.first?.participant.id, "listener")
                    XCTAssertEqual(scope.map(\.scope), [reading.scopeBindings.isEmpty ? .unspecified : scopes[0].scope])
                    return try XCTUnwrap(saved.first)
                }
                XCTAssertEqual(results.map(\.primary), expected)
                XCTAssertEqual(results.map(\.form), Array(repeating: .interrogative, count: samples.count))
                XCTAssertEqual(results.map { $0.construction?.syntax.outcome }, Array(repeating: .fits, count: samples.count))
            }
        }
    }

    func testMultipleEventsAndClausesReopenWithIndependentScopeAndActOrdering() throws {
        let fixture = try SavedScopeAndActsFixture()
        let sample = try fixture.givingUp(mixed: true)
        let base = sample.reading
        let main = try XCTUnwrap(base.clauses.first)
        let event = try XCTUnwrap(base.events.first)
        let use = try XCTUnwrap(base.expressionUses.first)
        let binding = try XCTUnwrap(base.eventBindings.first)
        let otherClause = ClauseReading.Clause(id: "other", predicateWordID: main.predicateWordID, phraseID: main.phraseID,
                                              arguments: main.arguments, argumentsComplete: main.argumentsComplete)
        let otherEvent = ClauseReading.Event(id: "another", clauseID: otherClause.id, roles: event.roles)
        let otherUse = MultiwordExpression.Use(id: use.id, clauseID: otherClause.id, expressionID: use.expressionID,
                                               senseID: use.senseID, components: use.components, arguments: use.arguments)
        let mainScope = MeaningScope.Selection.analyses([.init(root: .event(event.id))])
        let otherScope = MeaningScope.Selection.analyses([analysis(outer: .obligation, eventID: otherEvent.id)])
        let reading = ClauseReading.withConstructionSelections(
            grammarReading: base.grammarReading, clauses: [main, otherClause], phrases: base.phrases,
            events: [event, otherEvent], participants: base.participants, wordOrder: base.wordOrder,
            constructionSelections: base.constructionSelections
        ).withMeaningSelections(expressionUses: [use, otherUse], eventBindings: [
            .init(eventID: otherEvent.id, predicate: .expression(useID: use.id)), binding
        ]).withScopeAndActs(scopeBindings: [
            .init(eventID: event.id, scope: mainScope), .init(eventID: otherEvent.id, scope: otherScope)
        ], speechActs: [
            .init(clauseID: otherClause.id, primary: .question), .init(clauseID: main.id, primary: .request)
        ])

        try withReopened(fixture.makeEntry([.init(reading: reading, wholeForms: sample.wholeForms)])) { description, language in
            let saved = try XCTUnwrap(description.clauseReadings.first)
            XCTAssertEqual(saved.scopeBindings.map(\.eventID), [event.id, otherEvent.id])
            XCTAssertEqual(saved.speechActs.map(\.clauseID), [otherClause.id, main.id])
            let scopes = try description.resolveSavedScopes(in: saved, language: language)
            XCTAssertEqual(scopes.map(\.event.event.id), [otherEvent.id, event.id])
            XCTAssertEqual(scopes.map(\.event.clause.id), [otherClause.id, main.id])
            XCTAssertEqual(scopes.map(\.scope), [otherScope, mainScope])
            let acts = try description.resolveSavedSpeechActs(in: saved, language: language)
            XCTAssertEqual(acts.map(\.clause.id), [main.id, otherClause.id])
            XCTAssertEqual(acts.map(\.primary), [.request, .question])
            XCTAssertEqual(acts.map(\.form), [.interrogative, nil])
        }
    }

    func testScopeNestingRoundTripsForBothUtterancesAcrossDetailedAndMixedReadings() throws {
        let fixture = try SavedScopeAndActsFixture()
        let rows: [(mixed: Bool, waiver: Bool)] = [(false, false), (true, false), (false, true), (true, true)]
        let samples = try rows.map { row in
            try fixture.leaving(waiver: row.waiver, mixed: row.mixed).selecting(scopeBindings: [
                .init(eventID: "leaving", scope: .analyses([analysis(outer: row.waiver ? .negation : .obligation)]))
            ])
        }

        try withReopened(fixture.makeEntry(samples)) { description, language in
            let meanings = try zip(description.clauseReadings, rows).map { reading, row in
                let resolved = try XCTUnwrap(description.resolveSavedScopes(in: reading, language: language).first)
                let outerKind: MeaningScope.Kind = row.waiver ? .negation : .obligation
                let innerKind: MeaningScope.Kind = row.waiver ? .obligation : .negation
                switch resolved.scope {
                case let .analyses(analyses):
                    let saved = try XCTUnwrap(analyses.first)
                    XCTAssertEqual(analyses.count, 1)
                    XCTAssertEqual(saved.operators.map(\.id), ["inner", "outer"])
                    let outer = try XCTUnwrap(saved.operators.first { .operation($0.id) == saved.root })
                    let inner = try XCTUnwrap(saved.operators.first { .operation($0.id) == outer.operand })
                    XCTAssertEqual([outer.kind, inner.kind], [outerKind, innerKind])
                    XCTAssertEqual(inner.operand, .event("leaving"))
                case .unspecified:
                    XCTFail("Expected explicit nested scope")
                }
                XCTAssertEqual(resolved.event.roles.first?.participant.id, "listener")
                XCTAssertEqual(resolved.event.roles.first?.argument?.realization, .overt(.word("you")))
                XCTAssertEqual(resolved.event.binding.predicate, .word(wordID: "leave", senseID: "depart"))
                XCTAssertEqual(description.wholeFormsByReadingID[reading.grammarReading.id]?.first?.grammaticalWordID,
                               row.mixed ? "leave" : nil)
                return resolved
            }
            XCTAssertEqual(meanings[0], meanings[1])
            XCTAssertEqual(meanings[2], meanings[3])
        }
    }
}

private extension SavedScopeAndActsTests {
    func analysis(outer: MeaningScope.Kind, eventID: String = "leaving") -> MeaningScope.Analysis {
        let inner: MeaningScope.Kind = outer == .obligation ? .negation : .obligation
        return .init(root: .operation("outer"), operators: [
            .init(id: "inner", kind: inner, operand: .event(eventID)),
            .init(id: "outer", kind: outer, operand: .operation("inner"))
        ])
    }

    func assertInvalid(
        owner: String, path: [String], reason: String, file: StaticString = #filePath, line: UInt = #line,
        _ make: () throws -> LanguageConfiguration.Entry
    ) {
        XCTAssertThrowsError(try make(), file: file, line: line) { error in
            switch error {
            case let LanguageConfigurationError.invalidField(languageID, actualPath, actualReason):
                XCTAssertEqual(languageID, owner, file: file, line: line)
                XCTAssertEqual(actualPath, path, file: file, line: line)
                XCTAssertTrue(actualReason.contains(reason), actualReason, file: file, line: line)
            default:
                XCTFail("Expected invalidField at \(path), got \(error)", file: file, line: line)
            }
        }
    }

    func withReopened(_ entry: LanguageConfiguration.Entry, _ check: (LanguageDescription, Language) throws -> Void) throws {
        try Schema26TestDocument.withDirectory { directory in
            let path = directory.appendingPathComponent("scope-and-acts.json")
            let bytes = try Schema26TestDocument.save([entry], at: path, version: 31)
            let loaded = try LanguageConfiguration.load(from: path)
            XCTAssertEqual(loaded.entries, [entry])
            let reopened = try XCTUnwrap(loaded.entries.first)
            try check(XCTUnwrap(reopened.description), reopened.language)
            XCTAssertEqual(try Schema26TestDocument.save(loaded.entries, at: path, version: 31), bytes)
        }
    }
}

struct SavedScopeAndActsFixture {
    struct Sample {
        let reading: ClauseReading
        let wholeForms: [WordStructure.WholeFormCoverage]
    }

    let clauses: ClauseStructure
    let language: Language

    init(languageID: String = "saved-scope-and-acts-test") throws {
        // Opaque segments keep these storage assertions independent of phonetic modeling.
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let segment = Phoneme(id: "unit", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                              quantity: .unmarked)
        let phonology = try Phonology(phonemes: [segment.id: segment])
        let surfaces = ["could", "you", "give", "it", "up", "must", "not", "don't", "have", "to", "leave"]
        let forms = try surfaces.map { try PhonologicalForm(id: $0, syllables: [.init(nucleus: ["unit"], stress: .unannotated)]) }
        language = try Language(id: languageID, name: "Saved English scope and acts",
                                phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)

        let grammar = try Grammar(languageID: languageID, categories: [:], morphemes: [.init(id: "unit")])
        let entries: [WordEntry] = [
            .init(id: "give", senses: [.init(id: "transfer", gloss: "transfer possession")], forms: [
                .init(id: "give", phonologicalFormIDs: ["give"])
            ]),
            .init(id: "leave", senses: [.init(id: "depart", gloss: "depart")], forms: [
                .init(id: "leave", phonologicalFormIDs: ["leave"])
            ]),
            .init(id: "up", senses: [], forms: [.init(id: "up", phonologicalFormIDs: ["up"])])
        ]
        let words = try WordStructure(grammar: grammar, entries: entries)
        let base = try ClauseStructure.withPatterns(
            words: words, relationIDs: ["subject", "object"], roleIDs: ["actor", "affected"],
            clausePatterns: [.init(id: "yes-no", form: .interrogative, slots: [
                .init(id: "predicate", allowedFillers: [.lexicalEntry("give")])
            ])]
        )
        clauses = try base.withExpressionDeclarations([
            .init(id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort")], components: [
                .init(id: "stem", entryID: "give"), .init(id: "particle", entryID: "up")
            ], argumentPositions: [.init(id: "object", relationID: "object")])
        ])
    }

    func givingUp(mixed: Bool = false, eventID: String = "giving-up", clauseID: String = "main") throws -> Sample {
        let surface = ["could", "you", "give", "it", "up"]
        let prepared = try prepare(id: mixed ? "giving-mixed" : "giving-detailed", surface: surface, wholeWord: mixed ? "give" : nil)
        let clause = ClauseReading.Clause(id: clauseID, predicateWordID: "give", phraseID: "sentence", arguments: [
            .init(id: "subject", relationID: "subject", realization: .overt(.word("you"))),
            .init(id: "theme", relationID: "object", realization: .overt(.word("it")))
        ], argumentsComplete: true)
        let event = ClauseReading.Event(id: eventID, clauseID: clause.id, roles: [
            .init(roleID: "actor", participantID: "listener", argumentID: "subject"),
            .init(roleID: "affected", participantID: "effort", argumentID: "theme")
        ])
        let pattern = ClauseReading.ConstructionSelection(patternID: "yes-no", assignment: .init(
            clauseID: clause.id, form: .interrogative, slots: [.init(slotID: "predicate", occurrences: [.member(.word("give"))])]
        ))
        let use = MultiwordExpression.Use(id: "use", clauseID: clause.id, expressionID: "give-up", senseID: "abandon",
                                          components: [.init(componentID: "stem", wordID: "give"), .init(componentID: "particle", wordID: "up")],
                                          arguments: [.init(positionID: "object", argumentID: "theme")])
        let reading = ClauseReading.withConstructionSelections(
            grammarReading: prepared.reading, clauses: [clause],
            phrases: [.init(id: "sentence", members: surface.map(ClauseReading.Member.word))],
            events: [event], participants: [.init(id: "listener"), .init(id: "effort")],
            wordOrder: surface, constructionSelections: [pattern]
        ).withMeaningSelections(expressionUses: [use], eventBindings: [.init(eventID: eventID, predicate: .expression(useID: use.id))])
        return .init(reading: reading, wholeForms: prepared.claims)
    }

    func leaving(waiver: Bool = false, mixed: Bool = false, eventID: String = "leaving") throws -> Sample {
        let surface = waiver ? ["you", "don't", "have", "to", "leave"] : ["you", "must", "not", "leave"]
        let id = (waiver ? "waiver" : "prohibition") + (mixed ? "-mixed" : "-detailed")
        let prepared = try prepare(id: id, surface: surface, wholeWord: mixed ? "leave" : nil)
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "leave", arguments: [
            .init(id: "subject", relationID: "subject", realization: .overt(.word("you")))
        ], argumentsComplete: true)
        let reading = ClauseReading(
            grammarReading: prepared.reading, clauses: [clause],
            events: [.init(id: eventID, clauseID: clause.id, roles: [
                .init(roleID: "actor", participantID: "listener", argumentID: "subject")
            ])], participants: [.init(id: "listener")], wordOrder: surface
        ).withMeaningSelections(eventBindings: [.init(eventID: eventID, predicate: .word(wordID: "leave", senseID: "depart"))])
        return .init(reading: reading, wholeForms: prepared.claims)
    }

    func makeEntry(_ samples: [Sample]) throws -> LanguageConfiguration.Entry {
        var seen: Set<String> = []
        let prepared = samples.filter { seen.insert($0.reading.grammarReading.id).inserted }
        let coverage = Dictionary(uniqueKeysWithValues: prepared.map { ($0.reading.grammarReading.id, $0.wholeForms) })
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses, readings: prepared.map(\.reading.grammarReading),
            clauseReadings: samples.map(\.reading), wholeFormsByReadingID: coverage
        )
        return try .init(language: language, description: description)
    }
}

extension SavedScopeAndActsFixture.Sample {
    func selecting(
        scopeBindings: [MeaningScope.Binding] = [], speechActs: [SpeechAct.Assignment] = []
    ) -> Self {
        .init(reading: reading.withScopeAndActs(scopeBindings: scopeBindings, speechActs: speechActs), wholeForms: wholeForms)
    }
}

private extension SavedScopeAndActsFixture {
    func prepare(
        id: String, surface: [String], wholeWord: String?
    ) throws -> (claims: [WordStructure.WholeFormCoverage], reading: PreparedGrammaticalReading) {
        let phrase = try PhonologicalPhrase(id: id, forms: surface, boundaries: surface.dropFirst().map { _ in .word })
        let lexicalIDs: Set<String> = ["give", "up", "leave"]
        let words = surface.map { word in
            lexicalIDs.contains(word) ? PreparedGrammaticalReading.Word.withLexicalReference(
                id: word, reference: .init(entryID: word, formID: word)
            ) : .init(id: word)
        }
        let spans = surface.enumerated().compactMap { index, word -> PreparedGrammaticalReading.MorphemeOccurrence? in
            guard word != wholeWord else { return nil }
            return .init(id: "m-\(word)", morphemeID: "unit", grammaticalWordID: word, spans: [.init(wordIndex: index, segments: 0..<1)])
        }
        let claims: [WordStructure.WholeFormCoverage] = wholeWord.flatMap { word in
            surface.firstIndex(of: word).map { position in
                [.init(grammaticalWordID: word, spokenPositions: [.init(readingID: id, wordIndex: position)])]
            }
        } ?? []
        return (claims, .init(id: id, languageID: language.id, phrase: phrase, words: words, morphemes: spans))
    }
}
