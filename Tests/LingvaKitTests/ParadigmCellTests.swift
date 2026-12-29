import LingvaKit
import XCTest

final class ParadigmCellTests: XCTestCase {
    func testAgreementUsesOnlyExplicitlySelectedCellsAndRejectsOpposingArgumentClaims() throws {
        let sheep = sheepEntry()
        let verb = WordEntry.withParadigm(id: "run", senses: [], forms: [], cells: [
            .init(id: "plural", values: ["number": "pl"])
        ])
        let words = try structure(entries: [sheep, verb])
        let clauses = try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: [], constructions: [
            .init(id: "agree", agreement: .init(categories: ["number"], controllers: [.init(relationID: "subject")]))
        ])
        func clause(subject: Reference, asserted: [String: Feature.Value] = [:]) throws -> ClauseReading {
            let sentence = try reading([
                .withLexicalReference(id: "subject", reference: subject),
                .withLexicalReference(id: "predicate", reference: .selectingCell(entryID: "run", cellID: "plural"))
            ])
            let argument = ClauseReading.Argument(id: "subject", relationID: "subject",
                                                  realization: .overt(.word("subject")), features: asserted)
            return ClauseReading(grammarReading: sentence, clauses: [
                .init(id: "clause", predicateWordID: "predicate", constructionID: "agree", arguments: [argument], argumentsComplete: true)
            ])
        }

        let plural = Reference.selectingCell(entryID: "sheep", cellID: "plural", formID: "base")
        let matched = try clauses.checkAgreement(in: clause(subject: plural), clauseID: "clause")
        XCTAssertEqual(matched, .init(outcome: .fits, source: .argument("subject"), expected: ["number": "pl"]))
        let bare = try clauses.checkAgreement(in: clause(subject: .init(entryID: "sheep", formID: "base")), clauseID: "clause")
        XCTAssertEqual(bare.outcome, .insufficientInformation)
        let contrary = try clause(subject: plural, asserted: ["number": .specified("sg")])
        assertInvalid(["clauses", "0", "arguments", "0", "features", "number"]) {
            try clauses.checkAgreement(in: contrary, clauseID: "clause")
        }
    }

    func testAmbiguityAndSingleCandidateDoNotSelectOrSupplyValues() throws {
        let sheep = sheepEntry()
        let partial = WordEntry.withParadigm(id: "partial", senses: [], forms: [.init(id: "base")], cells: [
            .init(id: "plural", values: ["number": "pl"], formIDs: ["base"])
        ])
        let words = try structure(entries: [sheep, partial])
        let cases: [(String, Feature?, [String], Feature.Value?)] = [
            ("sheep", nil, ["singular", "plural"], nil),
            ("sheep", .init(value: .unknown), ["singular", "plural"], .unknown),
            ("sheep", .init(value: .specified("pl")), ["plural"], .specified("pl")),
            ("partial", nil, ["plural"], nil),
            ("partial", .init(value: .specified("sg")), [], .specified("sg"))
        ]
        try cases.forEach { entry, feature, candidates, value in
            let sample = try reading(.init(entryID: entry, formID: "base"), features: feature.map { ["number": $0] } ?? [:])
            let report = try words.inspectParadigm(on: "word", in: sample)
            XCTAssertEqual(report.candidates.map(\.id), candidates)
            XCTAssertNil(report.selectedCell)
            XCTAssertEqual(report.evidence["number"]?.value, value)
            XCTAssertEqual(report.evidence["number"]?.occurrence.feature, feature)
            XCTAssertNil(report.evidence["number"]?.cell)
        }
    }

    func testCellCannotSupplyMissingAuthoredExpressionForExactBundle() throws {
        let stem = Grammar.Morpheme.withLicensedBundles(id: "stem", licensedBundles: [["number": "pl", "case": "nom"]])
        let form = WordForm(id: "form", features: [
            "number": .init(value: .specified("pl"), realization: .morpheme("stored-stem")),
            "case": .init(value: .unknown)
        ], morphemes: [.init(id: "stored-stem", morphemeID: "stem")])
        let entry = WordEntry.withParadigm(id: "noun", senses: [], forms: [form], cells: [
            .init(id: "nominative", values: ["case": "nom", "animacy": "animate"], formIDs: ["form"])
        ])
        let words = try structure(entries: [entry], categories: ["number": ["pl"], "case": ["nom"], "animacy": ["animate"]],
                                  morphemes: [stem])
        let reference = Reference.selectingCell(entryID: "noun", cellID: "nominative", formID: "form")
        let number = Feature(value: .specified("pl"), realization: .morpheme("word-0"))
        let complete = try reading(reference, features: [
            "number": number, "case": .init(value: .specified("nom"), realization: .morpheme("word-0")),
            "animacy": .init(value: .unknown)
        ])
        let evidence = try words.inspectParadigm(on: "word", in: complete).evidence
        XCTAssertEqual(evidence["case"]?.form?.feature?.value, .unknown)
        XCTAssertEqual(evidence["case"]?.occurrence.feature?.realization, .morpheme("word-0"))
        XCTAssertEqual(evidence["case"]?.cell?.value, "nom")
        XCTAssertEqual(evidence["animacy"]?.value, .specified("animate"))
        XCTAssertEqual(evidence["animacy"]?.occurrence.feature?.value, .unknown)
        let absent = try reading(reference, features: ["number": number])
        assertInvalid(["words", "0", "features", "case", "value"]) { try words.validate(absent) }
        let unexpressed = try reading(reference, features: ["number": number, "case": .init(value: .specified("nom"))])
        assertInvalid(["words", "0", "features", "case", "realization"]) { try words.validate(unexpressed) }
    }

    func testCellsAndFormsCoverIrregularSharedAndVariantUses() throws {
        let mouse = WordEntry.withParadigm(id: "mouse", senses: [], forms: [.init(id: "mouse"), .init(id: "mice")], cells: [
            .init(id: "singular", values: ["number": "sg"], formIDs: ["mouse"]),
            .init(id: "plural", values: ["number": "pl"], formIDs: ["mice"])
        ])
        let went = WordForm(id: "went", phonologicalFormIDs: ["spoken"])
        let go = WordEntry.withParadigm(id: "go", senses: [], forms: [.init(id: "go"), went], cells: [
            .init(id: "past", values: ["tense": "past"], formIDs: ["went"])
        ])
        let learn = WordEntry.withParadigm(id: "learn", senses: [], forms: [.init(id: "learned"), .init(id: "learnt")], cells: [
            .init(id: "past", values: ["tense": "past"], formIDs: ["learned", "learnt"])
        ])
        let read = WordEntry.withParadigm(id: "read", senses: [], forms: [.init(id: "read-red")], cells: [
            .init(id: "past", values: ["verb-form": "past"], formIDs: ["read-red"]),
            .init(id: "participle", values: ["verb-form": "participle"], formIDs: ["read-red"])
        ])
        let separateRead = WordEntry.withParadigm(id: "read-separate", senses: [], forms: [
            .init(id: "past-red", phonologicalFormIDs: ["spoken"]),
            .init(id: "participle-red", phonologicalFormIDs: ["spoken"])
        ], cells: [
            .init(id: "past", values: ["verb-form": "past"], formIDs: ["past-red"]),
            .init(id: "participle", values: ["verb-form": "participle"], formIDs: ["participle-red"])
        ])
        let words = try structure(entries: [mouse, go, learn, read, separateRead], categories: [
            "number": ["sg", "pl"], "tense": ["past"], "verb-form": ["past", "participle"]
        ])
        let profiles = [
            ("mouse", "singular", "mouse", "number", "sg"), ("mouse", "plural", "mice", "number", "pl"),
            ("go", "past", "went", "tense", "past"), ("learn", "past", "learned", "tense", "past"),
            ("learn", "past", "learnt", "tense", "past"), ("read", "past", "read-red", "verb-form", "past"),
            ("read", "participle", "read-red", "verb-form", "participle"),
            ("read-separate", "participle", "participle-red", "verb-form", "participle")
        ]
        try profiles.forEach { entry, cell, form, category, value in
            let sample = try reading(.selectingCell(entryID: entry, cellID: cell, formID: form))
            let report = try words.inspectParadigm(on: "word", in: sample)
            XCTAssertEqual(report.selectedCell?.id, cell)
            XCTAssertEqual(report.formID, form)
            XCTAssertEqual(report.evidence[category]?.value, .specified(value))
            XCTAssertNil(report.evidence[category]?.occurrence.feature)
        }
        let variant = try words.inspectParadigm(on: "word", in: reading(.selectingCell(entryID: "learn", cellID: "past")))
        XCTAssertNil(variant.formID)
        XCTAssertEqual(variant.selectedCell?.formIDs, ["learned", "learnt"])
        XCTAssertNil(went.morphemes)
        XCTAssertTrue(went.features.isEmpty)
        let bareRead = try words.inspectParadigm(on: "word", in: reading(.init(entryID: "read", formID: "read-red")))
        XCTAssertEqual(bareRead.candidates.map(\.id), ["past", "participle"])

        let contradictory = try reading(.selectingCell(entryID: "mouse", cellID: "plural", formID: "mice"),
                                        features: ["number": .init(value: .specified("sg"))])
        assertInvalid(["words", "0", "features", "number", "value"]) { try words.validate(contradictory) }
    }

    func testConstructionRejectsMalformedCellsAndUnusedLinks() {
        let forms: [WordForm] = [
            .init(id: "base"), .init(id: "singular", features: ["number": .init(value: .specified("sg"))]),
            .init(id: "inapplicable", features: ["number": .init(value: .inapplicable)])
        ]
        let valid = Cell(id: "valid", values: ["number": "pl"], formIDs: ["base"])
        let cases: [([Cell], [String])] = [
            ([.init(id: "", values: ["number": "pl"])], ["0", "id"]),
            ([valid, .init(id: valid.id, values: ["number": "sg"])], ["1", "id"]),
            ([.init(id: "empty", values: [:])], ["0", "values"]),
            ([valid, .init(id: "duplicate", values: ["number": "pl"])], ["1", "values"]),
            ([.init(id: "unknown", values: ["ghost": "pl"])], ["0", "values", "ghost"]),
            ([.init(id: "bad-value", values: ["number": "trial"])], ["0", "values", "number"]),
            ([.init(id: "foreign", values: ["number": "pl"], formIDs: ["foreign"])], ["0", "formIDs", "0"]),
            ([.init(id: "duplicate", values: ["number": "pl"], formIDs: ["base", "base"])], ["0", "formIDs", "1"]),
            ([.init(id: "contradictory", values: ["number": "pl"], formIDs: ["singular"])], ["0", "formIDs", "0"]),
            ([.init(id: "inapplicable", values: ["number": "pl"], formIDs: ["inapplicable"])], ["0", "formIDs", "0"]),
            ([.init(id: "blocked", values: ["number": "pl"], formIDs: ["base"], availability: .unavailable)], ["0", "formIDs"])
        ]
        cases.forEach { cells, path in
            let entry = WordEntry.withParadigm(id: "noun", senses: [], forms: forms, cells: cells)
            let other = WordEntry(id: "other", senses: [], forms: [.init(id: "foreign")])
            assertInvalid(["entries", "0", "paradigm"] + path) { try structure(entries: [entry, other]) }
        }
    }

    func testConstructionRequiresJointCompletionWithPartlySpecifiedForm() throws {
        let stem = Grammar.Morpheme.withLicensedBundles(
            id: "stem", licensedBundles: [["number": "sg"], ["case": "nom"], ["tense": "past"]]
        )
        let form = WordForm(id: "form", features: ["number": .init(value: .specified("sg"), realization: .morpheme("first"))],
                            morphemes: ["first", "second", "third"].map { .init(id: $0, morphemeID: "stem") })
        let categories: [String: Set<String>] = ["number": ["sg"], "case": ["nom"], "tense": ["past", "present"]]
        func entry(_ tense: String) -> WordEntry {
            .withParadigm(id: "entry", senses: [], forms: [form], cells: [
                .init(id: "tense", values: ["tense": tense], formIDs: ["form"])
            ])
        }
        _ = try structure(entries: [entry("past")], categories: categories, morphemes: [stem])
        assertInvalid(["entries", "0", "paradigm", "0", "formIDs", "0"]) {
            try structure(entries: [entry("present")], categories: categories, morphemes: [stem])
        }
    }

    func testDistinctSourcesRemainAuthoredAndNamedChecksUseTheSelectedValue() throws {
        let form = WordForm(id: "base", features: ["number": .init(value: .specified("pl"), realization: .zero)])
        let entry = WordEntry.withParadigm(id: "noun", senses: [], forms: [form], cells: [
            .init(id: "plural", values: ["number": "pl"], formIDs: ["base"])
        ])
        let words = try structure(entries: [entry], featureRules: [.init(id: "plural", require: "number", allowedValues: ["pl"])])
        let sample = try reading(.selectingCell(entryID: "noun", cellID: "plural", formID: "base"),
                                 features: ["number": .init(value: .unknown)])
        let rule = try XCTUnwrap(words.featureRules["plural"])
        let result = try words.checkFeatures(rule, on: "word", in: sample)
        XCTAssertEqual(result.outcome, .fits)
        let evidence = result.requirement.evidence
        XCTAssertEqual(evidence.cell, .init(value: "pl", path: ["entries", "0", "paradigm", "0", "values", "number"]))
        XCTAssertEqual(evidence.form?.feature, .init(value: .specified("pl"), realization: .zero))
        XCTAssertEqual(evidence.form?.path, ["entries", "0", "forms", "0", "features", "number"])
        XCTAssertEqual(evidence.occurrence.feature?.value, .unknown)
        XCTAssertEqual(evidence.occurrence.path, ["words", "0", "features", "number"])

        let sheep = try structure(entries: [sheepEntry()], featureRules: [.init(id: "number", require: "number")])
        let explicit = try reading(.selectingCell(entryID: "sheep", cellID: "plural", formID: "base"))
        let number = try XCTUnwrap(sheep.featureRules["number"])
        let fromCell = try sheep.checkFeatures(number, on: "word", in: explicit).requirement.evidence
        XCTAssertEqual(fromCell.value, .specified("pl"))
        XCTAssertNil(fromCell.occurrence.feature)
        XCTAssertNil(fromCell.form?.feature)
    }

    func testInspectionAndSelectionCheckJointCellFormAndOccurrenceEvidence() throws {
        let stem = Grammar.Morpheme.withLicensedBundles(
            id: "stem", licensedBundles: [[:], ["number": "pl", "case": "nom"], ["number": "pl", "animacy": "animate"]]
        )
        let form = WordForm(id: "form", features: ["number": .init(value: .specified("pl"), realization: .morpheme("stored"))],
                            morphemes: [.init(id: "stored", morphemeID: "stem")])
        let entry = WordEntry.withParadigm(id: "noun", senses: [], forms: [form], cells: [
            .init(id: "accusative", values: ["case": "acc"], formIDs: ["form"]),
            .init(id: "nominative", values: ["case": "nom"], formIDs: ["form"])
        ])
        let words = try structure(entries: [entry], categories: ["number": ["pl"], "case": ["nom", "acc"], "animacy": ["animate"]],
                                  morphemes: [stem])
        let context = ["animacy": Feature(value: .inapplicable)]
        let bare = try reading(.init(entryID: "noun", formID: "form"), features: context)
        XCTAssertEqual(try words.inspectParadigm(on: "word", in: bare).candidates.map(\.id), ["nominative"])
        let impossible = try reading(.selectingCell(entryID: "noun", cellID: "accusative", formID: "form"), features: context)
        assertInvalid(["words", "0", "lexicalReference", "cellID"]) { try words.validate(impossible) }
        let possible = try reading(.selectingCell(entryID: "noun", cellID: "nominative", formID: "form"), features: context)
        try words.validate(possible)
    }

    func testLegacyInitializerAndFactoryReferencesRemainCallable() {
        let makeEntry = WordEntry.init
        let makeReference = Reference.init
        let makeWord = PreparedGrammaticalReading.Word.withLexicalReference
        let makeEvidence = WordStructure.FeatureEvidence.init
        let entry = makeEntry("entry", [], [])
        let word = makeWord("word", makeReference(entry.id, nil, nil), [:])
        let evidence = makeEvidence(.init(wordID: word.id, category: "number"), .init(feature: nil, path: []), nil)
        XCTAssertNil(entry.paradigm)
        XCTAssertNil(word.lexicalReference?.cellID)
        XCTAssertNil(evidence.cell)
    }

    func testMissingStatesAndCellIDsRemainEntryLocal() throws {
        let entry = WordEntry.withParadigm(id: "synthetic", senses: [], forms: [], cells: [
            .init(id: "one", values: ["number": "sg"]),
            .init(id: "many", values: ["number": "pl"], availability: .unavailable)
        ])
        let other = WordEntry.withParadigm(id: "other", senses: [], forms: [.init(id: "form")], cells: [
            .init(id: "many", values: ["number": "pl"], formIDs: ["form"])
        ])
        let words = try structure(entries: [entry, other])
        XCTAssertEqual(entry.formState(for: ["number": "sg"]), .unknownForm)
        XCTAssertEqual(entry.formState(for: ["number": "pl"]), .unavailable)
        XCTAssertEqual(entry.formState(for: ["number": "dual"]), .unrecorded)
        XCTAssertEqual(other.formState(for: ["number": "pl"]), .knownForms(["form"]))
        let bare = try words.inspectParadigm(on: "word", in: reading(.init(entryID: "synthetic")))
        XCTAssertEqual(bare.candidates.map(\.id), ["one"])
        let selected = try words.inspectParadigm(on: "word", in: reading(.selectingCell(entryID: "synthetic", cellID: "one")))
        XCTAssertNil(selected.formID)
        XCTAssertEqual(selected.selectedCell?.id, "one")
        XCTAssertEqual(selected.evidence["number"]?.value, .specified("sg"))
        let blocked = try reading(.selectingCell(entryID: "synthetic", cellID: "many"))
        assertInvalid(["words", "0", "lexicalReference", "cellID"]) { try words.validate(blocked) }
        let foreign = try reading(.selectingCell(entryID: "other", cellID: "one"))
        assertInvalid(["words", "0", "lexicalReference", "cellID"]) { try words.validate(foreign) }
        let allowed = try words.inspectParadigm(on: "word", in: reading(.selectingCell(entryID: "other", cellID: "many", formID: "form")))
        XCTAssertEqual(allowed.evidence["number"]?.value, .specified("pl"))
    }

    func testUnlistedFormLinkAndInapplicableOccurrenceAreAuthoredErrors() throws {
        let entry = WordEntry.withParadigm(id: "noun", senses: [], forms: [.init(id: "base"), .init(id: "unlinked")], cells: [
            .init(id: "plural", values: ["number": "pl"], formIDs: ["base"])
        ])
        let words = try structure(entries: [entry])
        let unsupported = try reading(.selectingCell(entryID: "noun", cellID: "plural", formID: "unlinked"))
        assertInvalid(["words", "0", "lexicalReference", "formID"]) { try words.validate(unsupported) }
        let bare = try words.inspectParadigm(on: "word", in: reading(.init(entryID: "noun", formID: "unlinked")))
        XCTAssertTrue(bare.candidates.isEmpty)
        XCTAssertNil(bare.selectedCell)
        XCTAssertEqual(entry.formState(for: ["number": "sg"]), .unrecorded)

        let assertion = try reading(.selectingCell(entryID: "noun", cellID: "plural"),
                                    features: ["number": .init(value: .inapplicable)])
        assertInvalid(["words", "0", "features", "number", "value"]) { try words.validate(assertion) }
        assertInvalid(["wordID"]) { try words.inspectParadigm(on: "foreign", in: reading(.init(entryID: "noun"))) }
    }
}

private extension ParadigmCellTests {
    typealias Cell = WordEntry.ParadigmCell
    typealias Feature = PreparedGrammaticalReading.Feature
    typealias Reference = PreparedGrammaticalReading.Word.LexicalReference

    func assertInvalid<Result>(_ path: [String], file: StaticString = #filePath, line: UInt = #line, _ body: () throws -> Result) {
        XCTAssertThrowsError(try body(), file: file, line: line) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, path, file: file, line: line)
        }
    }

    func reading(_ reference: Reference, features: [String: Feature] = [:]) throws -> PreparedGrammaticalReading {
        try reading([.withLexicalReference(id: "word", reference: reference, features: features)])
    }

    func reading(_ words: [PreparedGrammaticalReading.Word]) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "phrase", forms: words.map { _ in "spoken" }, boundaries: words.dropFirst().map { _ in .word })
        let occurrences = words.enumerated().map { index, word in
            PreparedGrammaticalReading.MorphemeOccurrence(id: "word-\(index)", morphemeID: "stem",
                                                          grammaticalWordID: word.id, spans: [.init(wordIndex: index, segments: 0..<1)])
        }
        return .init(id: "reading", languageID: "fixture", phrase: phrase, words: words, morphemes: occurrences)
    }

    func sheepEntry() -> WordEntry {
        .withParadigm(id: "sheep", senses: [], forms: [.init(id: "base")], cells: [
            .init(id: "singular", values: ["number": "sg"], formIDs: ["base"]),
            .init(id: "plural", values: ["number": "pl"], formIDs: ["base"])
        ])
    }

    func structure(
        entries: [WordEntry], categories: [String: Set<String>] = ["number": ["sg", "pl", "dual"]],
        morphemes: [Grammar.Morpheme] = [.init(id: "stem")], featureRules: [WordStructure.FeatureRule] = []
    ) throws -> WordStructure {
        let grammar = try Grammar(languageID: "fixture", categories: categories, morphemes: morphemes)
        if featureRules.isEmpty { return try WordStructure(grammar: grammar, entries: entries) }
        return try WordStructure.withFeatureRules(grammar: grammar, entries: entries, featureRules: featureRules)
    }
}
