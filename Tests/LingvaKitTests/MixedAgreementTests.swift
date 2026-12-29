import LingvaKit
import XCTest

final class MixedAgreementTests: XCTestCase {
    func testAgreementAndOrderHaveIndependentOutcomes() throws {
        let fixture = try English()
        let reverse = try fixture.reading(subject: "she", predicate: "runs", reversed: true)
        let order = try fixture.checkPattern(reverse)
        XCTAssertEqual(order.outcome, .conflicts)
        XCTAssertEqual(order.clause.orderAlternatives[0].findings.first?.occurrences, [.argument("agent"), .member(.word("verb"))])
        XCTAssertEqual(try fixture.checkAgreement(reverse).outcome, .fits)

        let noOrder = try fixture.reading(subject: "she", predicate: "runs", suppliesOrder: false)
        XCTAssertEqual(try fixture.checkPattern(noOrder).outcome, .insufficientInformation)
        XCTAssertEqual(try fixture.checkAgreement(noOrder).outcome, .fits)

        let wrongReference = ClauseReading(grammarReading: reverse.reading.grammarReading, clauses: reverse.reading.clauses,
                                           phrases: reverse.reading.phrases, wordOrder: ["subject", "verb"])
        let malformed = Sample(reading: wrongReference, wholeForms: reverse.wholeForms)
        assertGrammarError(["wordOrder", "1"]) { try fixture.checkPattern(malformed) }
        assertGrammarError(["wordOrder", "1"]) { try fixture.checkAgreement(malformed) }
    }

    func testBrokenCoverageAndFeatureContradictionsAreValidationErrors() throws {
        let fixture = try English()
        let sample = try fixture.reading(subject: "she", predicate: "runs")
        let foreign = Sample(reading: sample.reading, wholeForms: [
            .init(grammaticalWordID: "subject", spokenPositions: [.init(readingID: "another-reading", wordIndex: 0)])
        ])
        let coveragePath = ["wholeForms", "0", "spokenPositions", "0", "readingID"]
        assertGrammarError(coveragePath) { try fixture.checkAgreement(foreign, clauseID: "unknown-clause") }
        assertGrammarError(coveragePath) { try fixture.checkPattern(foreign, assignment: .init(clauseID: "unknown-clause", slots: [])) }

        let incomplete = Sample(reading: sample.reading, wholeForms: [])
        XCTAssertThrowsError(try fixture.checkAgreement(incomplete)) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["words", "1", "lexicalReference", "formID"])
        }

        let wrongCellFeature = try fixture.reading(subject: "she", predicate: "runs", subjectValue: .specified("pl"))
        let wordPath = ["words", "1", "features", "number", "value"]
        assertGrammarError(wordPath) { try fixture.checkAgreement(wrongCellFeature) }
        assertGrammarError(wordPath) { try fixture.checkPattern(wrongCellFeature) }

        let wrongArgument = try fixture.reading(subject: "she", predicate: "runs", argumentValue: .specified("pl"))
        let argumentPath = ["clauses", "0", "arguments", "0", "features", "number"]
        assertGrammarError(argumentPath) { try fixture.checkAgreement(wrongArgument) }
        assertGrammarError(argumentPath) { try fixture.checkPattern(wrongArgument) }

        assertGrammarError(["clauseID"]) { try fixture.checkAgreement(sample, clauseID: "unknown-clause") }
        assertGrammarError(["assignment", "slots", "0", "occurrences", "0"]) {
            try fixture.checkPattern(sample, assignment: .init(clauseID: "main", slots: [
                .init(slotID: "subject", occurrences: [.argument("unknown-argument")])
            ]))
        }
    }

    func testCompetingControllersRemainUnresolvedEvenWhenTheyShareSpeech() throws {
        let fixture = try English()
        let sample = try fixture.reading(subject: "she", predicate: "runs")
        let reading = sample.reading
        let extra = ClauseReading.Argument(id: "another-argument", relationID: "subject", realization: .overt(.word("subject")))
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "verb", constructionID: "present",
                                          arguments: reading.clauses[0].arguments + [extra], argumentsComplete: true)
        let ambiguous = Sample(reading: .init(grammarReading: reading.grammarReading, clauses: [clause], wordOrder: reading.wordOrder),
                               wholeForms: sample.wholeForms)
        XCTAssertEqual(try fixture.checkAgreement(ambiguous), .init(outcome: .insufficientInformation))
    }

    func testConstructionAndAgreementMatchTheExistingFullyDetailedChecks() throws {
        let fixture = try English()
        let sample = try fixture.reading(subject: "she", predicate: "runs", wholeWord: nil)
        let originalAgreement = try fixture.clauses.checkAgreement(in: sample.reading, clauseID: "main")
        let originalConstruction = try fixture.clauses.checkConstruction(
            fixture.pattern, assignment: fixture.assignment, in: sample.reading
        )
        XCTAssertEqual(try fixture.checkAgreement(sample), originalAgreement)
        XCTAssertEqual(try fixture.checkPattern(sample), originalConstruction)
    }

    func testHindiMixedControllerAndDefaultUncertainty() throws {
        let fixture = try Hindi()
        let rows: [(Value?, String?, Bool, String, ClauseStructure.AgreementCheck)] = [
            (.specified("ergative"), "nominative", true, "feminine",
             .init(outcome: .fits, source: .argument("object"), expected: ["gender": "feminine", "number": "sg"])),
            (.specified("ergative"), "accusative", true, "masculine",
             .init(outcome: .fits, source: .defaultValues, expected: ["gender": "masculine", "number": "sg"])),
            (.unknown, "nominative", true, "feminine", .init(outcome: .insufficientInformation)),
            (.specified("ergative"), "accusative", false, "masculine", .init(outcome: .insufficientInformation)),
            (.specified("ergative"), nil, false, "masculine", .init(outcome: .insufficientInformation))
        ]
        try rows.forEach { subjectCase, objectCase, complete, predicateGender, expected in
            let sample = try fixture.reading(subjectCase: subjectCase, objectCase: objectCase,
                                             complete: complete, predicateGender: predicateGender)
            XCTAssertEqual(try fixture.clauses.checkAgreementWithCoverage(
                in: sample.reading, clauseID: "hindi-clause", language: fixture.language, wholeForms: sample.wholeForms
            ), expected)
        }
    }

    func testJapaneseSharedParticipantKeepsOvertObjectAndUnexpressedSubjectDistinct() throws {
        // A reduced control based on the shared-participant reading in ClauseReadingTests.
        let language = try opaqueLanguage("ja-d45", forms: ["man", "arrest", "escape"])
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "token")])
        let words = try WordStructure(grammar: grammar, entries: [
            .init(id: "man", senses: [], forms: [.init(id: "man", phonologicalFormIDs: ["man"])])
        ])
        let clauses = try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: ["agent", "patient"],
                                          constructions: [.init(id: "plain")])
        let phrase = try PhonologicalPhrase(id: "events", forms: ["man", "arrest", "escape"], boundaries: [.word, .word])
        let reading = Reading(id: "events-reading", languageID: language.id, phrase: phrase, words: [
            .withLexicalReference(id: "man", reference: .init(entryID: "man", formID: "man")), .init(id: "arrest"), .init(id: "escape")
        ], morphemes: [token("arrest", at: 1), token("escape", at: 2)])
        let participant = ClauseReading.Participant(id: "same-man")
        let clauseReading = ClauseReading(grammarReading: reading, clauses: [
            .init(id: "first", predicateWordID: "arrest", constructionID: "plain", arguments: [
                .init(id: "local", relationID: "object", realization: .overt(.word("man")))
            ], argumentsComplete: true),
            .init(id: "second", predicateWordID: "escape", constructionID: "plain", arguments: [
                .init(id: "local", relationID: "subject", realization: .unexpressed)
            ], argumentsComplete: true)
        ], events: [
            .init(id: "arrest-event", clauseID: "first", roles: [.init(roleID: "patient", participantID: participant.id, argumentID: "local")]),
            .init(id: "escape-event", clauseID: "second", roles: [.init(roleID: "agent", participantID: participant.id, argumentID: "local")])
        ], participants: [participant], wordOrder: ["man", "arrest", "escape"])
        let coverage = [claim("man", in: reading, at: 0)]
        let object = ClauseStructure.ClausePattern(id: "object", slots: [.init(id: "object", allowedFillers: [.word], relationID: "object")])
        let subject = ClauseStructure.ClausePattern(id: "subject", slots: [
            .init(id: "subject", allowedFillers: [], expression: .unexpressed, relationID: "subject"),
            .init(id: "optional", allowedFillers: [.word], cardinality: .init(minimum: 0, maximum: 1), relationID: "object")
        ])
        let first = try clauses.checkConstructionWithCoverage(object, assignment: .init(clauseID: "first", slots: [
            .init(slotID: "object", occurrences: [.argument("local")])
        ]), in: clauseReading, language: language, wholeForms: coverage)
        let second = try clauses.checkConstructionWithCoverage(subject, assignment: .init(clauseID: "second", slots: [
            .init(slotID: "subject", occurrences: [.argument("local")])
        ]), in: clauseReading, language: language, wholeForms: coverage)
        XCTAssertEqual(first.outcome, .fits)
        XCTAssertEqual(second.outcome, .fits)
        XCTAssertEqual(try clauses.checkAgreementWithCoverage(
            in: clauseReading, clauseID: "second", language: language, wholeForms: coverage
        ).outcome, .notApplicable)

        try [true, false].forEach { complete in
            let absent = ClauseReading(grammarReading: reading, clauses: [
                clauseReading.clauses[0],
                .init(id: "second", predicateWordID: "escape", constructionID: "plain", argumentsComplete: complete)
            ], events: [clauseReading.events[0]], participants: [participant], wordOrder: clauseReading.wordOrder)
            let result = try clauses.checkConstructionWithCoverage(subject, assignment: .init(clauseID: "second", slots: []),
                                                                   in: absent, language: language, wholeForms: coverage)
            XCTAssertEqual(result.outcome, complete ? .conflicts : .insufficientInformation)
        }
    }

    func testNestedPhraseAndArgumentMembershipKeepSeparateIdentities() throws {
        let fixture = try English()
        let sample = try fixture.reading(subject: "they", predicate: "run", phraseArgument: true, argumentValue: .specified("pl"))
        let phrasePatterns: [ClauseStructure.PhrasePattern] = [
            .init(id: "outer-pattern", slots: [.init(id: "part", allowedFillers: [.phrase("inner-pattern")])]),
            .init(id: "inner-pattern", slots: [.init(id: "head", allowedFillers: [.word])])
        ]
        let pattern = ClauseStructure.ClausePattern(id: "nested", slots: [
            .init(id: "subject", allowedFillers: [.phrase("outer-pattern")], relationID: "subject"),
            .init(id: "same-material", allowedFillers: [.phrase("outer-pattern")]),
            .init(id: "predicate", allowedFillers: [.word])
        ], orderAlternatives: fixture.pattern.orderAlternatives)
        let assignment = ClauseStructure.ConstructionAssignment(clauseID: "main", slots: fixture.assignment.slots + [
            .init(slotID: "same-material", occurrences: [.member(.phrase("outer"))])
        ], phraseAssignments: [
            .init(phraseID: "outer", patternID: "outer-pattern", slots: [.init(slotID: "part", occurrences: [.member(.phrase("inner"))])]),
            .init(phraseID: "inner", patternID: "inner-pattern", slots: [.init(slotID: "head", occurrences: [.member(.word("subject"))])])
        ])
        let result = try fixture.clauses.checkConstructionWithCoverage(
            pattern, assignment: assignment, phrasePatterns: phrasePatterns,
            in: sample.reading, language: fixture.language, wholeForms: sample.wholeForms
        )
        XCTAssertEqual(result.outcome, .fits)
        XCTAssertEqual(result.assignment, assignment)
        XCTAssertEqual(result.phrases.map(\.phraseID), ["outer", "inner"])
        XCTAssertTrue(result.phrases.allSatisfy { $0.outcome == .fits })
        XCTAssertEqual(try fixture.checkAgreement(sample), .init(outcome: .fits, source: .argument("agent"), expected: ["number": "pl"]))
        let unrecordedPhrase = try fixture.reading(subject: "they", predicate: "run", phraseArgument: true)
        XCTAssertEqual(try fixture.checkAgreement(unrecordedPhrase).outcome, .insufficientInformation)
    }

    func testPresentTenseAgreementUsesCellAndFormWithEitherCoverageMode() throws {
        let fixture = try English()
        let cases: [(String, String, String, ClauseStructure.AgreementCheck.Outcome)] = [
            ("she", "runs", "sg", .fits), ("they", "run", "pl", .fits),
            ("she", "run", "sg", .conflicts), ("they", "runs", "pl", .conflicts)
        ]
        try cases.forEach { subject, predicate, expected, outcome in
            try ["subject", "verb"].forEach { whole in
                let sample = try fixture.reading(subject: subject, predicate: predicate, wholeWord: whole)
                XCTAssertEqual(try fixture.checkPattern(sample).outcome, .fits)
                XCTAssertEqual(try fixture.checkAgreement(sample), .init(
                    outcome: outcome, source: .argument("agent"), expected: ["number": expected]
                ))
            }
        }

        let contextual = try fixture.reading(subject: "they", predicate: "run", selectsCell: false, argumentValue: .specified("pl"))
        XCTAssertEqual(try fixture.checkAgreement(contextual).outcome, .fits)
        let unrecorded = try fixture.reading(subject: "they", predicate: "run", selectsCell: false)
        XCTAssertEqual(try fixture.checkAgreement(unrecorded).outcome, .insufficientInformation)
    }
}

private typealias Reading = PreparedGrammaticalReading
private typealias Value = Reading.Feature.Value

private struct Sample {
    let reading: ClauseReading
    let wholeForms: [WordStructure.WholeFormCoverage]
}

private struct English {
    let clauses: ClauseStructure
    let language: Language

    init() throws {
        language = try opaqueLanguage("en-d45", forms: ["she", "they", "run", "runs"])
        let grammar = try Grammar(languageID: language.id, categories: ["number": ["sg", "pl"], "tense": ["present"]],
                                  morphemes: [.init(id: "token")])
        let subjects = [("she", "sg"), ("they", "pl")].map { id, number in
            WordEntry.withParadigm(id: id, senses: [], forms: [WordForm(id: id, phonologicalFormIDs: [id])],
                                   cells: [.init(id: number, values: ["number": number], formIDs: [id])])
        }
        let verbs = [("run", "pl"), ("runs", "sg")].map { id, number in
            WordForm(id: id, features: ["number": .init(value: .specified(number)), "tense": .init(value: .specified("present"))],
                     phonologicalFormIDs: [id])
        }
        let words = try WordStructure(grammar: grammar, entries: subjects + [.init(id: "run", senses: [], forms: verbs)])
        clauses = try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: [], constructions: [
            .init(id: "present", agreement: .init(categories: ["number"], controllers: [.init(relationID: "subject")]))
        ])
    }
}

private extension English {
    var assignment: ClauseStructure.ConstructionAssignment {
        .init(clauseID: "main", slots: [
            .init(slotID: "subject", occurrences: [.argument("agent")]),
            .init(slotID: "predicate", occurrences: [.member(.word("verb"))])
        ])
    }

    var pattern: ClauseStructure.ClausePattern {
        .init(id: "subject-first", agreementConstructionID: "present", slots: [
            .init(id: "subject", allowedFillers: [.word], relationID: "subject"),
            .init(id: "predicate", allowedFillers: [.word])
        ], orderAlternatives: [.init(id: "subject-before-verb", constraints: [
            .init(earlierSlotID: "subject", laterSlotID: "predicate")
        ])])
    }

    func checkAgreement(_ sample: Sample, clauseID: String = "main") throws -> ClauseStructure.AgreementCheck {
        try clauses.checkAgreementWithCoverage(in: sample.reading, clauseID: clauseID, language: language, wholeForms: sample.wholeForms)
    }

    func checkPattern(_ sample: Sample, assignment: ClauseStructure.ConstructionAssignment? = nil) throws -> ClauseStructure.ConstructionCheck {
        try clauses.checkConstructionWithCoverage(pattern, assignment: assignment ?? self.assignment, in: sample.reading,
                                                  language: language, wholeForms: sample.wholeForms)
    }

    func reading(
        subject: String, predicate: String, wholeWord: String? = "subject", reversed: Bool = false, suppliesOrder: Bool = true,
        selectsCell: Bool = true, subjectValue: Value? = nil, phraseArgument: Bool = false, argumentValue: Value? = nil
    ) throws -> Sample {
        let subjectCell = subject == "she" ? "sg" : "pl"
        let subjectReference: Reading.Word.LexicalReference = selectsCell
            ? .selectingCell(entryID: subject, cellID: subjectCell, formID: subject) : .init(entryID: subject, formID: subject)
        let forms = reversed ? [predicate, subject] : [subject, predicate]
        let order = reversed ? ["verb", "subject"] : ["subject", "verb"]
        let subjectFeatures = subjectValue.map { ["number": Reading.Feature(value: $0)] } ?? [:]
        let phrase = try PhonologicalPhrase(id: "english", forms: forms, boundaries: [.word])
        let reading = Reading(id: "english-reading", languageID: language.id, phrase: phrase, words: [
            .withLexicalReference(id: "verb", reference: .init(entryID: "run", formID: predicate)),
            .withLexicalReference(id: "subject", reference: subjectReference, features: subjectFeatures)
        ], morphemes: order.enumerated().compactMap { $0.element == wholeWord ? nil : token($0.element, at: $0.offset) })
        let phrases: [ClauseReading.Phrase] = phraseArgument ? [
            .init(id: "outer", members: [.phrase("inner")], headWordID: "subject"),
            .init(id: "inner", members: [.word("subject")], headWordID: "subject")
        ] : []
        let argument: ClauseReading.Member = phraseArgument ? .phrase("outer") : .word("subject")
        let argumentFeatures = argumentValue.map { ["number": $0] } ?? [:]
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "verb", constructionID: "present", arguments: [
            .init(id: "agent", relationID: "subject", realization: .overt(argument), features: argumentFeatures)
        ], argumentsComplete: true)
        let claims = order.enumerated().compactMap { $0.element == wholeWord ? claim($0.element, in: reading, at: $0.offset) : nil }
        return .init(reading: .init(grammarReading: reading, clauses: [clause], phrases: phrases, wordOrder: suppliesOrder ? order : nil),
                     wholeForms: claims)
    }
}

private struct Hindi {
    let clauses: ClauseStructure
    let language: Language

    init() throws {
        language = try opaqueLanguage("hi-d45", forms: ["ram-ne", "chiriya", "dekh-i", "sita-ne", "radha-ko", "pit-a"])
        let grammar = try Grammar(languageID: language.id, categories: [
            "case": ["ergative", "nominative", "accusative"], "number": ["sg"], "gender": ["feminine", "masculine"]
        ], morphemes: [.init(id: "token")])
        let words = try WordStructure(grammar: grammar, entries: [
            .init(id: "subjects", senses: [], forms: ["ram-ne", "sita-ne"].map { .init(id: $0, phonologicalFormIDs: [$0]) })
        ])
        clauses = try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: [], constructions: [
            .init(id: "hindi", agreement: .init(categories: ["gender", "number"], controllers: [
                .init(relationID: "subject", when: ["case": "nominative"]),
                .init(relationID: "object", when: ["case": "nominative"])
            ], defaultValues: ["gender": "masculine", "number": "sg"]))
        ])
    }
}

private extension Hindi {
    func reading(subjectCase: Value?, objectCase: String?, complete: Bool, predicateGender: String) throws -> Sample {
        // The labels follow the object/default fixtures in ClauseAgreementTests.
        let forms = predicateGender == "feminine" ? ["ram-ne", "chiriya", "dekh-i"] : ["sita-ne", "radha-ko", "pit-a"]
        let phrase = try PhonologicalPhrase(id: "hindi", forms: forms, boundaries: [.word, .word])
        let reading = Reading(id: "hindi-reading", languageID: language.id, phrase: phrase, words: [
            .withLexicalReference(id: "subject", reference: .init(entryID: "subjects", formID: forms[0])),
            .init(id: "object"),
            .withFeatures(id: "verb", features: ["gender": .init(value: .specified(predicateGender)), "number": .init(value: .specified("sg"))])
        ], morphemes: [token("object", at: 1), token("verb", at: 2)])
        var arguments: [ClauseReading.Argument] = [
            .init(id: "subject", relationID: "subject", realization: .overt(.word("subject")),
                  features: subjectCase.map { ["case": $0] } ?? [:])
        ]
        if let objectCase {
            arguments.append(.init(id: "object", relationID: "object", realization: .overt(.word("object")), features: [
                "case": .specified(objectCase), "gender": .specified("feminine"), "number": .specified("sg")
            ]))
        }
        let clause = ClauseReading.Clause(id: "hindi-clause", predicateWordID: "verb", constructionID: "hindi", arguments: arguments,
                                          argumentsComplete: complete)
        return .init(reading: .init(grammarReading: reading, clauses: [clause], wordOrder: ["subject", "object", "verb"]),
                     wholeForms: [claim("subject", in: reading, at: 0)])
    }
}

private func assertGrammarError<T>(
    _ path: [String], file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> T
) {
    XCTAssertThrowsError(try operation(), file: file, line: line) {
        XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, path, file: file, line: line)
    }
}

private func claim(_ wordID: String, in reading: Reading, at index: Int) -> WordStructure.WholeFormCoverage {
    .init(grammaticalWordID: wordID, spokenPositions: [.init(readingID: reading.id, wordIndex: index)])
}

private func opaqueLanguage(_ id: String, forms: [String]) throws -> Language {
    let forms = try forms.map { try PhonologicalForm(id: $0, syllables: [.init(nucleus: ["placeholder"], stress: .unannotated)]) }
    let phonology = try Phonology(phonemes: ["placeholder": PhonemeFixture.vowel(id: "placeholder")])
    return try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                        phonology: phonology)
}

private func token(_ id: String, at index: Int) -> Reading.MorphemeOccurrence {
    .init(id: id, morphemeID: "token", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: 0..<1)])
}
