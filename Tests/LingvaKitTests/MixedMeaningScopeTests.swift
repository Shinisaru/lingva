import Foundation
import LingvaKit
import XCTest

final class MixedMeaningScopeTests: XCTestCase {
    func testBareUnspecifiedAndAlternativesKeepTheirEvidenceAndOrder() throws {
        let fixture = try Fixture()
        let sample = try fixture.leaving(another: true)
        let other = EventMeaning.Binding(eventID: "another", predicate: leaveBinding.predicate)
        let bare = MeaningScope.Analysis(root: .event("leaving"))
        let alternatives = [scope(outer: .negation), bare, scope(outer: .obligation)]
        let bindings: [MeaningScope.Binding] = [
            .init(eventID: "leaving", scope: .analyses(alternatives)), .init(eventID: "another", scope: .unspecified)
        ]
        let results = try fixture.resolve(bindings, bindings: [other, leaveBinding], sample)
        XCTAssertEqual(results.map(\.event.event.id), ["another", "leaving"])
        XCTAssertEqual(results.map(\.scope), [.unspecified, .analyses(alternatives)])
        let reversed = [MeaningScope.Binding(eventID: "leaving", scope: .analyses(Array(alternatives.reversed())))]
        XCTAssertEqual(try fixture.resolve(reversed, bindings: [leaveBinding, other], sample).map(\.scope),
                       [.analyses(Array(alternatives.reversed())), .unspecified])
        XCTAssertEqual(try fixture.resolve([.init(eventID: "leaving", scope: .analyses([bare]))], sample).first?.scope, .analyses([bare]))
        XCTAssertEqual(try fixture.resolve([], sample).map(\.scope), [.unspecified])
        XCTAssertTrue(try fixture.resolve([], bindings: [], sample).isEmpty)
    }

    func testBothNestingOrdersMatchDetailedControls() throws {
        let fixture = try Fixture()
        let rows: [([String], MeaningScope.Kind, MeaningScope.Kind)] = [
            (["you", "must", "not", "leave"], .obligation, .negation),
            (["you", "don't", "have", "to", "leave"], .negation, .obligation)
        ]
        try rows.forEach { ids, outerKind, innerKind in
            let mixed = try fixture.leaving(ids: ids)
            let detailed = try fixture.leaving(ids: ids, claimWord: false)
            let analysis = scope(outer: outerKind)
            let bindings = [scoped(analysis)]
            let detailedResult = try fixture.clauses.resolveMeaningScopes(bindings, eventBindings: [leaveBinding], in: detailed.reading)
            let result = try fixture.resolve(bindings, mixed)
            XCTAssertEqual(result, detailedResult)
            XCTAssertEqual(try fixture.resolve(bindings, detailed), detailedResult)
            let meaning = try XCTUnwrap(result.first)
            XCTAssertEqual(meaning.scope, .analyses([analysis]))
            XCTAssertEqual(meaning.event.roles.first?.participant.id, "person")
            XCTAssertEqual(meaning.event.roles.first?.argument?.realization, .overt(.word("you")))
            XCTAssertEqual(analysis.operators.map(\.id), ["inner", "outer"])
            let outer = try XCTUnwrap(analysis.operators.first { .operation($0.id) == analysis.root })
            let inner = try XCTUnwrap(analysis.operators.first { .operation($0.id) == outer.operand })
            XCTAssertEqual(outer.kind, outerKind)
            XCTAssertEqual(inner.kind, innerKind)
            XCTAssertEqual(inner.operand, .event("leaving"))
        }
    }

    func testCoveragePrecedesScopeEvenWithEmptySelections() throws {
        let fixture = try Fixture()
        let sample = try fixture.leaving()
        let path = ["wholeForms", "0", "spokenPositions", "0"]
        let cases: [([Claim], [String], String)] = [
            ([claim("leave", readingID: "foreign", at: 1)], path + ["readingID"], "spoken position belongs to another reading"),
            ([claim("leave", at: 0)], path, "spoken position overlaps a morpheme span"),
            ([claim("leave", at: Int.max)], path + ["wordIndex"], "spoken position is outside the phrase")
        ]
        let wrongEvent = EventMeaning.Binding(eventID: "foreign", predicate: leaveBinding.predicate)
        let wrongScope = MeaningScope.Binding(eventID: "foreign", scope: .analyses([]))
        cases.forEach { claims, field, reason in
            assertGrammarError(field, reason: reason) { try fixture.resolve([wrongScope], bindings: [wrongEvent], sample, claims: claims) }
            assertGrammarError(field, reason: reason) { try fixture.resolve([], bindings: [], sample, claims: claims) }
        }
        let gap = try fixture.leaving(subjectSegments: nil)
        assertAnalysisError(["forms", "0", "segments", "0"], reason: "input segment has no morpheme owner") {
            try fixture.resolve([], bindings: [], gap)
        }
        let malformed = try fixture.leaving(subjectSegments: 0..<2)
        assertAnalysisError(["morphemes", "0", "spans", "0", "segments"], reason: "span extends past the input segments of word 0") {
            try fixture.resolve([wrongScope], bindings: [wrongEvent], malformed)
        }
    }

    func testDeepMixedChainsKeepAuthoredOrdinalsForCycleErrors() throws {
        let fixture = try Fixture()
        let mixed = try fixture.leaving()
        let count = 24_000
        let reversed = (0..<count).reversed().map { index in
            MeaningScope.Operator(id: "op-\(index)", kind: index.isMultiple(of: 2) ? .obligation : .negation,
                                  operand: index + 1 == count ? .event("leaving") : .operation("op-\(index + 1)"))
        }
        let valid = MeaningScope.Analysis(root: .operation("op-0"), operators: reversed)
        XCTAssertEqual(try fixture.resolve([scoped(valid)], mixed).first?.scope, .analyses([valid]))
        var cycle = reversed
        cycle[0] = .init(id: "op-\(count - 1)", kind: .negation, operand: .operation("op-12000"))
        assertGrammarError(analysisPath + ["operators", "0", "operand"], reason: "scope operand closes a cycle") {
            try fixture.resolve([scoped(.init(root: .operation("op-0"), operators: cycle))], mixed)
        }
    }

    func testExpressionPredicateKeepsPastCellRolesAndSeparateArgument() throws {
        let fixture = try Fixture()
        let mixed = try fixture.givingUp()
        let detailed = try fixture.givingUp(claimWord: false)
        let binding = EventMeaning.Binding(eventID: "abandoning", predicate: .expression(useID: "use"))
        let analysis = scope(outer: .negation, eventID: "abandoning")
        let selection = [MeaningScope.Binding(eventID: "abandoning", scope: .analyses([analysis]))]
        let result = try fixture.resolve(selection, bindings: [binding], mixed, uses: [use], declarations: [giveUp])
        XCTAssertEqual(result, try fixture.clauses.resolveMeaningScopes(
            selection, eventBindings: [binding], expressionUses: [use], expressionDeclarations: [giveUp], in: detailed.reading
        ))
        let first = try XCTUnwrap(result.first)
        XCTAssertEqual(first.event.roles.map(\.participant.id), ["person", "effort"])
        XCTAssertEqual(first.event.roles.last?.argument?.realization, .overt(.word("it")))
        switch first.event.predicate {
        case let .expression(expression):
            XCTAssertEqual(expression.sense.id, "abandon")
            XCTAssertEqual(expression.components.first?.word.lexicalReference?.cellID, "past")
            XCTAssertEqual(expression.arguments.first?.argument.id, "theme")
        case .word:
            XCTFail("Expected an expression predicate")
        }
        XCTAssertEqual(first.scope, .analyses([analysis]))
        assertGrammarError(["eventBindings", "0", "predicate", "useID"],
                           reason: "expression use does not belong to the event's clause") {
            try fixture.resolve(selection, bindings: [binding], mixed)
        }
    }

    func testInvalidMixedGraphsKeepDetailedPathsAndAuthoredIndices() throws {
        let fixture = try Fixture()
        let mixed = try fixture.leaving(another: true)
        let detailed = try fixture.leaving(another: true, claimWord: false)
        let foreign = MeaningScope.Analysis(root: .event("another"))
        let missing = MeaningScope.Analysis(root: .operation("outer"), operators: [.init(id: "outer", kind: .negation, operand: nil)])
        let cycle = MeaningScope.Analysis(root: .operation("outer"), operators: [
            .init(id: "inner", kind: .negation, operand: .operation("outer")),
            .init(id: "outer", kind: .obligation, operand: .operation("inner"))
        ])
        let detached = MeaningScope.Analysis(root: .event("leaving"), operators: [
            .init(id: "unused", kind: .negation, operand: .event("leaving"))
        ])
        let rows: [(MeaningScope.Analysis, [String], String)] = [
            (foreign, ["root"], "operand must refer to the scoped event `leaving`"),
            (missing, ["operators", "0", "operand"], "operator has no operand"),
            (cycle, ["operators", "0", "operand"], "scope operand closes a cycle"),
            (detached, ["operators", "0"], "operator is unreachable from the analysis root")
        ]
        let other = EventMeaning.Binding(eventID: "another", predicate: leaveBinding.predicate)
        rows.forEach { analysis, field, reason in
            let selections = [scoped(analysis)]
            assertGrammarError(analysisPath + field, reason: reason) { try fixture.resolve(selections, bindings: [other, leaveBinding], mixed) }
            assertGrammarError(analysisPath + field, reason: reason) {
                try fixture.clauses.resolveMeaningScopes(selections, eventBindings: [other, leaveBinding], in: detailed.reading)
            }
        }
        let onlyOther = MeaningScope.Binding(eventID: "another", scope: .unspecified)
        assertGrammarError(["scopeBindings", "0", "eventID"], reason: "event has no resolved predicate in this reading") {
            try fixture.resolve([onlyOther], mixed)
        }
        let alternatives = [MeaningScope.Binding(eventID: "leaving", scope: .analyses([scope(outer: .obligation), missing]))]
        assertGrammarError(["scopeBindings", "0", "scope", "analyses", "1", "operators", "0", "operand"], reason: "operator has no operand") {
            try fixture.resolve(alternatives, mixed)
        }
    }

    func testSchema29ReopenPreservesDifferentInterpretationsAndTransientScope() throws {
        let fixture = try Fixture()
        let first = try fixture.leaving(actorID: "person-one")
        let second = try fixture.leaving(actorID: "person-two")
        let prepared = first.reading.grammarReading
        XCTAssertEqual(prepared, second.reading.grammarReading)
        XCTAssertEqual(first.reading.events.map(\.id), second.reading.events.map(\.id))
        XCTAssertEqual(first.claims, second.claims)
        let coverage = [prepared.id: first.claims]
        let link = WritingDescription.Link(id: "sentence", systemID: "latin", spellingID: "you-leave", grammaticalReadingID: prepared.id)
        let latin = WritingSystem(id: "latin", units: [.init(id: "you", text: "you "), .init(id: "leave", text: "leave")], spellings: [
            .init(id: "you-leave", text: "you leave", unitIDs: ["you", "leave"])
        ])
        let alignment = WritingDescription.SpellingAlignment(languageID: fixture.language.id, linkID: link.id, groups: [
            .init(unitPositions: [1], target: .segments([.init(linkID: link.id, formIndex: 1, segments: 0..<1)]))
        ])
        let writing = try WritingDescription.withSpellingEvidence(
            language: fixture.language, words: fixture.clauses.words, systems: [latin], readings: [prepared], links: [link],
            wholeFormsByReadingID: coverage, alignments: [
                .init(alignment: alignment, target: .reading(readingID: prepared.id, grammaticalWordID: "leave"))
            ]
        )

        try Schema26TestDocument.withDirectory { directory in
            try [[first.reading, second.reading], [second.reading, first.reading]].enumerated().forEach { index, readings in
                let description = try LanguageDescription.withWholeFormCoverage(
                    language: fixture.language, clauses: fixture.clauses, readings: [prepared], clauseReadings: readings,
                    writing: writing, wholeFormsByReadingID: coverage
                )
                let entry = try LanguageConfiguration.Entry(language: fixture.language, description: description)
                let file = directory.appendingPathComponent("mixed-scope-\(index).json")
                let bytes = try Schema26TestDocument.save([entry], at: file, version: 29)
                let reopened = try LanguageConfiguration.load(from: file)
                let loadedEntry = try XCTUnwrap(reopened.entries.first)
                let loaded = try XCTUnwrap(loadedEntry.description)
                let clauses = try XCTUnwrap(loaded.clauses)
                let claims = try XCTUnwrap(loaded.wholeFormsByReadingID[prepared.id])
                XCTAssertEqual(loaded.clauseReadings, readings)
                XCTAssertEqual(loaded.writing?.alignments.first?.alignment, alignment)
                XCTAssertEqual(claims, first.claims)
                try loaded.clauseReadings.forEach { reading in
                    let actor = try XCTUnwrap(reading.events.first?.roles.first?.participantID)
                    let selected = scoped(scope(outer: actor == "person-one" ? .obligation : .negation))
                    let unspecified = try clauses.resolveMeaningScopesWithCoverage(
                        [], eventBindings: [leaveBinding], in: reading, language: loadedEntry.language, wholeForms: claims
                    )
                    let result = try XCTUnwrap(clauses.resolveMeaningScopesWithCoverage(
                        [selected], eventBindings: [leaveBinding], in: reading, language: loadedEntry.language, wholeForms: claims
                    ).first)
                    XCTAssertEqual(unspecified.map(\.scope), [.unspecified])
                    XCTAssertEqual(result.event.event.id, "leaving")
                    XCTAssertEqual(result.event.roles.first?.participant.id, actor)
                    XCTAssertEqual(result.scope, selected.scope)
                }
                XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: file, version: 29), bytes)
            }
        }
    }
}

private typealias Claim = WordStructure.WholeFormCoverage
private typealias Reading = PreparedGrammaticalReading

private struct Sample {
    let claims: [Claim]
    let reading: ClauseReading
}

private struct Fixture {
    let clauses: ClauseStructure
    let language: Language

    init() throws {
        let phonology = try Phonology(phonemes: ["placeholder": PhonemeFixture.vowel(id: "placeholder")])
        let ids = ["you", "must", "not", "don't", "have", "to", "leave", "she", "gave", "it", "up"]
        let forms = try ids.map { try PhonologicalForm(id: $0, syllables: [.init(nucleus: ["placeholder"], stress: .unannotated)]) }
        let language = try Language(id: "mixed-scope-controls", name: "English scope controls",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
        let grammar = try Grammar(languageID: language.id, categories: ["tense": ["past"]], morphemes: [.init(id: "token")])
        let words = try WordStructure(grammar: grammar, entries: [
            .init(id: "leave", senses: [.init(id: "depart", gloss: "depart")], forms: [.init(id: "leave", phonologicalFormIDs: ["leave"])]),
            .withParadigm(id: "give", senses: [], forms: [.init(id: "gave", phonologicalFormIDs: ["gave"])],
                          cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["gave"])]),
            .init(id: "up", senses: [], forms: [.init(id: "up", phonologicalFormIDs: ["up"])])
        ])
        clauses = try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: ["actor", "affected"])
        self.language = language
    }
}

private extension Fixture {
    func givingUp(claimWord: Bool = true) throws -> Sample {
        let ids = ["she", "gave", "it", "up"]
        let prepared = try prepare(ids, wholeWord: claimWord ? "gave" : nil, references: [
            "gave": .selectingCell(entryID: "give", cellID: "past", formID: "gave"), "up": .init(entryID: "up", formID: "up")
        ])
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "gave", phraseID: "sentence", arguments: [
            .init(id: "subject", relationID: "subject", realization: .overt(.word("she"))),
            .init(id: "theme", relationID: "object", realization: .overt(.word("it")))
        ], argumentsComplete: true)
        let reading = ClauseReading(grammarReading: prepared.reading, clauses: [clause], phrases: [
            .init(id: "sentence", members: [.word("she"), .phrase("predicate")]),
            .init(id: "predicate", members: [.word("gave"), .word("it"), .word("up")])
        ], events: [.init(id: "abandoning", clauseID: clause.id, roles: [
            .init(roleID: "actor", participantID: "person", argumentID: "subject"),
            .init(roleID: "affected", participantID: "effort", argumentID: "theme")
        ])], participants: [.init(id: "person"), .init(id: "effort")], wordOrder: ids)
        return .init(claims: prepared.claims, reading: reading)
    }

    func leaving(
        ids: [String] = ["you", "leave"], actorID: String = "person", another: Bool = false,
        claimWord: Bool = true, subjectSegments: Range<Int>? = 0..<1
    ) throws -> Sample {
        let prepared = try prepare(ids, wholeWord: claimWord ? "leave" : nil, references: [
            "leave": .init(entryID: "leave", formID: "leave", senseID: "depart")
        ], subjectSegments: subjectSegments)
        let actor = ClauseReading.Argument(id: "actor", relationID: "subject",
                                           realization: subjectSegments == nil ? .unknown : .overt(.word("you")))
        let first = ClauseReading.Event(id: "leaving", clauseID: "main", roles: [
            .init(roleID: "actor", participantID: actorID, argumentID: actor.id)
        ])
        let events = [first] + (another ? [.init(id: "another", clauseID: "main", roles: [])] : [])
        let reading = ClauseReading(grammarReading: prepared.reading, clauses: [
            .init(id: "main", predicateWordID: "leave", arguments: [actor])
        ], events: events, participants: [.init(id: actorID)], wordOrder: subjectSegments == nil ? ids.filter { $0 != "you" } : ids)
        return .init(claims: prepared.claims, reading: reading)
    }

    func prepare(
        _ ids: [String], wholeWord: String?, references: [String: Reading.Word.LexicalReference], subjectSegments: Range<Int>? = 0..<1
    ) throws -> (claims: [Claim], reading: Reading) {
        let phrase = try PhonologicalPhrase(id: "speech", forms: ids, boundaries: ids.dropFirst().map { _ in .word })
        let reading = Reading(id: "prepared", languageID: language.id, phrase: phrase, words: ids.map { id in
            references[id].map { .withLexicalReference(id: id, reference: $0) } ?? .init(id: id)
        }, morphemes: ids.enumerated().compactMap { index, id in
            if id == wholeWord { return nil }
            let segments = id == "you" ? subjectSegments : 0..<1
            return segments.map { .init(id: id, morphemeID: "token", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: $0)]) }
        })
        let claims = ids.enumerated().compactMap { index, id in id == wholeWord ? claim(id, at: index) : nil }
        return (claims, reading)
    }

    func resolve(
        _ scopes: [MeaningScope.Binding], bindings: [EventMeaning.Binding] = [leaveBinding], _ sample: Sample,
        uses: [MultiwordExpression.Use] = [], declarations: [MultiwordExpression] = [], claims: [Claim]? = nil
    ) throws -> [MeaningScope] {
        try clauses.resolveMeaningScopesWithCoverage(scopes, eventBindings: bindings, expressionUses: uses, expressionDeclarations: declarations,
                                                      in: sample.reading, language: language, wholeForms: claims ?? sample.claims)
    }
}

private let analysisPath = ["scopeBindings", "0", "scope", "analyses", "0"]

private var giveUp: MultiwordExpression {
    .init(id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort")],
          components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
          argumentPositions: [.init(id: "object", relationID: "object")])
}

private var leaveBinding: EventMeaning.Binding {
    .init(eventID: "leaving", predicate: .word(wordID: "leave", senseID: "depart"))
}

private var use: MultiwordExpression.Use {
    .init(id: "use", clauseID: "main", expressionID: "give-up", senseID: "abandon",
          components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "up")],
          arguments: [.init(positionID: "object", argumentID: "theme")])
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

private func scope(outer: MeaningScope.Kind, eventID: String = "leaving") -> MeaningScope.Analysis {
    .init(root: .operation("outer"), operators: [
        .init(id: "inner", kind: outer == .negation ? .obligation : .negation, operand: .event(eventID)),
        .init(id: "outer", kind: outer, operand: .operation("inner"))
    ])
}

private func scoped(_ analysis: MeaningScope.Analysis) -> MeaningScope.Binding {
    .init(eventID: "leaving", scope: .analyses([analysis]))
}
