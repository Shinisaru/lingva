import LingvaKit
import XCTest

final class WordStructureTests: XCTestCase {
    func testAdditionalExceptionKeepsTheOrdinaryFormAndStaysScoped() throws {
        let structure = try exceptionStructure([.init(id: "addition", entryID: "entry", formID: "additional",
                                                      patternID: "left-first", effect: .additional)])
        let added = try structure.check(entryID: "entry", formID: "additional", patternID: "left-first")
        XCTAssertEqual(added.outcome, .licensedByException)
        XCTAssertEqual(added.patternOutcome, .conflicts)
        XCTAssertEqual(added.exceptionIDs, ["addition"])

        let ordinary = try structure.check(entryID: "entry", formID: "ordinary", patternID: "left-first")
        XCTAssertEqual(ordinary.outcome, .fits)
        XCTAssertEqual(ordinary.exceptionIDs, [])
        let otherEntry = try structure.check(entryID: "other", formID: "additional", patternID: "left-first")
        XCTAssertEqual(otherEntry.outcome, .conflicts)
        XCTAssertEqual(otherEntry.exceptionIDs, [])
        let otherPattern = try structure.check(entryID: "entry", formID: "additional", patternID: "also-left-first")
        XCTAssertEqual(otherPattern.outcome, .conflicts)
        XCTAssertEqual(otherPattern.exceptionIDs, [])
    }

    func testCatalogPreservesIncompleteBundlesAndRejectsContradictoryLinks() throws {
        let grammar = try Grammar(languageID: "cy", categories: ["gender": ["feminine", "masculine"], "person": ["third"]],
                                  morphemes: [.withLicensedBundles(id: "poss.his", licensedBundles: [
                                      ["gender": "masculine", "person": "third"]
                                  ])])
        func form(_ gender: String) -> WordForm {
            WordForm(id: "ei", features: ["gender": .init(value: .specified(gender), realization: .morpheme("poss"))],
                     morphemes: [.init(id: "poss", morphemeID: "poss.his")])
        }
        _ = try WordStructure(grammar: grammar, entries: [makeEntry("possessive", forms: [form("masculine")])])
        XCTAssertThrowsError(try WordStructure(grammar: grammar, entries: [makeEntry("possessive", forms: [form("feminine")])])) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["entries", "0", "forms", "0", "features", "gender", "value"])
        }
    }

    func testDeclaredEmptyAndNonemptyFormEvidenceCannotContradictEachOther() throws {
        let grammar = try orderingGrammar()
        let stem: [WordForm.Morpheme] = [.init(id: "left-local", morphemeID: "left")]
        let valid = [
            WordForm(id: "unrecorded-morphemes-with-phonology", phonologicalFormIDs: ["surface"]),
            WordForm(id: "unrecorded-morphemes-empty-phonology", phonologicalFormIDs: []),
            WordForm(id: "empty-morphemes-unrecorded-phonology", morphemes: []),
            WordForm(id: "overt-morphemes-unrecorded-phonology", morphemes: stem),
            WordForm(id: "both-explicitly-empty", morphemes: [], phonologicalFormIDs: [])
        ]
        let structure = try WordStructure(grammar: grammar, entries: [makeEntry("entry", forms: valid)])
        XCTAssertEqual(structure.entries[0].forms, valid)

        try [
            WordForm(id: "phonology-with-no-owner", morphemes: [], phonologicalFormIDs: ["surface"]),
            WordForm(id: "overt-morpheme-with-no-phonology", morphemes: stem, phonologicalFormIDs: [])
        ].forEach { invalid in
            XCTAssertThrowsError(try WordStructure(grammar: grammar, entries: [makeEntry("entry", forms: valid + [invalid])])) { error in
                XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["entries", "0", "forms", String(valid.count), "phonologicalFormIDs"])
            }
        }
    }

    func testDiscontinuousStemKeepsOneIdentityAndTwoPositions() throws {
        let grammar = try Grammar(languageID: "ctn", categories: [:], morphemes: ["stem", "kha", "u", "e"].map { .init(id: $0) })
        let form = WordForm(id: "50b", morphemes: [
            .init(id: "stem-local", morphemeID: "stem"), .init(id: "kha-local", morphemeID: "kha"),
            .init(id: "u-local", morphemeID: "u"), .init(id: "e-local", morphemeID: "e")
        ], order: ["stem-local", "kha-local", "u-local", "stem-local", "e-local"], phonologicalFormIDs: ["ya", "kha", "u", "cepte"])
        let structure = try WordStructure(grammar: grammar, entries: [makeEntry("chintang-verb", forms: [form])], patterns: [
            .init(id: "prefix-order", order: .before("kha", "u")),
            .init(id: "stem-entirely-first", order: .before("stem", "u")),
            .init(id: "no-interleaving", order: .eitherOrder("stem", "u"))
        ])

        XCTAssertEqual(structure.entries[0].forms[0], form)
        XCTAssertEqual(try structure.check(entryID: "chintang-verb", formID: "50b", patternID: "prefix-order").outcome, .fits)
        XCTAssertEqual(try structure.check(entryID: "chintang-verb", formID: "50b", patternID: "stem-entirely-first").outcome, .conflicts)
        XCTAssertEqual(try structure.check(entryID: "chintang-verb", formID: "50b", patternID: "no-interleaving").outcome, .conflicts)
    }

    func testExplicitAlternationAllowsBothSuppliedOrders() throws {
        let grammar = try orderingGrammar()
        let entry = makeEntry("entry", forms: [
            orderingForm("left-first", order: ["left-local", "right-local"]),
            orderingForm("right-first", order: ["right-local", "left-local"])
        ])
        let structure = try WordStructure(grammar: grammar, entries: [entry],
                                          patterns: [.init(id: "free-order", order: .eitherOrder("left", "right"))])
        try ["left-first", "right-first"].forEach { id in
            let result = try structure.check(entryID: "entry", formID: id, patternID: "free-order")
            XCTAssertEqual(result.outcome, .fits)
            XCTAssertEqual(result.patternOutcome, .fits)
        }
    }

    func testIncompleteReplacementCannotSuppressAnOrdinaryPeer() throws {
        let grammar = try Grammar(languageID: "toy", categories: ["number": ["plural", "singular"]], morphemes: [
            .init(id: "left"), .init(id: "right"),
            .withLicensedBundles(id: "plural-marker", licensedBundles: [["number": "plural"]]),
            .withLicensedBundles(id: "singular-marker", licensedBundles: [["number": "singular"]])
        ])
        let left = WordForm.Morpheme(id: "left-local", morphemeID: "left")
        let right = WordForm.Morpheme(id: "right-local", morphemeID: "right")
        // Each marker requires a different value. Neither form supplies its required assignment.
        let ordinary = WordForm(id: "ordinary", morphemes: [left, right, .init(id: "number-local", morphemeID: "plural-marker")],
                                order: ["left-local", "right-local", "number-local"])
        let alternate = WordForm(id: "alternate", morphemes: [left, right, .init(id: "number-local", morphemeID: "singular-marker")],
                                 order: ["right-local", "left-local", "number-local"])
        let complete = WordForm(id: "complete", morphemes: [left, right], order: ["left-local", "right-local"])
        let structure = try WordStructure(grammar: grammar, entries: [makeEntry("entry", forms: [ordinary, alternate, complete])], patterns: [
            .init(id: "left-first", order: .before("left", "right"))
        ], exceptions: [
            .init(id: "replace", entryID: "entry", formID: "alternate", patternID: "left-first", effect: .replacement)
        ])

        try ["ordinary", "complete"].forEach { id in
            let regular = try structure.check(entryID: "entry", formID: id, patternID: "left-first")
            XCTAssertEqual(regular.outcome, .fits, id)
            XCTAssertEqual(regular.patternOutcome, .fits, id)
            XCTAssertEqual(regular.exceptionIDs, [], id)
        }
        let replacement = try structure.check(entryID: "entry", formID: "alternate", patternID: "left-first")
        XCTAssertEqual(replacement.outcome, .insufficientInformation)
        XCTAssertEqual(replacement.patternOutcome, .conflicts)
    }

    func testMalformedCatalogReferencesFailAtTheAuthoredField() throws {
        let grammar = try orderingGrammar()
        let invalidOrder = makeEntry("entry", forms: [orderingForm("form", order: ["left-local", "foreign-local"])])
        XCTAssertThrowsError(try WordStructure(grammar: grammar, entries: [invalidOrder])) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["entries", "0", "forms", "0", "order", "1"])
        }

        let valid = makeEntry("entry", forms: [orderingForm("form", order: ["left-local", "right-local"])])
        XCTAssertThrowsError(try WordStructure(grammar: grammar, entries: [valid], patterns: [
            .init(id: "left-first", order: .before("left", "foreign-morpheme"))
        ])) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["patterns", "0", "order"])
        }
    }

    func testMissingOrderAndUnknownScopeAreDistinctFromInapplicability() throws {
        let grammar = try orderingGrammar()
        let order = ["left-local", "right-local"]
        let selected = makeEntry("entry", forms: [
            orderingForm("has-order", order: order, number: .init(value: .specified("plural"))),
            orderingForm("unknown-order", order: nil, number: .init(value: .specified("plural"))),
            orderingForm("unknown-number", order: order, number: .init(value: .unknown)),
            orderingForm("unasserted-number", order: order, number: nil),
            WordForm(id: "one-morpheme", morphemes: [.init(id: "left-local", morphemeID: "left")]),
            orderingForm("number-inapplicable", order: order, number: .init(value: .inapplicable)),
            orderingForm("singular", order: order, number: .init(value: .specified("singular"), realization: .zero))
        ])
        let outside = makeEntry("outside", forms: [
            orderingForm("same-values", order: order, number: .init(value: .specified("plural")))
        ])
        let structure = try WordStructure(grammar: grammar, entries: [selected, outside], patterns: [
            .init(id: "scoped", order: .before("left", "right"), entryIDs: ["entry"], when: ["number": "plural"])
        ])
        XCTAssertEqual(try structure.check(entryID: "entry", formID: "has-order", patternID: "scoped").outcome, .fits)
        try ["unknown-order", "unknown-number", "unasserted-number"].forEach { id in
            XCTAssertEqual(try structure.check(entryID: "entry", formID: id, patternID: "scoped").outcome, .insufficientInformation, id)
        }
        try ["number-inapplicable", "one-morpheme", "singular"].forEach { id in
            XCTAssertEqual(try structure.check(entryID: "entry", formID: id, patternID: "scoped").outcome, .notApplicable, id)
        }
        XCTAssertEqual(try structure.check(entryID: "outside", formID: "same-values", patternID: "scoped").outcome, .notApplicable)
    }

    func testPreparedReadingKeepsItsSelectedVariantAndExplicitZeroThroughProjection() throws {
        let structure = try variantStructure()
        let forms = try [
            PhonologicalForm(id: "ta", syllables: [.init(nucleus: ["a"], onset: ["t"], stress: .unannotated)]),
            PhonologicalForm(id: "da", syllables: [.init(nucleus: ["a"], onset: ["d"], stress: .unannotated)])
        ]
        let phonemes = ["t", "d"].map(PhonemeFixture.consonant(id:)) + [PhonemeFixture.vowel(id: "a")]
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        let language = try Language(id: "toy", name: "Synthetic variants", phonologicalForms: [forms[0].id: forms[0], forms[1].id: forms[1]],
                                    phonology: phonology)
        try ["ta", "da"].forEach { id in
            let reference = Reference(entryID: "noun", formID: id, senseID: "noun-sense")
            let reading = try variantReading(reference: reference, phonologicalFormID: id)
            try structure.validate(reading)
            let projection = try structure.project(reading, in: language)
            XCTAssertEqual(projection.reading, reading)
            XCTAssertEqual(projection.reading.words[0].lexicalReference, reference)
            XCTAssertEqual(projection.reading.words[0].features["number"], .init(value: .specified("singular"), realization: .zero))
            XCTAssertEqual(projection.analysis.phrase.forms, [id])
            XCTAssertEqual(projection.morphemeOccurrenceIDs, ["stem-instance"])
            XCTAssertEqual(projection.analysis.morphemes.map(\.spans), [[.init(wordIndex: 0, segments: 0..<2)]])
        }
    }

    func testPreparedReadingRejectsUnknownEntryAndForeignLocalReferences() throws {
        let structure = try variantStructure()
        let cases: [(Reference, String)] = [
            (.init(entryID: "unknown"), "entryID"),
            (.init(entryID: "noun", formID: "foreign-form"), "formID"),
            (.init(entryID: "noun", senseID: "foreign-sense"), "senseID")
        ]
        try cases.forEach { reference, field in
            let reading = try variantReading(reference: reference)
            assertInvalid(reading, in: structure, at: ["words", "0", "lexicalReference", field])
        }
        try structure.validate(variantReading(reference: .init(entryID: "noun", senseID: "noun-sense")))
    }

    func testPreparedReadingRejectsValueConflictingWithLinkedForm() throws {
        let structure = try variantStructure()
        let reading = try variantReading(reference: .init(entryID: "noun", formID: "ta", senseID: "noun-sense"),
                                         number: .init(value: .specified("plural")))
        assertInvalid(reading, in: structure, at: ["words", "0", "features", "number", "value"])
    }

    func testReplacementBlocksOnlyUnlistedPeersWithTheSameValues() throws {
        let structure = try exceptionStructure([
            .init(id: "replacement", entryID: "entry", formID: "replacement", patternID: "left-first", effect: .replacement),
            .init(id: "addition", entryID: "entry", formID: "additional", patternID: "left-first", effect: .additional)
        ])
        let blocked = try structure.check(entryID: "entry", formID: "ordinary", patternID: "left-first")
        XCTAssertEqual(blocked.outcome, .conflicts)
        XCTAssertEqual(blocked.patternOutcome, .fits)
        XCTAssertEqual(blocked.exceptionIDs, ["replacement"])

        try [("replacement", "replacement"), ("additional", "addition")].forEach { form, exception in
            let result = try structure.check(entryID: "entry", formID: form, patternID: "left-first")
            XCTAssertEqual(result.outcome, .licensedByException)
            XCTAssertEqual(result.patternOutcome, .conflicts)
            XCTAssertEqual(result.exceptionIDs, [exception])
        }
        let otherValue = try structure.check(entryID: "entry", formID: "other-value", patternID: "left-first")
        XCTAssertEqual(otherValue.outcome, .fits)
        XCTAssertEqual(otherValue.exceptionIDs, [])
        let otherEntry = try structure.check(entryID: "other", formID: "ordinary", patternID: "left-first")
        XCTAssertEqual(otherEntry.outcome, .fits)
        XCTAssertEqual(otherEntry.exceptionIDs, [])
        XCTAssertEqual(try structure.check(entryID: "entry", formID: "ordinary", patternID: "also-left-first").outcome, .fits)
    }

    func testReplacementScopeUsesKnownValuesAcrossOvertAndZeroExpression() throws {
        let grammar = try Grammar(languageID: "toy", categories: ["number": ["plural"]], morphemes: [
            .withLicensedBundles(id: "left", licensedBundles: [[:], ["number": "plural"]]),
            .withLicensedBundles(id: "right", licensedBundles: [[:]])
        ])
        let ordinary = orderingForm("ordinary", order: ["left-local", "right-local"],
                                    number: .init(value: .specified("plural"), realization: .zero))
        let alternate = orderingForm("alternate", order: ["right-local", "left-local"],
                                     number: .init(value: .specified("plural"), realization: .morpheme("left-local")))
        let structure = try WordStructure(grammar: grammar, entries: [makeEntry("entry", forms: [ordinary, alternate])], patterns: [
            .init(id: "left-first", order: .before("left", "right"), when: ["number": "plural"])
        ], exceptions: [
            .init(id: "replace", entryID: "entry", formID: "alternate", patternID: "left-first", effect: .replacement)
        ])

        let blocked = try structure.check(entryID: "entry", formID: "ordinary", patternID: "left-first")
        XCTAssertEqual(blocked.outcome, .conflicts)
        XCTAssertEqual(blocked.patternOutcome, .fits)
        XCTAssertEqual(blocked.exceptionIDs, ["replace"])
        let replacement = try structure.check(entryID: "entry", formID: "alternate", patternID: "left-first")
        XCTAssertEqual(replacement.outcome, .licensedByException)
        XCTAssertEqual(replacement.patternOutcome, .conflicts)
        XCTAssertEqual(replacement.exceptionIDs, ["replace"])
    }

    func testTurkishPluralPrecedesPossessiveUnderTheSameReading() throws {
        // Pembeci, Bozsahin and Zeyrek, Computer-aided Learning of Turkish Morphology, §3 and (1a).
        // https://dh-abstracts.library.virginia.edu/works/7737
        let grammar = try Grammar(languageID: "tr", categories: [
            "case": ["locative"], "number": ["plural"], "possessor": ["first-plural"]
        ], morphemes: ["ev", "plural", "possessive", "locative"].map { .init(id: $0) })
        let features: [String: Feature] = [
            "case": .init(value: .specified("locative"), realization: .morpheme("locative-local")),
            "number": .init(value: .specified("plural"), realization: .morpheme("plural-local")),
            "possessor": .init(value: .specified("first-plural"), realization: .morpheme("possessive-local"))
        ]
        let morphemes: [WordForm.Morpheme] = [
            .init(id: "stem-local", morphemeID: "ev"), .init(id: "plural-local", morphemeID: "plural"),
            .init(id: "possessive-local", morphemeID: "possessive"), .init(id: "locative-local", morphemeID: "locative")
        ]
        let attested = WordForm(id: "evlerimizde", features: features, morphemes: morphemes,
                                order: ["stem-local", "plural-local", "possessive-local", "locative-local"])
        let reversed = WordForm(id: "evimizlerde", features: features, morphemes: morphemes,
                                order: ["stem-local", "possessive-local", "plural-local", "locative-local"])
        let entry = WordEntry(id: "ev", senses: [.init(id: "dwelling", gloss: "house")], forms: [attested, reversed])
        let structure = try WordStructure(grammar: grammar, entries: [entry], patterns: [
            .init(id: "plural-before-possessive", order: .before("plural", "possessive"), when: ["number": "plural"])
        ])

        XCTAssertEqual(attested.features, reversed.features)
        XCTAssertEqual(attested.morphemes, reversed.morphemes)
        let fit = try structure.check(entryID: "ev", formID: "evlerimizde", patternID: "plural-before-possessive")
        XCTAssertEqual(fit.outcome, .fits)
        XCTAssertEqual(fit.patternOutcome, .fits)
        let conflict = try structure.check(entryID: "ev", formID: "evimizlerde", patternID: "plural-before-possessive")
        XCTAssertEqual(conflict.outcome, .conflicts)
        XCTAssertEqual(conflict.patternOutcome, .conflicts)
    }
}

private extension WordStructureTests {
    typealias Feature = PreparedGrammaticalReading.Feature
    typealias Reading = PreparedGrammaticalReading
    typealias Reference = PreparedGrammaticalReading.Word.LexicalReference

    func assertInvalid(_ reading: Reading, in structure: WordStructure, at path: [String],
                       file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try structure.validate(reading), file: file, line: line) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, path, file: file, line: line)
        }
    }

    func exceptionStructure(_ exceptions: [WordStructure.Exception]) throws -> WordStructure {
        let ordinary = ["left-local", "right-local"]
        let reversed = ["right-local", "left-local"]
        let forms = [
            orderingForm("ordinary", order: ordinary), orderingForm("replacement", order: reversed), orderingForm("additional", order: reversed),
            orderingForm("other-value", order: ordinary, number: .init(value: .specified("singular")))
        ]
        return try WordStructure(grammar: orderingGrammar(), entries: [makeEntry("entry", forms: forms), makeEntry("other", forms: forms)],
                                 patterns: [
                                     .init(id: "left-first", order: .before("left", "right")),
                                     .init(id: "also-left-first", order: .before("left", "right"))
                                 ], exceptions: exceptions)
    }

    func makeEntry(_ id: String, forms: [WordForm]) -> WordEntry {
        WordEntry(id: id, senses: [.init(id: "sense", gloss: "Synthetic sense")], forms: forms)
    }

    func orderingForm(_ id: String, order: [String]?, number: Feature? = .init(value: .specified("plural"))) -> WordForm {
        WordForm(id: id, features: number.map { ["number": $0] } ?? [:], morphemes: [
            .init(id: "left-local", morphemeID: "left"), .init(id: "right-local", morphemeID: "right")
        ], order: order)
    }

    func orderingGrammar() throws -> Grammar {
        try Grammar(languageID: "toy", categories: ["number": ["singular", "plural"]],
                    morphemes: [.init(id: "left"), .init(id: "right")])
    }

    func variantReading(
        reference: Reference, phonologicalFormID: String = "ta", number: Feature = .init(value: .specified("singular"), realization: .zero)
    ) throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "phrase", forms: [phonologicalFormID], boundaries: [])
        return Reading(id: "reading", languageID: "toy", phrase: phrase, words: [
            .withLexicalReference(id: "word", reference: reference, features: ["number": number])
        ], morphemes: [
            .init(id: "stem-instance", morphemeID: "stem", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<2)])
        ])
    }

    func variantStructure() throws -> WordStructure {
        let grammar = try Grammar(languageID: "toy", categories: ["number": ["plural", "singular"]], morphemes: [.init(id: "stem")])
        let stem: [WordForm.Morpheme] = [.init(id: "stem-local", morphemeID: "stem")]
        let singular: [String: Feature] = ["number": .init(value: .specified("singular"), realization: .zero)]
        return try WordStructure(grammar: grammar, entries: [
            .init(id: "noun", senses: [.init(id: "noun-sense", gloss: "Toy noun")], forms: ["ta", "da"].map { id in
                WordForm(id: id, features: singular, morphemes: stem, order: ["stem-local"], phonologicalFormIDs: [id])
            }),
            .init(id: "foreign", senses: [.init(id: "foreign-sense", gloss: "Another noun")], forms: [.init(id: "foreign-form")])
        ])
    }
}
