import LingvaKit
import XCTest

final class ClauseAgreementTests: XCTestCase {
    func testAgreementResultsSurviveLanguageConfigurationRoundTrip() throws {
        let structure = try hindiStructure()
        var unresolvedSubject = declaredValues(HindiAgreementFixture.objectAgreement.subject)
        unresolvedSubject["case"] = .unknown
        let feminine = ["gender": "feminine", "number": "singular"]
        let cases: [(ClauseReading, ClauseStructure.AgreementCheck)] = try [
            (hindiReading(.subjectAgreement), .init(outcome: .fits, source: .argument("subject-argument"), expected: feminine)),
            (hindiReading(.objectAgreement), .init(outcome: .fits, source: .argument("object-argument"), expected: feminine)),
            (hindiReading(.defaultAgreement), .init(outcome: .fits, source: .defaultValues, expected: ["gender": "masculine", "number": "singular"])),
            (hindiReading(.bothControllersEligible), .init(outcome: .fits, source: .argument("subject-argument"), expected: feminine)),
            (hindiReading(.objectAgreement, subjectOverride: unresolvedSubject, readingID: "43b-unknown-subject-case"),
             .init(outcome: .insufficientInformation))
        ]
        let clauseReadings = cases.map { $0.0 }
        let readings = clauseReadings.map(\.grammarReading)
        // One opaque segment per word is enough to resolve the supplied fixture spans.
        let forms = try Set(readings.flatMap { $0.phrase.forms }).sorted().map { id in
            try PhonologicalForm(id: id, syllables: [.init(nucleus: ["placeholder"], stress: .unannotated)])
        }
        let phonology = try Phonology(phonemes: ["placeholder": PhonemeFixture.vowel(id: "placeholder")])
        let language = try Language(id: "hi", name: "Hindi agreement fixture",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
        let description = try LanguageDescription(language: language, clauses: structure, readings: readings, clauseReadings: clauseReadings)
        let configuration = try LanguageConfiguration(entries: [.init(language: language, description: description)])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
        defer { try? FileManager.default.removeItem(at: url) }
        try configuration.save(to: url)

        let reopened = try LanguageConfiguration.load(from: url)
        let loaded = try XCTUnwrap(reopened.entries.first?.description)
        XCTAssertEqual(loaded, description)
        let loadedStructure = try XCTUnwrap(loaded.clauses)
        let byID = Dictionary(uniqueKeysWithValues: loaded.clauseReadings.map { ($0.grammarReading.id, $0) })
        try cases.forEach { original, expected in
            let reading = try XCTUnwrap(byID[original.grammarReading.id])
            XCTAssertEqual(try loadedStructure.checkAgreement(in: reading, clauseID: "clause"), expected, reading.grammarReading.id)
        }
    }

    func testCompatibleAndUnknownCrossClauseEvidenceForOneWordIsAccepted() throws {
        let structure = try hindiStructure()
        try [Value.specified("singular"), .unknown].forEach { number in
            let reading = try readingWithSecondSubjectAssertion(number)
            try structure.validate(reading)
        }
    }

    func testCrossClauseEvidenceForOneOvertWordCannotDisagree() throws {
        let structure = try hindiStructure()
        let reading = try readingWithSecondSubjectAssertion(.specified("plural"))

        XCTAssertThrowsError(try structure.validate(reading)) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["clauses", "1", "arguments", "0", "features", "number"])
        }
    }

    func testDeclaredConstructionSetsPriorityAheadOfArgumentOrder() throws {
        let structure = try hindiStructure()
        let reading = try hindiReading(.bothControllersEligible)
        let result = try structure.checkAgreement(in: reading, clauseID: "clause")
        XCTAssertEqual(result.outcome, .fits)
        XCTAssertEqual(result.source, .argument("subject-argument"))
        XCTAssertEqual(result.expected, ["gender": "feminine", "number": "singular"])

        let withoutRule = try hindiReading(.bothControllersEligible, constructionID: "without-agreement")
        let outsideScope = try structure.checkAgreement(in: withoutRule, clauseID: "clause")
        XCTAssertEqual(outsideScope.outcome, .notApplicable)
        XCTAssertNil(outsideScope.source)
    }

    func testHindiBhatt43SelectsSubjectObjectAndDefaultAgreement() throws {
        let structure = try hindiStructure()
        let cases: [(HindiAgreementFixture, ClauseStructure.AgreementCheck.Source, [String: String])] = [
            (.subjectAgreement, .argument("subject-argument"), ["gender": "feminine", "number": "singular"]),
            (.objectAgreement, .argument("object-argument"), ["gender": "feminine", "number": "singular"]),
            (.defaultAgreement, .defaultValues, ["gender": "masculine", "number": "singular"])
        ]
        try cases.forEach { fixture, controller, expected in
            let reading = try hindiReading(fixture)
            let result = try structure.checkAgreement(in: reading, clauseID: "clause")
            XCTAssertEqual(result.outcome, .fits)
            XCTAssertEqual(result.source, controller)
            XCTAssertEqual(result.expected, expected)
        }
    }

    func testHindiContradictionInEitherAgreementCategoryFails() throws {
        let structure = try hindiStructure()
        try [
            ["gender": "masculine", "number": "singular"],
            ["gender": "feminine", "number": "plural"]
        ].forEach { changed in
            let reading = try hindiReading(.subjectAgreement, predicateValues: changed)
            let result = try structure.checkAgreement(in: reading, clauseID: "clause")
            XCTAssertEqual(result.outcome, .conflicts)
            XCTAssertEqual(result.source, .argument("subject-argument"))
            XCTAssertEqual(result.expected, ["gender": "feminine", "number": "singular"])
        }
    }

    func testInapplicableControllerFeatureConflictsAndUnknownStaysUnresolved() throws {
        let structure = try hindiStructure()
        let cases: [(Value, ClauseStructure.AgreementCheck.Outcome)] = [
            (.inapplicable, .conflicts), (.unknown, .insufficientInformation)
        ]
        try cases.forEach { number, expected in
            let reading = try hindiReading(.bothControllersEligible, subjectOverride: [
                "case": .specified("nominative"), "gender": .specified("feminine"), "number": number
            ])
            let result = try structure.checkAgreement(in: reading, clauseID: "clause")
            XCTAssertEqual(result.outcome, expected)
            XCTAssertEqual(result.source, .argument("subject-argument"))
        }
    }

    func testInapplicableRequiredPredicateValueConflictsWithAnUnresolvedControllerValue() throws {
        let structure = try hindiStructure()
        let supplied = try hindiReading(.subjectAgreement, subjectOverride: [
            "case": .specified("nominative"), "gender": .specified("feminine"), "number": .unknown
        ])
        let source = supplied.grammarReading
        let grammarReading = PreparedGrammaticalReading(id: source.id, languageID: source.languageID, phrase: source.phrase,
            words: source.words.map { word in
                word.id == "predicate" ? .withFeatures(id: word.id, features: [
                    "gender": .init(value: .specified("feminine")), "number": .init(value: .inapplicable)
                ]) : word
            }, morphemes: source.morphemes)
        let reading = ClauseReading(grammarReading: grammarReading, clauses: supplied.clauses, wordOrder: supplied.wordOrder)
        let result = try structure.checkAgreement(in: reading, clauseID: "clause")
        XCTAssertEqual(result.outcome, .conflicts)
        XCTAssertEqual(result.expected, ["gender": "feminine"])
        XCTAssertEqual(result.source, .argument("subject-argument"))
    }

    func testKnownEligibleHindiControllerWithUnknownNumberCannotFallThrough() throws {
        let structure = try hindiStructure()
        let cases: [Value?] = [.unknown, nil]
        try cases.forEach { number in
            let subject: [String: Value?] = [
                "case": .specified("nominative"), "gender": .specified("feminine"), "number": number
            ]
            let reading = try hindiReading(.bothControllersEligible, subjectOverride: subject.compactMapValues { $0 })
            let result = try structure.checkAgreement(in: reading, clauseID: "clause")
            XCTAssertEqual(result.outcome, .insufficientInformation)
            XCTAssertNotEqual(result.source, .argument("object-argument"))
            XCTAssertNotEqual(result.source, .defaultValues)
        }
    }

    func testLinkedLexicalFormCaseRejectsAContradictoryArgumentCase() throws {
        let (structure, reading) = try linkedHindiReading(subjectCase: .specified("nominative"))

        XCTAssertThrowsError(try structure.validate(reading)) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["clauses", "0", "arguments", "1", "features", "case"])
        }
    }

    func testLinkedLexicalFormsSupplyCaseAndPredicateNumber() throws {
        let cases: [(String, ClauseStructure.AgreementCheck.Outcome)] = [
            ("singular", .fits), ("plural", .conflicts)
        ]
        try cases.forEach { predicateNumber, expected in
            let (structure, reading) = try linkedHindiReading(subjectCase: .unknown, predicateNumber: predicateNumber)
            let result = try structure.checkAgreement(in: reading, clauseID: "clause")
            XCTAssertEqual(result.outcome, expected)
            XCTAssertEqual(result.source, .argument("object-argument"))
            XCTAssertEqual(result.expected, ["gender": "feminine", "number": "singular"])
        }
    }

    func testPartialArgumentListCannotEstablishAControllerOrFallback() throws {
        let structure = try hindiStructure()
        try [HindiAgreementFixture.subjectAgreement, .objectAgreement, .defaultAgreement].forEach { fixture in
            let reading = try hindiReading(fixture, argumentsComplete: false)
            let result = try structure.checkAgreement(in: reading, clauseID: "clause")
            XCTAssertEqual(result.outcome, .insufficientInformation, fixture.id)
            XCTAssertNil(result.source, fixture.id)
        }

        let withFixedValues = try hindiReading(.defaultAgreement, constructionID: "fixed", argumentsComplete: false)
        let fixed = try structure.checkAgreement(in: withFixedValues, clauseID: "clause")
        XCTAssertEqual(fixed.outcome, .fits)
        XCTAssertEqual(fixed.source, .defaultValues)
    }

    func testPhraseAgreementUsesArgumentFeaturesIndependentlyOfHeadFeatures() throws {
        let structure = try hindiStructure()
        let supplied = try hindiReading(.subjectAgreement, predicateValues: ["gender": "feminine", "number": "plural"])
        let source = supplied.grammarReading
        let grammarReading = PreparedGrammaticalReading(id: source.id, languageID: source.languageID, phrase: source.phrase,
            words: source.words.map { word in
                word.id == "subject" ? .withFeatures(id: word.id, features: ["number": .init(value: .specified("singular"))]) : word
            }, morphemes: source.morphemes)

        func reading(number: Value?) -> ClauseReading {
            let features = ["case": Value.specified("nominative"), "gender": .specified("feminine"), "number": number]
            return ClauseReading(grammarReading: grammarReading, clauses: [
                .init(id: "clause", predicateWordID: "predicate", constructionID: "hindi", arguments: [
                    .init(id: "subject-argument", relationID: "subject", realization: .overt(.phrase("subject-phrase")),
                          features: features.compactMapValues { $0 })
                ], argumentsComplete: true)
            ], phrases: [.init(id: "subject-phrase", members: [.word("subject"), .word("object")], headWordID: "subject")])
        }

        let plural = try structure.checkAgreement(in: reading(number: .specified("plural")), clauseID: "clause")
        XCTAssertEqual(plural.outcome, .fits)
        XCTAssertEqual(plural.expected["number"], "plural")
        let missing = try structure.checkAgreement(in: reading(number: nil), clauseID: "clause")
        XCTAssertEqual(missing.outcome, .insufficientInformation)
        XCTAssertNil(missing.expected["number"])
    }

    func testUnknownHindiSubjectCaseBlocksObjectAndDefaultAgreement() throws {
        let structure = try hindiStructure()
        try [HindiAgreementFixture.objectAgreement, .defaultAgreement].forEach { fixture in
            var subject = declaredValues(fixture.subject)
            subject["case"] = .unknown
            let reading = try hindiReading(fixture, subjectOverride: subject)
            let result = try structure.checkAgreement(in: reading, clauseID: "clause")
            XCTAssertEqual(result.outcome, .insufficientInformation)
            XCTAssertNil(result.source)
        }
    }
}

private extension ClauseAgreementTests {
    typealias Value = PreparedGrammaticalReading.Feature.Value

    func declaredValues(_ values: [String: String]) -> [String: Value] {
        values.mapValues { .specified($0) }
    }

    func hindiReading(
        _ fixture: HindiAgreementFixture, constructionID: String = "hindi",
        predicateValues: [String: String]? = nil, subjectOverride: [String: Value]? = nil, argumentsComplete: Bool = true,
        readingID: String? = nil
    ) throws -> ClauseReading {
        let phrase = try PhonologicalPhrase(id: fixture.id, forms: fixture.forms,
                                            boundaries: Array(repeating: .word, count: fixture.forms.count - 1))
        let wordIDs = fixture.forms.count == 4 ? ["subject", "object", "predicate", "auxiliary"] : ["subject", "object", "predicate"]
        let predicate = PreparedGrammaticalReading.Word.withFeatures(id: "predicate", features: (predicateValues ?? fixture.predicate).mapValues {
            .init(value: .specified($0))
        })
        let reading = PreparedGrammaticalReading(id: readingID ?? fixture.id, languageID: "hi", phrase: phrase, words: wordIDs.map { id in
            id == predicate.id ? predicate : .init(id: id)
        }, morphemes: wordIDs.enumerated().map { index, id in
            .init(id: "\(id)-material", morphemeID: "token", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: 0..<1)])
        })
        // Store the object first to exercise the construction's controller priority.
        return ClauseReading(grammarReading: reading, clauses: [
            .init(id: "clause", predicateWordID: "predicate", constructionID: constructionID,
                  arguments: [
                      .init(id: "object-argument", relationID: "object", realization: .overt(.word("object")),
                            features: declaredValues(fixture.object)),
                      .init(id: "subject-argument", relationID: "subject", realization: .overt(.word("subject")),
                            features: subjectOverride ?? declaredValues(fixture.subject))
                  ], argumentsComplete: argumentsComplete)
        ], wordOrder: wordIDs)
    }

    func hindiStructure(entries: [WordEntry] = []) throws -> ClauseStructure {
        let grammar = try Grammar(languageID: "hi", categories: [
            "case": ["accusative", "ergative", "nominative"], "gender": ["feminine", "masculine"], "number": ["plural", "singular"]
        ], morphemes: [.init(id: "token")])
        let words = try WordStructure(grammar: grammar, entries: entries)
        return try ClauseStructure(words: words, relationIDs: ["object", "subject"], roleIDs: [], constructions: [
            .init(id: "hindi", agreement: .init(categories: ["gender", "number"], controllers: [
                .init(relationID: "subject", when: ["case": "nominative"]),
                .init(relationID: "object", when: ["case": "nominative"])
            ], defaultValues: ["gender": "masculine", "number": "singular"])),
            .init(id: "fixed", agreement: .init(categories: ["gender", "number"], controllers: [],
                                                defaultValues: ["gender": "masculine", "number": "singular"])),
            .init(id: "without-agreement")
        ])
    }

    func linkedHindiReading(subjectCase: Value, predicateNumber: String = "singular") throws -> (ClauseStructure, ClauseReading) {
        let original = try hindiReading(.objectAgreement).grammarReading
        let entries = [
            WordEntry(id: "subject-entry", senses: [], forms: [
                .init(id: "ergative", features: ["case": .init(value: .specified("ergative"))])
            ]),
            WordEntry(id: "object-entry", senses: [], forms: [
                .init(id: "nominative", features: ["case": .init(value: .specified("nominative"))])
            ]),
            WordEntry(id: "predicate-entry", senses: [], forms: [
                .init(id: "inflected", features: ["number": .init(value: .specified(predicateNumber))])
            ])
        ]
        let grammarReading = PreparedGrammaticalReading(id: original.id, languageID: original.languageID, phrase: original.phrase, words: [
            .withLexicalReference(id: "subject", reference: .init(entryID: "subject-entry", formID: "ergative")),
            .withLexicalReference(id: "object", reference: .init(entryID: "object-entry", formID: "nominative")),
            .withLexicalReference(id: "predicate", reference: .init(entryID: "predicate-entry", formID: "inflected"),
                                  features: ["gender": .init(value: .specified("feminine"))])
        ], morphemes: original.morphemes)
        let reading = ClauseReading(grammarReading: grammarReading, clauses: [
            .init(id: "clause", predicateWordID: "predicate", constructionID: "hindi", arguments: [
                .init(id: "object-argument", relationID: "object", realization: .overt(.word("object")),
                      features: ["gender": .specified("feminine"), "number": .specified("singular")]),
                .init(id: "subject-argument", relationID: "subject", realization: .overt(.word("subject")), features: ["case": subjectCase])
            ], argumentsComplete: true)
        ])
        return (try hindiStructure(entries: entries), reading)
    }

    func readingWithSecondSubjectAssertion(_ number: Value) throws -> ClauseReading {
        // The extra clause is a synthetic control that reuses the supplied overt subject.
        let original = try hindiReading(.subjectAgreement)
        return ClauseReading(grammarReading: original.grammarReading, clauses: original.clauses + [
            .init(id: "second-clause", predicateWordID: "auxiliary", arguments: [
                .init(id: "shared-subject", relationID: "subject", realization: .overt(.word("subject")), features: ["number": number])
            ], argumentsComplete: true)
        ], wordOrder: original.wordOrder)
    }
}

private struct HindiAgreementFixture {
    let forms: [String]
    let id: String
    let object: [String: String]
    let predicate: [String: String]
    let subject: [String: String]
}

private extension HindiAgreementFixture {
    static var bothControllersEligible: Self {
        // A synthetic priority control for the authored agreement declaration.
        Self(forms: ["subject", "object", "predicate"], id: "priority",
             object: ["case": "nominative", "gender": "masculine", "number": "plural"],
             predicate: ["gender": "feminine", "number": "singular"],
             subject: ["case": "nominative", "gender": "feminine", "number": "singular"])
    }

    // Rajesh Bhatt, 2007 handout, example (43a–c). Form IDs label the supplied examples.
    // https://people.umass.edu/bhatt/papers/mit-nov2007-handout.pdf#page=14
    static var defaultAgreement: Self {
        Self(forms: ["sita-ne", "radha-ko", "pit-a"], id: "43c",
             object: ["case": "accusative", "gender": "feminine", "number": "singular"],
             predicate: ["gender": "masculine", "number": "singular"],
             subject: ["case": "ergative", "gender": "feminine", "number": "singular"])
    }

    static var objectAgreement: Self {
        Self(forms: ["ram-ne", "chiriya", "dekh-i"], id: "43b",
             object: ["case": "nominative", "gender": "feminine", "number": "singular"],
             predicate: ["gender": "feminine", "number": "singular"],
             subject: ["case": "ergative", "gender": "masculine", "number": "singular"])
    }

    static var subjectAgreement: Self {
        Self(forms: ["sita", "ram-ko", "pit-ti", "hai"], id: "43a",
             object: ["case": "accusative", "gender": "masculine", "number": "singular"],
             predicate: ["gender": "feminine", "number": "singular"],
             subject: ["case": "nominative", "gender": "feminine", "number": "singular"])
    }
}
