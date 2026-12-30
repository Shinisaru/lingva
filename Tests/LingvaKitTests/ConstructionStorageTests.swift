import LingvaKit
import XCTest

final class ConstructionStorageTests: XCTestCase {
    func testBrokenSelectionsFailAtConstruction() throws {
        let fixture = try SavedConstructionFixture()
        let original = try fixture.reading()
        let valid = try XCTUnwrap(original.constructionSelections.first)
        let originalAssignment = valid.assignment
        let invalidPhrase = ClauseStructure.PhraseAssignment(
            phraseID: "nominal", patternID: "foreign-nominal", slots: originalAssignment.phraseAssignments[1].slots
        )
        let nestedDamage = ClauseReading.ConstructionSelection(patternID: valid.patternID, assignment: .init(
            clauseID: originalAssignment.clauseID, form: originalAssignment.form, slots: originalAssignment.slots,
            phraseAssignments: [originalAssignment.phraseAssignments[0], invalidPhrase]
        ))
        let wrongClause = ClauseReading.ConstructionSelection(
            patternID: valid.patternID, assignment: .init(clauseID: "foreign-clause", slots: [])
        )
        let cases: [([ClauseReading.ConstructionSelection], [String], String)] = [
            ([.init(patternID: "foreign-pattern", assignment: originalAssignment)], ["0", "patternID"], "unknown clause pattern"),
            ([wrongClause], ["0", "assignment", "clauseID"], "unknown clause"),
            ([nestedDamage], ["0", "assignment", "phraseAssignments", "1", "patternID"], "unknown phrase pattern")
        ]
        let clauses = try fixture.structure()
        try cases.forEach { selections, field, reason in
            let damaged = ClauseReading.withConstructionSelections(
                grammarReading: original.grammarReading, clauses: original.clauses, phrases: original.phrases,
                wordOrder: original.wordOrder, constructionSelections: selections
            )
            XCTAssertThrowsError(try fixture.entry(clauses: clauses, interpretations: [damaged])) { error in
                switch error {
                case let LanguageConfigurationError.invalidField(owner, path, message):
                    XCTAssertEqual(owner, fixture.language.id)
                    XCTAssertEqual(path, ["description", "clauseReadings", "0", "constructionSelections"] + field)
                    XCTAssertTrue(message.contains(reason), message)
                default:
                    XCTFail("Expected an indexed construction selection failure, got \(error)")
                }
            }
        }
    }

    func testHindiControllerAndDefaultResultsStayClauseBasedAfterReload() throws {
        let fixture = try SavedHindiConstructionFixture()
        let description = try XCTUnwrap(fixture.entry.description)
        try fixture.verify(description, language: fixture.entry.language)
        try Schema26TestDocument.withDirectory { directory in
            let saved = directory.appendingPathComponent("hindi.json")
            let bytes = try Schema26TestDocument.save([fixture.entry], at: saved, version: 28)
            let reopened = try XCTUnwrap(LanguageConfiguration.load(from: saved).entries.first)
            try fixture.verify(XCTUnwrap(reopened.description), language: reopened.language)
            XCTAssertEqual(try Schema26TestDocument.save([reopened], at: saved, version: 28), bytes)
        }
    }

    func testInterpretationsKeepTheirOwnSelectionsWhenReordered() throws {
        let fixture = try SavedConstructionFixture()
        let clauses = try fixture.structure()
        let forward = try fixture.reading()
        let reverse = try fixture.reading(patternID: "reverse")
        let mixedConflict = try fixture.reading(predicate: "run", mixed: true)
        let incomplete = try fixture.reading(complete: false)
        let interpretations = [forward, reverse, mixedConflict, incomplete]
        let entries = try [interpretations, Array(interpretations.reversed())].map {
            try fixture.entry(clauses: clauses, interpretations: $0)
        }
        let expected = try [
            fixture.check(forward, in: entries[0]), fixture.check(reverse, in: entries[0]),
            fixture.check(mixedConflict, in: entries[0]), fixture.check(incomplete, in: entries[0])
        ]

        XCTAssertEqual(forward.grammarReading, reverse.grammarReading)
        XCTAssertEqual(forward.clauses, reverse.clauses)
        XCTAssertEqual(expected.map(\.syntax.outcome), [.fits, .conflicts, .fits, .insufficientInformation])
        XCTAssertEqual(expected.map(\.agreement.outcome), [.fits, .fits, .conflicts, .insufficientInformation])
        XCTAssertEqual(expected[0].syntax.clause.orderAlternatives.map(\.outcome), [.fits, .conflicts])
        XCTAssertEqual(expected[1].syntax.clause.orderAlternatives.map(\.outcome), [.conflicts])
        let orderFinding = try XCTUnwrap(expected[1].syntax.clause.orderAlternatives.first?.findings.first)
        XCTAssertEqual(orderFinding.path, ["clausePatterns", "1", "orderAlternatives", "0", "constraints", "0"])
        XCTAssertEqual(expected[0].syntax.phrases.map(\.phraseID), ["subject-phrase", "nominal"])
        XCTAssertEqual(expected[1].patternAgreementConstructionID, "plural-default")
        XCTAssertEqual(expected[1].clauseAgreementConstructionID, "present")
        XCTAssertEqual(expected[1].agreement.source, .argument("subject-argument"))
        XCTAssertEqual(expected[1].agreement.expected, ["number": "sg"])
        XCTAssertEqual(expected.map(\.hasAgreementDiscrepancy), [false, true, false, false])
        XCTAssertEqual(forward.clauses[0].arguments[1].realization, .unexpressed)
        XCTAssertNil(incomplete.wordOrder)
        XCTAssertNil(incomplete.constructionSelections.first?.assignment.form)

        let unregistered = try fixture.reading(complete: false, patternID: "reverse")
        let description = try XCTUnwrap(entries[0].description)
        XCTAssertThrowsError(try description.checkSavedConstructions(in: unregistered, language: fixture.language))

        try Schema26TestDocument.withDirectory { directory in
            try entries.enumerated().forEach { index, entry in
                let saved = directory.appendingPathComponent("interpretations-\(index).json")
                let bytes = try Schema26TestDocument.save([entry], at: saved, version: 28)
                let reopened = try XCTUnwrap(LanguageConfiguration.load(from: saved).entries.first)
                XCTAssertEqual(reopened, entry)
                let loaded = try XCTUnwrap(reopened.description)
                XCTAssertEqual(loaded.readings.count, 2)
                XCTAssertEqual(loaded.wholeFormsByReadingID["she-run"]?.map(\.grammaticalWordID), ["predicate"])
                let actual = try loaded.clauseReadings.map { try fixture.check($0, in: reopened) }
                XCTAssertEqual(actual, index == 0 ? expected : Array(expected.reversed()))
                XCTAssertEqual(try Schema26TestDocument.save([reopened], at: saved, version: 28), bytes)

                let file = try Schema26TestDocument.object(from: bytes)
                let data = try XCTUnwrap(file["data"] as? Schema26TestDocument.Object)
                let stored = try XCTUnwrap(data["description"] as? Schema26TestDocument.Object)
                let declarations = try XCTUnwrap(stored["clauses"] as? Schema26TestDocument.Object)
                XCTAssertEqual((declarations["phrasePatterns"] as? [Schema26TestDocument.Object])?.count, 2)
                XCTAssertEqual((declarations["clausePatterns"] as? [Schema26TestDocument.Object])?.count, 2)
                let selections = try XCTUnwrap(stored["clauseReadings"] as? [Schema26TestDocument.Object]).map {
                    try XCTUnwrap(($0["constructionSelections"] as? [Schema26TestDocument.Object])?.first?["patternID"] as? String)
                }
                XCTAssertEqual(selections, actual.map(\.selection.patternID))
            }
        }
    }

    func testLegacyConstructorReferencesStillBuildSelectionFreeReadings() throws {
        let makeStructure = ClauseStructure.init(words:relationIDs:roleIDs:constructions:)
        let makeReading = ClauseReading.init(grammarReading:clauses:phrases:events:participants:wordOrder:)
        let makeDescription = LanguageDescription.init(language:words:clauses:readings:clauseReadings:writing:)
        let fixture = try SavedConstructionFixture()
        let original = try fixture.reading()
        let originalStructure = try fixture.structure()
        let clauses = try makeStructure(
            fixture.words, originalStructure.relationIDs, originalStructure.roleIDs, originalStructure.constructions
        )
        let reading = makeReading(original.grammarReading, original.clauses, original.phrases, [], [], original.wordOrder)
        let description = try makeDescription(fixture.language, nil, clauses, [reading.grammarReading], [reading], nil)

        XCTAssertTrue(clauses.phrasePatterns.isEmpty)
        XCTAssertTrue(clauses.clausePatterns.isEmpty)
        XCTAssertTrue(reading.constructionSelections.isEmpty)
        XCTAssertTrue(try description.checkSavedConstructions(in: reading, language: fixture.language).isEmpty)
        let check = clauses.checkConstruction(_:assignment:phrasePatterns:in:)
        let result = try check(originalStructure.clausePatterns[0], original.constructionSelections[0].assignment,
                               originalStructure.phrasePatterns, reading)
        XCTAssertEqual(result.outcome, .fits)
        let agreement = clauses.checkAgreement(in:clauseID:)
        XCTAssertEqual(try agreement(reading, "clause").outcome, .fits)
    }

    func testOneInterpretationRetainsSelectionsForTwoClauses() throws {
        let fixture = try SavedConstructionFixture()
        let base = try fixture.reading()
        let original = try XCTUnwrap(base.clauses.first)
        let selection = try XCTUnwrap(base.constructionSelections.first)
        let second = ClauseReading.Clause(id: "second", predicateWordID: original.predicateWordID,
                                         constructionID: original.constructionID, arguments: original.arguments, argumentsComplete: true)
        let selected = ClauseReading.ConstructionSelection(patternID: "reverse", assignment: .init(
            clauseID: second.id, form: selection.assignment.form, slots: selection.assignment.slots,
            phraseAssignments: selection.assignment.phraseAssignments
        ))
        let reading = ClauseReading.withConstructionSelections(
            grammarReading: base.grammarReading, clauses: [original, second], phrases: base.phrases, wordOrder: base.wordOrder,
            constructionSelections: [selected, selection]
        )
        let entry = try fixture.entry(clauses: fixture.structure(), interpretations: [reading])
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("two-clauses.json")
            _ = try Schema26TestDocument.save([entry], at: url, version: 28)
            let reopened = try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first)
            let description = try XCTUnwrap(reopened.description)
            let loaded = try XCTUnwrap(description.clauseReadings.first)
            let checked = try description.checkSavedConstructions(in: loaded, language: reopened.language)
            XCTAssertEqual(checked.map(\.selection.assignment.clauseID), ["second", "clause"])
            XCTAssertEqual(checked.map(\.syntax.outcome), [.conflicts, .fits])
            XCTAssertEqual(checked.map(\.agreement.outcome), [.fits, .fits])
        }
    }

    func testSamePatternAndOccurrenceIDsRemainLocalToEachVariety() throws {
        let first = try SavedConstructionFixture(id: "first-variety")
        let second = try SavedConstructionFixture(id: "second-variety")
        let firstReading = try first.reading()
        let secondReading = try second.reading()
        let firstEntry = try first.entry(clauses: first.structure(), interpretations: [firstReading])
        let secondEntry = try second.entry(
            clauses: second.structure(forwardAgreement: "plural-default"), interpretations: [secondReading]
        )

        XCTAssertEqual(firstReading.grammarReading.id, secondReading.grammarReading.id)
        XCTAssertEqual(firstReading.clauses, secondReading.clauses)
        XCTAssertEqual(firstReading.constructionSelections, secondReading.constructionSelections)
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("varieties.json")
            _ = try Schema26TestDocument.save([firstEntry, secondEntry], at: url, version: 28)
            let reopened = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(reopened.entries, [firstEntry, secondEntry])
            XCTAssertFalse(try first.check(firstReading, in: reopened.entries[0]).hasAgreementDiscrepancy)
            XCTAssertTrue(try second.check(secondReading, in: reopened.entries[1]).hasAgreementDiscrepancy)
            let secondDescription = try XCTUnwrap(reopened.entries[1].description)
            XCTAssertThrowsError(try secondDescription.checkSavedConstructions(in: firstReading, language: second.language))
        }
    }
}

struct SavedConstructionFixture {
    let language: Language
    let words: WordStructure

    init(id: String = "english-pattern-storage", morphology: Bool = false) throws {
        language = try Self.makeLanguage(id: id, formIDs: ["she", "run", "runs"])
        let grammar = try Grammar(languageID: id, categories: ["number": ["sg", "pl"]], morphemes: [.init(id: "token")])
        let pronoun = WordForm(id: "she", features: ["number": .init(value: .specified("sg"))], phonologicalFormIDs: ["she"])
        let subject: WordEntry = morphology
            ? .withParadigm(id: "she", senses: [], forms: [pronoun],
                            cells: [.init(id: "sg", values: ["number": "sg"], formIDs: ["she"])])
            : .init(id: "she", senses: [], forms: [pronoun])
        words = try WordStructure(grammar: grammar, entries: [subject, .init(id: "run", senses: [], forms: [
            .init(id: "run", features: ["number": .init(value: .specified("pl"))], phonologicalFormIDs: ["run"]),
            .init(id: "runs", features: ["number": .init(value: .specified("sg"))], phonologicalFormIDs: ["runs"])
        ])])
    }

    static func makeLanguage(id: String, formIDs: [String]) throws -> Language {
        // One opaque segment per word exercises the supplied coverage without modeling its phonetics.
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let vowel = Phoneme(id: "token", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                            quantity: .unmarked)
        let phonology = try Phonology(phonemes: [vowel.id: vowel])
        let forms = try formIDs.map {
            try PhonologicalForm(id: $0, syllables: [.init(nucleus: [vowel.id], stress: .unannotated)])
        }
        return try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: phonology)
    }

    func check(_ reading: ClauseReading, in entry: LanguageConfiguration.Entry) throws -> ClauseStructure.SelectedConstructionCheck {
        let description = try XCTUnwrap(entry.description)
        let checks = try description.checkSavedConstructions(in: reading, language: entry.language)
        XCTAssertEqual(checks.count, 1)
        return try XCTUnwrap(checks.first)
    }

    func entry(clauses: ClauseStructure, interpretations: [ClauseReading]) throws -> LanguageConfiguration.Entry {
        var seen: Set<String> = []
        let readings = interpretations.map(\.grammarReading).filter { seen.insert($0.id).inserted }
        let covered = readings.filter { reading in !reading.morphemes.contains { $0.grammaticalWordID == "predicate" } }
        let claims: [String: [WordStructure.WholeFormCoverage]] = Dictionary(uniqueKeysWithValues: covered.map { reading in
            (reading.id, [.init(grammaticalWordID: "predicate", spokenPositions: [.init(readingID: reading.id, wordIndex: 1)])])
        })
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses, readings: readings, clauseReadings: interpretations, wholeFormsByReadingID: claims
        )
        return try LanguageConfiguration.Entry(language: language, description: description, familyName: "pattern-family")
    }

    func reading(
        predicate: String = "runs", mixed: Bool = false, complete: Bool = true, patternID: String? = "forward"
    ) throws -> ClauseReading {
        let id = "she-\(predicate)"
        let phrase = try PhonologicalPhrase(id: id, forms: ["she", predicate], boundaries: [.word])
        let words: [PreparedGrammaticalReading.Word] = [
            .withLexicalReference(id: "subject", reference: .init(entryID: "she", formID: "she")),
            .withLexicalReference(id: "predicate", reference: .init(entryID: "run", formID: predicate))
        ]
        let morphemes: [PreparedGrammaticalReading.MorphemeOccurrence] = words.prefix(mixed ? 1 : 2).enumerated().map { index, word in
            .init(id: "\(word.id)-material", morphemeID: "token", grammaticalWordID: word.id,
                  spans: [.init(wordIndex: index, segments: 0..<1)])
        }
        let prepared = PreparedGrammaticalReading(id: id, languageID: language.id, phrase: phrase, words: words, morphemes: morphemes)
        var arguments: [ClauseReading.Argument] = [
            .init(id: "subject-argument", relationID: "subject", realization: .overt(.phrase("subject-phrase")),
                  features: ["number": .specified("sg")])
        ]
        // A synthetic unexpressed argument exercises the distinct stored realization.
        if complete { arguments.append(.init(id: "object-argument", relationID: "object", realization: .unexpressed)) }
        let clause = ClauseReading.Clause(id: "clause", predicateWordID: "predicate", constructionID: "present",
                                          arguments: arguments, argumentsComplete: complete)
        let phrases: [ClauseReading.Phrase] = [
            .init(id: "subject-phrase", members: [.phrase("nominal")], headWordID: "subject"),
            .init(id: "nominal", members: [.word("subject")], headWordID: "subject")
        ]
        let order = complete ? ["subject", "predicate"] : nil
        guard let patternID else {
            return ClauseReading(grammarReading: prepared, clauses: [clause], phrases: phrases, wordOrder: order)
        }
        var slots: [ClauseStructure.SlotAssignment] = [
            .init(slotID: "subject", occurrences: [.argument("subject-argument")]),
            .init(slotID: "predicate", occurrences: [.member(.word("predicate"))])
        ]
        if complete { slots.append(.init(slotID: "implicit-object", occurrences: [.argument("object-argument")])) }
        let assignment = ClauseStructure.ConstructionAssignment(
            clauseID: clause.id, form: complete ? .declarative : nil, slots: slots, phraseAssignments: [
                .init(phraseID: "subject-phrase", patternID: "expanded", slots: [
                    .init(slotID: "core", occurrences: [.member(.phrase("nominal"))])
                ]),
                .init(phraseID: "nominal", patternID: "nominal", slots: [
                    .init(slotID: "head", occurrences: [.member(.word("subject"))])
                ])
            ]
        )
        return .withConstructionSelections(grammarReading: prepared, clauses: [clause], phrases: phrases, wordOrder: order,
                                           constructionSelections: [.init(patternID: patternID, assignment: assignment)])
    }

    func structure(forwardAgreement: String = "present", withPatterns: Bool = true) throws -> ClauseStructure {
        let relations: Set<String> = ["subject", "object"]
        let agreement: [ClauseStructure.Construction] = [
            .init(id: "present", agreement: .init(categories: ["number"], controllers: [.init(relationID: "subject")])),
            .init(id: "plural-default", agreement: .init(categories: ["number"], controllers: [], defaultValues: ["number": "pl"]))
        ]
        if !withPatterns {
            return try ClauseStructure(words: words, relationIDs: relations, roleIDs: [], constructions: agreement)
        }
        let phrasePatterns: [ClauseStructure.PhrasePattern] = [
            .init(id: "expanded", slots: [.init(id: "core", allowedFillers: [.phrase("nominal")])]),
            .init(id: "nominal", slots: [.init(id: "head", allowedFillers: [.lexicalEntry("she"), .word])])
        ]
        let slots: [ClauseStructure.Slot] = [
            .init(id: "subject", allowedFillers: [.phrase("expanded")], relationID: "subject"),
            .init(id: "predicate", allowedFillers: [.lexicalEntry("run")], cardinality: .init(minimum: 1)),
            .init(id: "implicit-object", allowedFillers: [], cardinality: .init(minimum: 0, maximum: 1),
                  expression: .unexpressed, relationID: "object")
        ]
        let subjectFirst = ClauseStructure.OrderAlternative(id: "subject-first", constraints: [
            .init(earlierSlotID: "subject", laterSlotID: "predicate")
        ])
        let predicateFirst = ClauseStructure.OrderAlternative(id: "predicate-first", constraints: [
            .init(earlierSlotID: "predicate", laterSlotID: "subject")
        ])
        let clausePatterns: [ClauseStructure.ClausePattern] = [
            .init(id: "forward", form: .declarative, agreementConstructionID: forwardAgreement,
                  slots: slots, orderAlternatives: [subjectFirst, predicateFirst]),
            .init(id: "reverse", form: .declarative, agreementConstructionID: "plural-default",
                  slots: slots, orderAlternatives: [predicateFirst])
        ]
        return try ClauseStructure.withPatterns(words: words, relationIDs: relations, roleIDs: [], constructions: agreement,
                                                 phrasePatterns: phrasePatterns, clausePatterns: clausePatterns)
    }
}

private struct SavedHindiConstructionFixture {
    struct Example {
        let forms: [String]
        let id: String
        let object: [String: PreparedGrammaticalReading.Feature.Value]
        let predicate: [String: String]
        let source: ClauseStructure.AgreementCheck.Source?
        let subject: [String: PreparedGrammaticalReading.Feature.Value]
    }

    let entry: LanguageConfiguration.Entry
    private let expected: [ClauseStructure.AgreementCheck]

    init() throws {
        let examples = Self.examples
        let ids = Set(examples.flatMap(\.forms)).sorted()
        let language = try SavedConstructionFixture.makeLanguage(id: "hi", formIDs: ids)
        let grammar = try Grammar(languageID: language.id, categories: [
            "case": ["ergative", "nominative", "accusative"], "number": ["singular"], "gender": ["feminine", "masculine"]
        ], morphemes: [.init(id: "token")])
        let words = try WordStructure(grammar: grammar, entries: [])
        let constructors: [ClauseStructure.Construction] = [
            .init(id: "hindi", agreement: .init(categories: ["number", "gender"], controllers: [
                .init(relationID: "subject", when: ["case": "nominative"]),
                .init(relationID: "object", when: ["case": "nominative"])
            ], defaultValues: ["number": "singular", "gender": "masculine"])),
            .init(id: "without-agreement")
        ]
        let pattern = ClauseStructure.ClausePattern(id: "illustrative-sov", agreementConstructionID: "without-agreement", slots: [
            .init(id: "s", allowedFillers: [.word], relationID: "subject"),
            .init(id: "o", allowedFillers: [.word], relationID: "object"),
            .init(id: "v", allowedFillers: [.word])
        ], orderAlternatives: [.init(id: "sov", constraints: [
            .init(earlierSlotID: "s", laterSlotID: "o"), .init(earlierSlotID: "o", laterSlotID: "v")
        ])])
        let clauses = try ClauseStructure.withPatterns(words: words, relationIDs: ["subject", "object"], roleIDs: [],
                                                      constructions: constructors, clausePatterns: [pattern])
        let readings = try examples.map { try Self.reading($0, languageID: language.id, patternID: pattern.id) }
        let description = try LanguageDescription(language: language, clauses: clauses, readings: readings.map(\.grammarReading),
                                                  clauseReadings: readings)
        entry = try LanguageConfiguration.Entry(language: language, description: description)
        expected = examples.map { example in
            if let source = example.source { return .init(outcome: .fits, source: source, expected: example.predicate) }
            return .init(outcome: .insufficientInformation)
        }
    }

    func verify(_ description: LanguageDescription, language: Language) throws {
        let clauses = try XCTUnwrap(description.clauses)
        XCTAssertEqual(description.clauseReadings.count, expected.count)
        try zip(description.clauseReadings, expected).forEach { reading, expected in
            let checks = try description.checkSavedConstructions(in: reading, language: language)
            let check = try XCTUnwrap(checks.first)
            XCTAssertEqual(check.syntax.outcome, .fits, reading.grammarReading.id)
            XCTAssertEqual(check.agreement, expected, reading.grammarReading.id)
            XCTAssertEqual(try clauses.checkAgreement(in: reading, clauseID: "clause"), expected, reading.grammarReading.id)
            XCTAssertEqual(check.clauseAgreementConstructionID, "hindi")
            XCTAssertEqual(check.patternAgreementConstructionID, "without-agreement")
            XCTAssertTrue(check.hasAgreementDiscrepancy)
        }
    }
}

private extension SavedHindiConstructionFixture {
    static var examples: [Example] {
        // Reuse the Bhatt (43a–c) analyses already exercised by ClauseAgreementTests.
        [
            .init(forms: ["sita", "ram-ko", "pit-ti", "hai"], id: "43a",
                  object: ["case": .specified("accusative")], predicate: ["number": "singular", "gender": "feminine"],
                  source: .argument("subject-argument"),
                  subject: ["case": .specified("nominative"), "number": .specified("singular"), "gender": .specified("feminine")]),
            .init(forms: ["ram-ne", "chiriya", "dekh-i"], id: "43b",
                  object: ["case": .specified("nominative"), "number": .specified("singular"), "gender": .specified("feminine")],
                  predicate: ["number": "singular", "gender": "feminine"], source: .argument("object-argument"),
                  subject: ["case": .specified("ergative")]),
            .init(forms: ["sita-ne", "radha-ko", "pit-a"], id: "43c",
                  object: ["case": .specified("accusative")], predicate: ["number": "singular", "gender": "masculine"],
                  source: .defaultValues, subject: ["case": .specified("ergative")]),
            .init(forms: ["ram-ne", "chiriya", "dekh-i"], id: "unresolved-43b",
                  object: ["case": .specified("nominative"), "number": .specified("singular"), "gender": .specified("feminine")],
                  predicate: ["number": "singular", "gender": "feminine"], source: nil, subject: ["case": .unknown])
        ]
    }

    static func reading(_ example: Example, languageID: String, patternID: String) throws -> ClauseReading {
        let phrase = try PhonologicalPhrase(id: example.id, forms: example.forms,
                                            boundaries: Array(repeating: .word, count: example.forms.count - 1))
        let words: [PreparedGrammaticalReading.Word] = [
            .init(id: "subject"), .init(id: "object"),
            .withFeatures(id: "predicate", features: example.predicate.mapValues { .init(value: .specified($0)) })
        ] + (example.forms.count == 4 ? [.init(id: "auxiliary")] : [])
        let material: [PreparedGrammaticalReading.MorphemeOccurrence] = words.enumerated().map { index, word in
            .init(id: "\(word.id)-material", morphemeID: "token", grammaticalWordID: word.id,
                  spans: [.init(wordIndex: index, segments: 0..<1)])
        }
        let reading = PreparedGrammaticalReading(id: example.id, languageID: languageID, phrase: phrase, words: words, morphemes: material)
        let clause = ClauseReading.Clause(id: "clause", predicateWordID: "predicate", constructionID: "hindi", arguments: [
            .init(id: "object-argument", relationID: "object", realization: .overt(.word("object")), features: example.object),
            .init(id: "subject-argument", relationID: "subject", realization: .overt(.word("subject")), features: example.subject)
        ], argumentsComplete: true)
        let assignment = ClauseStructure.ConstructionAssignment(clauseID: clause.id, slots: [
            .init(slotID: "s", occurrences: [.argument("subject-argument")]),
            .init(slotID: "o", occurrences: [.argument("object-argument")]),
            .init(slotID: "v", occurrences: [.member(.word("predicate"))])
        ])
        return .withConstructionSelections(grammarReading: reading, clauses: [clause], wordOrder: words.map(\.id),
                                           constructionSelections: [.init(patternID: patternID, assignment: assignment)])
    }
}
