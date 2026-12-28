import LingvaKit
import XCTest

final class WordStructureProjectionTests: XCTestCase {
    func testChintangKnownFormPreservesDiscontinuousStemAndHosting() throws {
        // Bickel et al. (2007), examples (50b) and (50′b). Segment IDs index the cited regions.
        let formIDs = ["ya", "kha", "u", "cepte"]
        let grammar = try Grammar(languageID: "ctn", categories: [:], morphemes: ["stem", "kha", "u", "e"].map { .init(id: $0) })
        let form = WordForm(id: "calling-50b", morphemes: [
            .init(id: "stem-form", morphemeID: "stem"),
            .init(id: "kha-form", morphemeID: "kha"),
            .init(id: "u-form", morphemeID: "u"),
            .init(id: "e-form", morphemeID: "e")
        ], order: ["stem-form", "kha-form", "u-form", "stem-form", "e-form"], phonologicalFormIDs: formIDs)
        let structure = try WordStructure(grammar: grammar, entries: [
            WordEntry(id: "call", senses: [.init(id: "call-out", gloss: "call")], forms: [form])
        ])
        let phrase = try PhonologicalPhrase(id: "calling-phrase", forms: formIDs, boundaries: [.word, .word, .word])
        let reading = Reading(id: "calling-reading", languageID: "ctn", phrase: phrase, words: [
            .withLexicalReference(id: "calling-word", reference: .init(entryID: "call", formID: form.id, senseID: "call-out"))
        ], morphemes: [
            .init(id: "suffix-local", morphemeID: "e", grammaticalWordID: "calling-word",
                  spans: [.init(wordIndex: 3, segments: 4..<5)]),
            .init(id: "prefix-u", morphemeID: "u", grammaticalWordID: "calling-word",
                  spans: [.init(wordIndex: 2, segments: 0..<1)], prosodicHost: .init(readingID: "calling-reading", wordIndex: 3)),
            .init(id: "stem-local", morphemeID: "stem", grammaticalWordID: "calling-word",
                  spans: [.init(wordIndex: 3, segments: 0..<4), .init(wordIndex: 0, segments: 0..<2)]),
            .init(id: "prefix-kha", morphemeID: "kha", grammaticalWordID: "calling-word",
                  spans: [.init(wordIndex: 1, segments: 0..<2)], prosodicHost: .init(readingID: "calling-reading", wordIndex: 2))
        ])

        try structure.validate(reading)
        let projection = try structure.project(reading, in: chintangLanguage())
        XCTAssertEqual(projection.reading, reading)
        XCTAssertEqual(projection.reading.words.map(\.lexicalReference), [
            .init(entryID: "call", formID: "calling-50b", senseID: "call-out")
        ])
        XCTAssertEqual(projection.analysis.phrase.forms, formIDs)
        XCTAssertEqual(projection.morphemeOccurrenceIDs, ["stem-local", "prefix-kha", "prefix-u", "suffix-local"])
        XCTAssertEqual(projection.analysis.morphemes.map(\.grammaticalWordID), Array(repeating: "calling-word", count: 4))
        XCTAssertEqual(projection.analysis.morphemes.map(\.prosodicHost), [nil, 2, 3, nil])
        XCTAssertEqual(projection.analysis.morphemes.map(\.spans), [
            [.init(wordIndex: 0, segments: 0..<2), .init(wordIndex: 3, segments: 0..<4)],
            [.init(wordIndex: 1, segments: 0..<2)],
            [.init(wordIndex: 2, segments: 0..<1)],
            [.init(wordIndex: 3, segments: 4..<5)]
        ])
    }

    func testCombinedLicensedBundlesRejectIncompatibleKnownAndReadingFeatures() throws {
        let grammar = try Grammar(languageID: "toy", categories: ["case": ["nominative"], "number": ["singular"]], morphemes: [
            .withLicensedBundles(id: "stem", licensedBundles: [["number": "singular"], ["case": "nominative"]])
        ])
        let form = WordForm(id: "lexical-ta", features: [
            "number": .init(value: .specified("singular"), realization: .morpheme("form-stem"))
        ], morphemes: [.init(id: "form-stem", morphemeID: "stem")], phonologicalFormIDs: ["ta"])
        let structure = try WordStructure(grammar: grammar, entries: [.init(id: "noun", senses: [], forms: [form])])
        let language = try toyLanguage()
        let phrase = try PhonologicalPhrase(id: "toy-phrase", forms: ["ta"], boundaries: [])

        func reading(features: [String: Reading.Feature]) -> Reading {
            Reading(id: "toy-reading", languageID: "toy", phrase: phrase, words: [
                .withLexicalReference(id: "word", reference: .init(entryID: "noun", formID: form.id), features: features)
            ], morphemes: [
                .init(id: "reading-stem", morphemeID: "stem", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<2)])
            ])
        }

        let compatible = reading(features: [
            "number": .init(value: .specified("singular"), realization: .morpheme("reading-stem")),
            "case": .init(value: .unknown)
        ])
        try structure.validate(compatible)
        XCTAssertEqual(try structure.project(compatible, in: language).reading, compatible)

        let incompatible = reading(features: [
            "case": .init(value: .specified("nominative"), realization: .morpheme("reading-stem"))
        ])
        try grammar.validate(incompatible)
        XCTAssertNoThrow(try grammar.project(incompatible, in: language))
        XCTAssertThrowsError(try structure.validate(incompatible)) { error in
            let path = (error as? Grammar.ValidationError)?.path
            XCTAssertEqual(path?.starts(with: ["words", "0", "features"]), true)
            XCTAssertGreaterThan(path?.count ?? 0, 3)
        }
        XCTAssertThrowsError(try structure.project(incompatible, in: language)) { error in
            let path = (error as? Grammar.ValidationError)?.path
            XCTAssertEqual(path?.starts(with: ["words", "0", "features"]), true)
            XCTAssertGreaterThan(path?.count ?? 0, 3)
        }
    }

    func testKnownFormRejectsDifferentPhonologicalFormDuringValidationAndProjection() throws {
        let grammar = try Grammar(languageID: "toy", categories: [:], morphemes: [.init(id: "stem")])
        let form = WordForm(id: "lexical-ta", morphemes: [.init(id: "form-stem", morphemeID: "stem")], phonologicalFormIDs: ["ta"])
        let structure = try WordStructure(grammar: grammar, entries: [.init(id: "noun", senses: [], forms: [form])])
        let language = try toyLanguage()

        func reading(phonologicalFormID: String) throws -> Reading {
            let phrase = try PhonologicalPhrase(id: "toy-phrase", forms: [phonologicalFormID], boundaries: [])
            return Reading(id: "toy-reading", languageID: "toy", phrase: phrase, words: [
                .withLexicalReference(id: "word", reference: .init(entryID: "noun", formID: form.id))
            ], morphemes: [
                .init(id: "reading-stem", morphemeID: "stem", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<2)])
            ])
        }

        let matching = try reading(phonologicalFormID: "ta")
        try structure.validate(matching)
        XCTAssertEqual(try structure.project(matching, in: language).analysis.phrase.forms, ["ta"])

        let mismatched = try reading(phonologicalFormID: "da")
        XCTAssertEqual(try grammar.project(mismatched, in: language).analysis.phrase.forms, ["da"])
        let path = ["words", "0", "lexicalReference", "formID"]
        XCTAssertThrowsError(try structure.validate(mismatched)) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, path)
        }
        XCTAssertThrowsError(try structure.project(mismatched, in: language)) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, path)
        }
    }

    func testKnownFormRejectsReversedOrderOrAnotherExpressingMorpheme() throws {
        let grammar = try Grammar(languageID: "toy", categories: ["number": ["plural"]], morphemes: [
            .init(id: "stem"), .init(id: "suffix")
        ])
        let form = WordForm(id: "plural", features: [
            "number": .init(value: .specified("plural"), realization: .morpheme("ending"))
        ], morphemes: [
            .init(id: "base", morphemeID: "stem"), .init(id: "ending", morphemeID: "suffix")
        ], order: ["base", "ending"])
        let structure = try WordStructure(grammar: grammar, entries: [.init(id: "noun", senses: [], forms: [form])])
        let phrase = try PhonologicalPhrase(id: "toy", forms: ["tas"], boundaries: [])

        func reading(ending: Int, expression: String) -> Reading {
            Reading(id: "toy", languageID: "toy", phrase: phrase, words: [
                .withLexicalReference(id: "word", reference: .init(entryID: "noun", formID: form.id), features: [
                    "number": .init(value: .specified("plural"), realization: .morpheme(expression))
                ])
            ], morphemes: [
                .init(id: "local-ending", morphemeID: "suffix", grammaticalWordID: "word",
                      spans: [.init(wordIndex: 0, segments: ending..<(ending + 1))]),
                .init(id: "local-base", morphemeID: "stem", grammaticalWordID: "word",
                      spans: [.init(wordIndex: 0, segments: (1 - ending)..<(2 - ending))])
            ])
        }

        try structure.validate(reading(ending: 1, expression: "local-ending"))
        XCTAssertThrowsError(try structure.validate(reading(ending: 0, expression: "local-ending"))) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["words", "0", "lexicalReference", "formID"])
        }
        XCTAssertThrowsError(try structure.validate(reading(ending: 1, expression: "local-base"))) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["words", "0", "features", "number", "realization"])
        }
    }

    func testUnorderedRepeatedMorphemesUseACompatibleMatching() throws {
        let grammar = try Grammar(languageID: "toy", categories: [
            "case": ["nominative"], "number": ["singular"], "tense": ["past"]
        ], morphemes: [
            .withLicensedBundles(id: "stem", licensedBundles: [
                ["case": "nominative"], ["tense": "past"], ["number": "singular", "tense": "past"]
            ])
        ])
        let form = WordForm(id: "lexical-ta", features: [
            "number": .init(value: .specified("singular"), realization: .morpheme("form-first"))
        ], morphemes: [
            .init(id: "form-first", morphemeID: "stem"), .init(id: "form-second", morphemeID: "stem")
        ], phonologicalFormIDs: ["ta"])
        let structure = try WordStructure(grammar: grammar, entries: [.init(id: "noun", senses: [], forms: [form])])
        let phrase = try PhonologicalPhrase(id: "toy-phrase", forms: ["ta"], boundaries: [])
        let reading = Reading(id: "toy-reading", languageID: "toy", phrase: phrase, words: [
            .withLexicalReference(id: "word", reference: .init(entryID: "noun", formID: form.id), features: [
                "case": .init(value: .specified("nominative"), realization: .morpheme("reading-first")),
                "tense": .init(value: .specified("past"), realization: .morpheme("reading-second"))
            ])
        ], morphemes: [
            .init(id: "reading-first", morphemeID: "stem", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<1)]),
            .init(id: "reading-second", morphemeID: "stem", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 1..<2)])
        ])

        // Singular can combine only with the second reading occurrence's tense value.
        try grammar.validate(reading)
        try structure.validate(reading)
        XCTAssertEqual(try structure.project(reading, in: toyLanguage()).reading, reading)
    }

    func testRepeatedMorphemeIdentitiesRequireConsistentOccurrenceLinks() throws {
        let grammar = try Grammar(languageID: "toy", categories: ["number": ["plural"]], morphemes: [
            .init(id: "a"), .init(id: "b")
        ])
        let parts: [WordForm.Morpheme] = [
            .init(id: "x", morphemeID: "a"), .init(id: "y", morphemeID: "a"), .init(id: "b", morphemeID: "b")
        ]
        let form = WordForm(id: "plural", features: [
            "number": .init(value: .specified("plural"), realization: .morpheme("x"))
        ], morphemes: parts, order: ["x", "b", "x", "y"])
        let structure = try WordStructure(grammar: grammar, entries: [.init(id: "noun", senses: [], forms: [form])])
        let phrase = try PhonologicalPhrase(id: "toy", forms: ["base"], boundaries: [])

        func reading(order: [String], expression: String) -> Reading {
            Reading(id: "toy", languageID: "toy", phrase: phrase, words: [
                .withLexicalReference(id: "word", reference: .init(entryID: "noun", formID: form.id), features: [
                    "number": .init(value: .specified("plural"), realization: .morpheme(expression))
                ])
            ], morphemes: ["X", "Y", "B"].map { id in
                .init(id: id, morphemeID: id == "B" ? "b" : "a", grammaticalWordID: "word",
                      spans: order.indices.filter { order[$0] == id }.map { .init(wordIndex: 0, segments: $0..<($0 + 1)) })
            })
        }

        let expected = ["X", "B", "X", "Y"]
        try structure.validate(reading(order: expected, expression: "X"))
        XCTAssertThrowsError(try structure.validate(reading(order: ["X", "B", "Y", "X"], expression: "X"))) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["words", "0", "lexicalReference", "formID"])
        }
        XCTAssertThrowsError(try structure.validate(reading(order: expected, expression: "Y"))) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["words", "0", "features", "number", "realization"])
        }
    }

    func testWelshLexicalReferencesPreserveMutationForTheSameBaseForms() throws {
        let structure = try welshStructure()
        let language = try welshLanguage()
        let reading = try welshReading()

        try structure.validate(reading)
        let projection = try structure.project(reading, in: language)
        let trace = try language.trace(analyzedPhrase: projection.analysis)
        XCTAssertEqual(projection.reading, reading)
        XCTAssertEqual(projection.reading.words.map(\.lexicalReference), [
            .init(entryID: "possessive", formID: "his-form", senseID: "his"),
            .init(entryID: "cat", formID: "cat-base", senseID: "domestic-feline"),
            .init(entryID: "possessive", formID: "her-form", senseID: "her"),
            .init(entryID: "cat", formID: "cat-base", senseID: "domestic-feline")
        ])
        XCTAssertEqual(projection.analysis.phrase.forms, ["ei", "cath", "ei", "cath"])
        XCTAssertEqual(projection.morphemeOccurrenceIDs, ["possessor-0", "noun-0", "possessor-1", "noun-1"])
        XCTAssertEqual(trace.phraseTrace.syllables[1][0].onset, [.realized(Phone("ɡ"))])
        XCTAssertEqual(trace.phraseTrace.syllables[3][0].onset, [.realized(Phone("x"))])
        XCTAssertEqual(trace.applications.map(\.ruleID), ["soft", "aspirate"])
        XCTAssertEqual(trace.applications.map(\.triggerOccurrence), [0, 2])
        XCTAssertEqual(trace.applications.map(\.targetOccurrence), [1, 3])
        XCTAssertEqual(try language.realize(analyzedPhrase: projection.analysis), trace.phraseTrace.syllables)
    }

    func testWelshProjectionRejectsALexicalFormOrSenseFromAnotherEntry() throws {
        let structure = try welshStructure()
        let language = try welshLanguage()
        let reading = try welshReading()
        let cases: [(Reading.Word.LexicalReference, String)] = [
            (.init(entryID: "cat", formID: "his-form", senseID: "domestic-feline"), "formID"),
            (.init(entryID: "cat", formID: "cat-base", senseID: "his"), "senseID")
        ]
        try cases.forEach { reference, field in
            var words = reading.words
            words[1] = .withLexicalReference(id: "noun-word-0", reference: reference)
            let invalid = Reading(id: reading.id, languageID: reading.languageID, phrase: reading.phrase,
                                  words: words, morphemes: reading.morphemes)
            try structure.grammar.validate(invalid)
            XCTAssertThrowsError(try structure.project(invalid, in: language)) { error in
                XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["words", "1", "lexicalReference", field])
            }
        }
    }

    func testWelshProjectionRejectsAValueContradictingTheKnownForm() throws {
        let structure = try welshStructure()
        let language = try welshLanguage()
        let reading = try welshReading()
        var words = reading.words
        words[1] = .withLexicalReference(id: "noun-word-0",
                                        reference: .init(entryID: "cat", formID: "cat-base", senseID: "domestic-feline"),
                                        features: ["number": .init(value: .specified("plural"))])
        let invalid = Reading(id: reading.id, languageID: reading.languageID, phrase: reading.phrase,
                              words: words, morphemes: reading.morphemes)
        try structure.grammar.validate(invalid)

        XCTAssertThrowsError(try structure.project(invalid, in: language)) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["words", "1", "features", "number", "value"])
        }
    }
}

private extension WordStructureProjectionTests {
    typealias Reading = PreparedGrammaticalReading

    func chintangLanguage() throws -> Language {
        let forms = try [
            PhonologicalForm(id: "ya", syllables: [.init(nucleus: ["a"], onset: ["y"], stress: .unannotated)]),
            PhonologicalForm(id: "kha", syllables: [.init(nucleus: ["a"], onset: ["kh"], stress: .unannotated)]),
            PhonologicalForm(id: "u", syllables: [.init(nucleus: ["u"], stress: .unannotated)]),
            PhonologicalForm(id: "cepte", syllables: [
                .init(coda: ["p"], nucleus: ["e"], onset: ["c"], stress: .unannotated),
                .init(nucleus: ["e"], onset: ["t"], stress: .unannotated)
            ])
        ]
        return try language(id: "ctn", forms: forms, vowels: ["a", "e", "u"], consonants: ["c", "kh", "p", "t", "y"])
    }

    func language(id: String, forms: [PhonologicalForm], vowels: [String], consonants: [String], rules: [GrammaticalPhoneRule] = []) throws -> Language {
        let phonemes = vowels.map(PhonemeFixture.vowel(id:)) + consonants.map(PhonemeFixture.consonant(id:))
        let inventory = Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) })
        let phones = inventory.mapValues { Set([AllophonicRule(conditions: [], output: Phone($0.id))]) }
        let phonology = try Phonology(phonemeRules: phones, phonemes: inventory, grammaticalRules: rules)
        return try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: phonology)
    }

    func possessiveBundle(gender: String) -> [String: String] {
        ["gender": gender, "number": "singular", "person": "third"]
    }

    func possessiveFeatures(gender: String, occurrenceID: String) -> [String: Reading.Feature] {
        possessiveBundle(gender: gender).mapValues { .init(value: .specified($0), realization: .morpheme(occurrenceID)) }
    }

    func toyLanguage() throws -> Language {
        let forms = try [
            PhonologicalForm(id: "ta", syllables: [.init(nucleus: ["a"], onset: ["t"], stress: .unannotated)]),
            PhonologicalForm(id: "da", syllables: [.init(nucleus: ["a"], onset: ["d"], stress: .unannotated)])
        ]
        return try language(id: "toy", forms: forms, vowels: ["a"], consonants: ["d", "t"])
    }

    func welshLanguage() throws -> Language {
        let ei = try PhonologicalForm(id: "ei", syllables: [.init(nucleus: ["i"], stress: .unstressed)])
        let cath = try PhonologicalForm(id: "cath", syllables: [.init(coda: ["θ"], nucleus: ["a"], onset: ["k"], stress: .primary)])
        return try language(id: "cy", forms: [ei, cath], vowels: ["i", "a"], consonants: ["k", "θ"], rules: [
            .init(id: "soft", output: Phone("ɡ"), precedingMorphemeID: "poss.his", target: .id("k")),
            .init(id: "aspirate", output: Phone("x"), precedingMorphemeID: "poss.her", target: .id("k"))
        ])
    }

    func welshReading() throws -> Reading {
        let forms = ["ei", "cath", "ei", "cath"]
        let phrase = try PhonologicalPhrase(id: "possession-phrase", forms: forms, boundaries: [.word, .word, .word])
        return Reading(id: "possession-reading", languageID: "cy", phrase: phrase, words: [
            .withLexicalReference(id: "possessor-word-0", reference: .init(entryID: "possessive", formID: "his-form", senseID: "his"),
                                  features: possessiveFeatures(gender: "masculine", occurrenceID: "possessor-0")),
            .withLexicalReference(id: "noun-word-0", reference: .init(entryID: "cat", formID: "cat-base", senseID: "domestic-feline"),
                                  features: ["number": .init(value: .specified("singular"))]),
            .withLexicalReference(id: "possessor-word-1", reference: .init(entryID: "possessive", formID: "her-form", senseID: "her"),
                                  features: possessiveFeatures(gender: "feminine", occurrenceID: "possessor-1")),
            .withLexicalReference(id: "noun-word-1", reference: .init(entryID: "cat", formID: "cat-base", senseID: "domestic-feline"),
                                  features: ["number": .init(value: .specified("singular"))])
        ], morphemes: [
            .init(id: "noun-1", morphemeID: "cat", grammaticalWordID: "noun-word-1", spans: [.init(wordIndex: 3, segments: 0..<3)]),
            .init(id: "possessor-1", morphemeID: "poss.her", grammaticalWordID: "possessor-word-1", spans: [.init(wordIndex: 2, segments: 0..<1)]),
            .init(id: "noun-0", morphemeID: "cat", grammaticalWordID: "noun-word-0", spans: [.init(wordIndex: 1, segments: 0..<3)]),
            .init(id: "possessor-0", morphemeID: "poss.his", grammaticalWordID: "possessor-word-0", spans: [.init(wordIndex: 0, segments: 0..<1)])
        ])
    }

    func welshStructure() throws -> WordStructure {
        let grammar = try Grammar(languageID: "cy", categories: [
            "gender": ["feminine", "masculine"], "number": ["plural", "singular"], "person": ["third"]
        ], morphemes: [
            .init(id: "cat"),
            .withLicensedBundles(id: "poss.his", licensedBundles: [possessiveBundle(gender: "masculine")]),
            .withLicensedBundles(id: "poss.her", licensedBundles: [possessiveBundle(gender: "feminine")])
        ])
        let his = WordForm(id: "his-form", features: possessiveFeatures(gender: "masculine", occurrenceID: "his-slot"),
                           morphemes: [.init(id: "his-slot", morphemeID: "poss.his")], order: ["his-slot"], phonologicalFormIDs: ["ei"])
        let her = WordForm(id: "her-form", features: possessiveFeatures(gender: "feminine", occurrenceID: "her-slot"),
                           morphemes: [.init(id: "her-slot", morphemeID: "poss.her")], order: ["her-slot"], phonologicalFormIDs: ["ei"])
        let cat = WordForm(id: "cat-base", features: ["number": .init(value: .specified("singular"))],
                           morphemes: [.init(id: "cat-slot", morphemeID: "cat")],
                           order: ["cat-slot"], phonologicalFormIDs: ["cath"])
        return try WordStructure(grammar: grammar, entries: [
            WordEntry(id: "possessive", senses: [.init(id: "his", gloss: "his"), .init(id: "her", gloss: "her")], forms: [his, her]),
            WordEntry(id: "cat", senses: [.init(id: "domestic-feline", gloss: "cat")], forms: [cat])
        ])
    }
}
