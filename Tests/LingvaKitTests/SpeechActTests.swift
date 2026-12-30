import LingvaKit
import XCTest

final class SpeechActTests: XCTestCase {
    func testActsUseLocalClauseIDsAndResultsFollowReadingOrder() throws {
        let fixture = try Fixture()
        let sample = try fixture.sample(includeOtherClauses: true)
        let special = SpeechAct.Kind(rawValue: "acknowledgment")
        let requests: [SpeechAct.Assignment] = [
            .init(clauseID: "aside", primary: special), .init(clauseID: "main", primary: .request)
        ]
        try [requests, Array(requests.reversed())].forEach { order in
            let results = try fixture.resolve(order, sample)
            XCTAssertEqual(results.map(\.clause), sample.reading.clauses)
            XCTAssertEqual(results.map(\.primary), [.request, special, nil])
            XCTAssertEqual(results.map(\.form), [.interrogative, nil, nil])
        }
        let mainOnly = Sample(claims: [], reading: fixture.replacing(sample.reading, clauses: [sample.reading.clauses[0]]))
        XCTAssertEqual(mainOnly.reading.grammarReading, sample.reading.grammarReading)
        assertGrammarError(["speechActs", "0", "clauseID"], "unknown clause `aside`") {
            try fixture.resolve(requests, mainOnly)
        }
    }

    func testAuthoredFormRemainsUnknownOrConflictingWithThePattern() throws {
        let fixture = try Fixture()
        let rows: [(ClauseStructure.ClauseForm?, ClauseStructure.ConstructionOutcome)] = [
            (nil, .insufficientInformation), (.declarative, .conflicts)
        ]
        try rows.forEach { form, outcome in
            let sample = try fixture.sample(form: form)
            let result = try XCTUnwrap(fixture.resolve([request], sample).first)
            XCTAssertEqual(result.form, form)
            XCTAssertEqual(result.construction?.syntax.outcome, outcome)
            XCTAssertEqual(result.primary, .request)
        }
        let source = try fixture.sample().reading
        let absent = Sample(claims: [], reading: fixture.replacing(source, selections: []))
        let result = try XCTUnwrap(fixture.resolve([request], absent).first)
        XCTAssertNil(result.construction)
        XCTAssertNil(result.form)
        XCTAssertEqual(result.primary, .request)
    }

    func testDetailedMixedAndWholeCoverageRetainTheExistingConstructionCheck() throws {
        let fixture = try Fixture()
        let detailed = try fixture.sample()
        let expected = try fixture.resolve([request], detailed)
        let assignment = try XCTUnwrap(detailed.reading.constructionSelections.first?.assignment)
        let syntax = try fixture.clauses.checkConstruction(fixture.questionPattern, assignment: assignment, in: detailed.reading)
        XCTAssertEqual(expected.first?.construction?.syntax, syntax)
        XCTAssertEqual(expected.first?.construction?.agreement, try fixture.clauses.checkAgreement(in: detailed.reading, clauseID: "main"))
        XCTAssertEqual(syntax.outcome, .fits)
        try [Set<String>(), ["close"], Set(fixture.questionWords)].forEach { wholeWords in
            let sample = try fixture.sample(wholeWords: wholeWords)
            let result = try fixture.clauses.resolveSpeechActs(
                [request], in: sample.reading, language: fixture.language, wholeForms: sample.claims
            )
            let saved = try LanguageDescription.withWholeFormCoverage(
                language: fixture.language, clauses: fixture.clauses, readings: [sample.reading.grammarReading],
                clauseReadings: [sample.reading], wholeFormsByReadingID: [sample.reading.grammarReading.id: sample.claims]
            )
            XCTAssertEqual(result, expected)
            XCTAssertEqual(
                result.compactMap(\.construction),
                try saved.checkSavedConstructions(in: sample.reading, language: fixture.language)
            )
        }
    }

    func testInterrogativeCanCarryAnAbilityQuestionARequestOrNoActInEitherOrder() throws {
        let fixture = try Fixture()
        let ability = try fixture.sample(listener: "ability-addressee")
        let requestSample = try fixture.sample(listener: "listener")
        let unspecified = try fixture.sample()
        XCTAssertEqual(ability.reading.grammarReading, requestSample.reading.grammarReading)
        XCTAssertEqual(ability.reading.clauses, requestSample.reading.clauses)
        XCTAssertEqual(ability.reading.constructionSelections, unspecified.reading.constructionSelections)
        let candidates: [(Sample, SpeechAct.Kind?)] = [(ability, .question), (requestSample, .request), (unspecified, nil)]
        try [candidates, Array(candidates.reversed())].forEach { order in
            try order.forEach { sample, intent in
                let selected: [SpeechAct.Assignment] = intent.map { [.init(clauseID: "main", primary: $0)] } ?? []
                let result = try XCTUnwrap(fixture.resolve(selected, sample).first)
                XCTAssertEqual(result.form, .interrogative)
                XCTAssertEqual(result.construction?.syntax.outcome, .fits)
                XCTAssertEqual(result.primary, intent)
            }
        }
        let empty = Sample(claims: [], reading: fixture.replacing(unspecified.reading, clauses: [], selections: []))
        XCTAssertEqual(try fixture.resolve([], empty), [])
    }

    func testInvalidCoverageTakesPrecedenceEvenWithoutAnActAssignment() throws {
        let fixture = try Fixture()
        let mixed = try fixture.sample(wholeWords: ["close"])
        let path = ["wholeForms", "0", "spokenPositions", "0"]
        let foreign = SpeechAct.Assignment(clauseID: "missing", primary: .request)
        [[SpeechAct.Assignment](), [foreign]].forEach { assignments in
            let claims: [(WordStructure.WholeFormCoverage, [String], String)] = [
                (.init(grammaticalWordID: "close", spokenPositions: [.init(readingID: "other", wordIndex: 2)]),
                 path + ["readingID"], "spoken position belongs to another reading"),
                (.init(grammaticalWordID: "close", spokenPositions: [.init(readingID: "prepared", wordIndex: 1)]),
                 path, "spoken position overlaps a morpheme span")
            ]
            claims.forEach { claim, field, reason in
                assertGrammarError(field, reason) {
                    try fixture.clauses.resolveSpeechActs(assignments, in: mixed.reading, language: fixture.language, wholeForms: [claim])
                }
            }
            assertGrammarError(["words", "2", "lexicalReference", "formID"], "phonological forms conflict with the selected form") {
                try fixture.clauses.resolveSpeechActs(assignments, in: mixed.reading, language: fixture.language, wholeForms: [])
            }
        }
    }

    func testMalformedReadingAndConstructionTargetsRetainExistingDiagnostics() throws {
        let fixture = try Fixture()
        let source = try fixture.sample().reading
        let invalid = fixture.replacing(source, clauses: [.init(id: "main", predicateWordID: "foreign")])
        let repeated = fixture.replacing(source, clauses: source.clauses + source.clauses)
        let assigned = try XCTUnwrap(source.constructionSelections.first)
        let wrongPattern = fixture.replacing(source, selections: [.init(patternID: "foreign", assignment: assigned.assignment)])
        let wrongClause = fixture.replacing(source, selections: [
            .init(patternID: assigned.patternID, assignment: .init(clauseID: "foreign", form: .interrogative, slots: []))
        ])
        let repeatedSelection = fixture.replacing(source, selections: [assigned, assigned])
        let checks: [(ClauseReading, [String], String)] = [
            (invalid, ["clauses", "0", "predicateWordID"], "unknown predicate word"),
            (repeated, ["clauses", "1", "id"], "duplicate ID `main`"),
            (wrongPattern, ["constructionSelections", "0", "patternID"], "unknown clause pattern `foreign`"),
            (wrongClause, ["constructionSelections", "0", "assignment", "clauseID"], "unknown clause `foreign`"),
            (repeatedSelection, ["constructionSelections", "1", "assignment", "clauseID"], "duplicate pattern selection for clause `main`")
        ]
        checks.forEach { reading, path, reason in
            [[], [SpeechAct.Assignment(clauseID: "also-foreign", primary: .request)]].forEach { assignments in
                assertGrammarError(path, reason) {
                    try fixture.clauses.resolveSpeechActs(assignments, in: reading)
                }
            }
        }
    }

    func testRejectsDuplicateUnknownAndEmptyAssignmentsAtTheAuthoredField() throws {
        let fixture = try Fixture()
        let sample = try fixture.sample()
        let question = SpeechAct.Assignment(clauseID: "main", primary: .question)
        let other = SpeechAct.Assignment(clauseID: "foreign", primary: .question)
        let empty = SpeechAct.Assignment(clauseID: "main", primary: .init(rawValue: ""))
        let cases: [([SpeechAct.Assignment], [String], String)] = [
            ([request, question], ["speechActs", "1", "clauseID"], "duplicate primary speech act for clause `main`"),
            ([request, request], ["speechActs", "1", "clauseID"], "duplicate primary speech act for clause `main`"),
            ([request, other], ["speechActs", "1", "clauseID"], "unknown clause `foreign`"),
            ([empty], ["speechActs", "0", "primary"], "empty primary speech act ID")
        ]
        cases.forEach { acts, path, reason in
            assertGrammarError(path, reason) { try fixture.resolve(acts, sample) }
        }
    }

    func testRegisterAndPolitenessVaryIndependentlyOfIntentAndSyntax() throws {
        let fixture = try Fixture()
        let condition = UsageCondition(languageID: fixture.language.id, entryID: "could", formID: "could", requirements: [
            .init(.register, allowedValues: ["formal"]), .init(.politeness(.addressee), allowedValues: ["deferential"])
        ])
        let rows: [(String?, String?, [UsageCheck.Outcome])] = [
            ("formal", "deferential", [.fits, .fits]),
            ("casual", "deferential", [.conflicts, .fits]),
            ("formal", "familiar", [.fits, .conflicts]),
            (nil, nil, [.insufficientInformation, .insufficientInformation])
        ]
        try [Set<String>(), ["close"]].forEach { wholeWords in
            let sample = try fixture.sample(wholeWords: wholeWords)
            let expected = try fixture.resolve([request], sample)
            try rows.forEach { register, politeness, outcomes in
                let context = UsageContext(register: register, participants: [.addressee: "listener"],
                                           politeness: politeness.map { [.addressee: $0] } ?? [:])
                let usage = sample.claims.isEmpty
                    ? try fixture.clauses.checkUsage(condition, for: "could", context: context, in: sample.reading)
                    : try fixture.clauses.checkUsage(condition, for: "could", context: context, in: sample.reading,
                                                     language: fixture.language, wholeForms: sample.claims)
                XCTAssertEqual(usage.requirementChecks.map(\.outcome), outcomes)
                XCTAssertEqual(usage.context, context)
                XCTAssertEqual(usage.participants[.addressee]?.id, "listener")
                XCTAssertEqual(try fixture.resolve([request], sample), expected)
                let question = try fixture.resolve([.init(clauseID: "main", primary: .question)], sample).first
                XCTAssertEqual(question?.construction, expected.first?.construction)
                XCTAssertEqual(question?.primary, .question)
                XCTAssertEqual(expected.first?.primary, .request)
            }
        }
    }
}

private extension SpeechActTests {
    struct Fixture {
        let clauses: ClauseStructure
        let language: Language
        let questionPattern: ClauseStructure.ClausePattern
        let questionWords = ["could", "you", "close", "the", "door"]

        init() throws {
            let phonology = try Phonology(phonemes: ["placeholder": PhonemeFixture.vowel(id: "placeholder")])
            let ids = questionWords + ["it", "sticks", "wait"]
            let forms = try ids.map { try PhonologicalForm(id: $0, syllables: [.init(nucleus: ["placeholder"], stress: .unannotated)]) }
            let language = try Language(id: "speech-act-controls", name: "Speech act controls",
                                        phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
            let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "unit")])
            let entries = ids.map { id in
                WordEntry(id: id, senses: [], forms: [.init(id: id, phonologicalFormIDs: [id])])
            }
            let one = ClauseStructure.Cardinality(minimum: 1, maximum: 1)
            let question = ClauseStructure.ClausePattern(id: "yes-no", form: .interrogative, slots: [
                .init(id: "subject", allowedFillers: [.word], cardinality: one, relationID: "subject"),
                .init(id: "predicate", allowedFillers: [.word], cardinality: one),
                .init(id: "object", allowedFillers: [.word], cardinality: one, relationID: "object")
            ])
            let words = try WordStructure(grammar: grammar, entries: entries)
            self.clauses = try .withPatterns(words: words, relationIDs: ["subject", "object"], roleIDs: [], clausePatterns: [question])
            self.language = language
            self.questionPattern = question
        }
    }

    struct Sample {
        let claims: [WordStructure.WholeFormCoverage]
        let reading: ClauseReading
    }

    func assertGrammarError<Value>(
        _ path: [String], _ reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> Value
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            XCTAssertEqual(error as? Grammar.ValidationError, .init(path: path, reason: reason), file: file, line: line)
        }
    }

    var request: SpeechAct.Assignment {
        .init(clauseID: "main", primary: .request)
    }
}

private extension SpeechActTests.Fixture {
    func replacing(
        _ reading: ClauseReading, clauses: [ClauseReading.Clause]? = nil, selections: [ClauseReading.ConstructionSelection]? = nil
    ) -> ClauseReading {
        .withConstructionSelections(grammarReading: reading.grammarReading, clauses: clauses ?? reading.clauses,
                                    phrases: reading.phrases, events: reading.events, participants: reading.participants,
                                    wordOrder: reading.wordOrder, constructionSelections: selections ?? reading.constructionSelections)
    }

    func resolve(_ assignments: [SpeechAct.Assignment], _ sample: SpeechActTests.Sample) throws -> [SpeechAct] {
        if sample.claims.isEmpty {
            return try clauses.resolveSpeechActs(assignments, in: sample.reading)
        }
        return try clauses.resolveSpeechActs(assignments, in: sample.reading, language: language, wholeForms: sample.claims)
    }

    func sample(
        form: ClauseStructure.ClauseForm? = .interrogative, includeOtherClauses: Bool = false,
        listener: String = "listener", wholeWords: Set<String> = []
    ) throws -> SpeechActTests.Sample {
        let ids = questionWords + (includeOtherClauses ? ["it", "sticks", "wait"] : [])
        let phrase = try PhonologicalPhrase(id: "speech", forms: ids, boundaries: ids.dropFirst().map { _ in .word })
        let prepared = PreparedGrammaticalReading(id: "prepared", languageID: language.id, phrase: phrase, words: ids.map { id in
            .withLexicalReference(id: id, reference: .init(entryID: id, formID: id))
        }, morphemes: ids.enumerated().compactMap { index, id in
            wholeWords.contains(id) ? nil : .init(id: "m-\(id)", morphemeID: "unit", grammaticalWordID: id,
                                                   spans: [.init(wordIndex: index, segments: 0..<1)])
        })
        let subject = ClauseReading.Argument(id: "you-arg", relationID: "subject", realization: .overt(.word("you")))
        let object = ClauseReading.Argument(id: "door-arg", relationID: "object", realization: .overt(.word("door")))
        let primary = ClauseReading.Clause(id: "main", predicateWordID: "close", phraseID: "question-phrase",
                                           arguments: [subject, object], argumentsComplete: true)
        let others: [ClauseReading.Clause] = includeOtherClauses
            ? [.init(id: "aside", predicateWordID: "sticks"), .init(id: "open", predicateWordID: "wait")] : []
        let syntax = ClauseStructure.ConstructionAssignment(clauseID: primary.id, form: form, slots: [
            .init(slotID: "subject", occurrences: [.argument(subject.id)]),
            .init(slotID: "predicate", occurrences: [.member(.word("close"))]),
            .init(slotID: "object", occurrences: [.argument(object.id)])
        ])
        let reading = ClauseReading.withConstructionSelections(
            grammarReading: prepared, clauses: [primary] + others,
            phrases: [.init(id: "question-phrase", members: questionWords.map(ClauseReading.Member.word))],
            participants: [.init(id: listener)], wordOrder: ids,
            constructionSelections: [.init(patternID: questionPattern.id, assignment: syntax)]
        )
        let claims: [WordStructure.WholeFormCoverage] = ids.enumerated().compactMap { index, id in
            wholeWords.contains(id) ? .init(grammaticalWordID: id, spokenPositions: [.init(readingID: prepared.id, wordIndex: index)]) : nil
        }
        return .init(claims: claims, reading: reading)
    }
}
