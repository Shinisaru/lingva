import LingvaKit
import XCTest

final class GrammaticalExpressionTests: XCTestCase {
    func testBundleAlternativesLicenseWholeCombinations() throws {
        let phrase = try PhonologicalPhrase(id: "toy", forms: ["form"], boundaries: [])
        let grammar = try Grammar(languageID: "toy", categories: [
            "gender": ["feminine"], "number": ["plural", "singular"], "person": ["second", "third"]
        ], morphemes: [.withLicensedBundles(id: "form", licensedBundles: [
            ["number": "singular", "person": "second"],
            ["number": "plural", "person": "third"]
        ])])
        func reading(_ values: [String: String]) -> Reading {
            Reading(id: "toy", languageID: "toy", phrase: phrase, words: [.withFeatures(id: "word", features: values.mapValues {
                .init(value: .specified($0), realization: .morpheme("exponent"))
            })], morphemes: [
                .init(id: "exponent", morphemeID: "form", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<1)])
            ])
        }

        try grammar.validate(reading(["number": "singular", "person": "second"]))
        try grammar.validate(reading(["number": "plural", "person": "third"]))
        assertInvalid(reading(["number": "singular", "person": "third"]), in: grammar,
                      at: ["words", "0", "features", "person", "value"], reasonContains: "incompatible")
        assertInvalid(reading(["gender": "feminine", "number": "singular", "person": "second"]), in: grammar,
                      at: ["words", "0", "features", "gender", "realization"])
    }

    func testBundleDeclarationsRejectUnknownCategoriesAndValues() throws {
        let cases = [
            (["case": "singular"], ["case"]),
            (["number": "feminine"], ["number", "value"])
        ]
        try cases.forEach { bundle, suffix in
            XCTAssertThrowsError(try Grammar(languageID: "toy", categories: ["number": ["singular"]], morphemes: [
                .init(id: "stem"), .withLicensedBundles(id: "suffix", licensedBundles: [["number": "singular"], bundle])
            ])) { error in
                XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["morphemes", "1", "licensedBundles", "1"] + suffix)
            }
        }
    }

    func testExplicitEmptyBundleDisallowsOvertLinks() throws {
        let categories: [String: Set<String>] = ["number": ["singular"]]
        let unconstrained = try Grammar(languageID: "toy", categories: categories, morphemes: [.init(id: "noun.ta")])
        let empty = try Grammar(languageID: "toy", categories: categories,
                                morphemes: [.withLicensedBundles(id: "noun.ta", licensedBundles: [[:]])])
        let overt = try toyReading("ta", number: .init(value: .specified("singular"), realization: .morpheme("stem-instance")))
        let zero = try toyReading("ta", number: .init(value: .specified("singular"), realization: .zero))

        try unconstrained.validate(overt)
        try empty.validate(zero)
        assertInvalid(overt, in: empty, at: ["words", "0", "features", "number", "realization"])
    }

    func testExpressionLinksResolveToLocalMorphemeOccurrencesInTheSameWord() throws {
        let grammar = try welshGrammar()
        let intact = try welshReading(morphemeID: "poss.his", gender: .specified("masculine"))
        var features = intact.words[0].features
        features["gender"] = .init(value: .specified("masculine"), realization: .morpheme("noun-instance"))
        let crossWord = replacingPossessorFeatures(in: intact, with: features)
        assertInvalid(crossWord, in: grammar, at: ["words", "0", "features", "gender", "realization"])

        // A catalog identity alone cannot stand in for the local occurrence emitting that value.
        features["gender"] = .init(value: .specified("masculine"), realization: .morpheme("poss.his"))
        let dangling = replacingPossessorFeatures(in: intact, with: features)
        assertInvalid(dangling, in: grammar, at: ["words", "0", "features", "gender", "realization"])
    }

    func testFeatureReferencesResolveCategoryAndValueTogether() throws {
        let grammar = try welshGrammar()
        let intact = try welshReading(morphemeID: "poss.his", gender: .specified("masculine"))
        var features = intact.words[0].features
        features["case"] = .init(value: .unknown)
        assertInvalid(replacingPossessorFeatures(in: intact, with: features), in: grammar,
                      at: ["words", "0", "features", "case"])

        features = intact.words[0].features
        features["number"] = .init(value: .specified("feminine"), realization: .morpheme("possessor-instance"))
        assertInvalid(replacingPossessorFeatures(in: intact, with: features), in: grammar,
                      at: ["words", "0", "features", "number", "value"])
    }

    func testIncompletenessUsesOnlyAlternativesWithAJointCompletion() throws {
        let grammar = try Grammar(languageID: "toy", categories: ["case": ["nominative"], "number": ["singular"]], morphemes: [
            .withLicensedBundles(id: "prefix", licensedBundles: [["number": "singular"], ["case": "nominative"]]),
            .withLicensedBundles(id: "suffix", licensedBundles: [["number": "singular"]])
        ])
        let order = ["prefix", "suffix"]
        assertInvalid(try sharedWordReading(order), in: grammar,
                      at: ["words", "0", "features", "case", "value"], reasonContains: "incomplete")
        assertInvalid(try sharedWordReading(Array(order.reversed())), in: grammar,
                      at: ["words", "0", "features", "number", "value"], reasonContains: "incomplete")
        let completed = try sharedWordReading(order, features: [
            "case": .init(value: .specified("nominative"), realization: .morpheme("prefix-instance")),
            "number": .init(value: .specified("singular"), realization: .morpheme("suffix-instance"))
        ])
        try grammar.validate(completed)
    }

    func testInferredInitializerReferencesRemainCallable() throws {
        let makeMorpheme = Grammar.Morpheme.init
        let makeWord = PreparedGrammaticalReading.Word.init
        let grammar = try Grammar(languageID: "toy", categories: [:], morphemes: [makeMorpheme("stem")])
        let reading = try sharedWordReading(["stem"])
        let initialized = Reading(id: reading.id, languageID: reading.languageID, phrase: reading.phrase,
                                  words: [makeWord("word")], morphemes: reading.morphemes)
        try grammar.validate(initialized)
        XCTAssertEqual(grammar.morphemes["stem"]?.licensedBundles, [])
        XCTAssertEqual(initialized.words[0].features, [:])
    }

    func testJointlyImpossibleBundlesFailInBothOccurrenceOrders() throws {
        let grammar = try Grammar(languageID: "toy", categories: ["number": ["singular"]], morphemes: [
            .withLicensedBundles(id: "prefix", licensedBundles: [["number": "singular"]]),
            .withLicensedBundles(id: "suffix", licensedBundles: [["number": "singular"]])
        ])
        try [["prefix", "suffix"], ["suffix", "prefix"]].forEach { order in
            assertInvalid(try sharedWordReading(order), in: grammar, at: ["words", "0", "features"], reasonContains: "incompatible")
        }
    }

    func testOneWelshMorphemeExpressesAllThreePossessiveValues() throws {
        let grammar = try welshGrammar()
        let his = try welshReading(morphemeID: "poss.his", gender: .specified("masculine"))
        let her = try welshReading(morphemeID: "poss.her", gender: .specified("feminine"))
        try grammar.validate(his)
        try grammar.validate(her)

        XCTAssertEqual(his.phrase.forms, ["ei", "cath"])
        XCTAssertEqual(her.phrase.forms, his.phrase.forms)
        XCTAssertEqual(his.morphemes.map(\.spans), her.morphemes.map(\.spans))
        XCTAssertEqual(his.morphemes.map(\.morphemeID), ["poss.his", "cat"])
        XCTAssertEqual(her.morphemes.map(\.morphemeID), ["poss.her", "cat"])
        [(his, "masculine"), (her, "feminine")].forEach { reading, gender in
            let link = Feature.Realization.morpheme("possessor-instance")
            XCTAssertEqual(reading.words[0].features, [
                "gender": .init(value: .specified(gender), realization: link),
                "number": .init(value: .specified("singular"), realization: link),
                "person": .init(value: .specified("third"), realization: link)
            ])
            let contributors = reading.morphemes.filter { occurrence in occurrence.spans.contains { $0.wordIndex == 0 } }
            XCTAssertEqual(contributors.map(\.id), ["possessor-instance"])
            XCTAssertEqual(contributors.map(\.spans), [[.init(wordIndex: 0, segments: 0..<1)]])
        }
    }

    func testPairwiseCompatibleBundlesCanFailForThreeOccurrences() throws {
        let morphemeIDs = ["prefix", "stem", "suffix"]
        let grammar = try Grammar(languageID: "toy", categories: ["case": ["nominative"], "number": ["singular"]],
                                  morphemes: morphemeIDs.map {
            .withLicensedBundles(id: $0, licensedBundles: [["case": "nominative"], ["number": "singular"]])
        })
        try [("prefix", "stem"), ("prefix", "suffix"), ("stem", "suffix")].forEach { first, second in
            let pair = try sharedWordReading([first, second], features: [
                "case": .init(value: .specified("nominative"), realization: .morpheme("\(first)-instance")),
                "number": .init(value: .specified("singular"), realization: .morpheme("\(second)-instance"))
            ])
            try grammar.validate(pair)
        }
        assertInvalid(try sharedWordReading(morphemeIDs), in: grammar, at: ["words", "0", "features"], reasonContains: "incompatible")
    }

    func testUnknownAndInapplicableValuesCannotClaimExpression() throws {
        let grammar = try toyGrammar()
        try [Feature.Value.unknown, .inapplicable].forEach { value in
            try [Feature.Realization.zero, .morpheme("stem-instance")].forEach { realization in
                let reading = try toyReading("ta", number: .init(value: value, realization: realization))
                assertInvalid(reading, in: grammar, at: ["words", "0", "features", "number", "realization"])
            }
        }
    }

    func testWelshDistinguishesContradictoryMissingAndUnlinkedValues() throws {
        let grammar = try welshGrammar()
        let contradictory = try welshReading(morphemeID: "poss.his", gender: .specified("feminine"))
        let unknown = try welshReading(morphemeID: "poss.his", gender: .unknown)
        let intact = try welshReading(morphemeID: "poss.his", gender: .specified("masculine"))
        var features = intact.words[0].features
        features["gender"] = nil
        let absent = replacingPossessorFeatures(in: intact, with: features)
        features["gender"] = .init(value: .specified("masculine"))
        let unlinked = replacingPossessorFeatures(in: intact, with: features)

        let genderPath = ["words", "0", "features", "gender"]
        assertInvalid(contradictory, in: grammar, at: genderPath + ["value"], reasonContains: "incompatible")
        assertInvalid(unknown, in: grammar, at: genderPath + ["value"], reasonContains: "incomplete")
        assertInvalid(absent, in: grammar, at: genderPath + ["value"], reasonContains: "incomplete")
        assertInvalid(unlinked, in: grammar, at: genderPath + ["realization"], reasonContains: "incomplete")
    }

    func testWelshRejectsAssertionsThatPreventCompletingALicensedBundle() throws {
        let grammar = try welshGrammar()
        let intact = try welshReading(morphemeID: "poss.his", gender: .specified("masculine"))
        let cases: [(Feature, String)] = [
            (.init(value: .specified("feminine")), "value"),
            (.init(value: .inapplicable), "value"),
            (.init(value: .specified("masculine"), realization: .zero), "realization")
        ]
        cases.forEach { feature, field in
            var features = intact.words[0].features
            features["gender"] = feature
            assertInvalid(replacingPossessorFeatures(in: intact, with: features), in: grammar,
                          at: ["words", "0", "features", "gender", field], reasonContains: "incompatible")
        }
    }

    func testZeroOvertUnknownInapplicableAndUnassertedExpressionStayDistinct() throws {
        let grammar = try toyGrammar()
        let singular = try toyReading("ta", number: .init(value: .specified("singular"), realization: .zero))
        let unasserted = try toyReading("ta", number: .init(value: .specified("singular")))
        let unknown = try toyReading("ta", number: .init(value: .unknown))
        let inapplicable = try toyReading("ta", number: .init(value: .inapplicable))
        let absent = try toyReading("ta")
        let plural = try toyReading("tas", number: .init(value: .specified("plural"), realization: .morpheme("suffix-instance")))

        try [singular, unasserted, unknown, inapplicable, absent, plural].forEach { try grammar.validate($0) }
        [unasserted, unknown, inapplicable, absent].forEach { reading in
            XCTAssertEqual(reading.phrase.forms, singular.phrase.forms)
            XCTAssertEqual(reading.morphemes, singular.morphemes)
            XCTAssertNotEqual(reading.words, singular.words)
        }
        XCTAssertEqual(singular.words[0].features["number"], .init(value: .specified("singular"), realization: .zero))
        XCTAssertEqual(unasserted.words[0].features["number"], .init(value: .specified("singular"), realization: .unasserted))
        XCTAssertEqual(unknown.words[0].features["number"], .init(value: .unknown, realization: .unasserted))
        XCTAssertEqual(inapplicable.words[0].features["number"], .init(value: .inapplicable, realization: .unasserted))
        XCTAssertNil(absent.words[0].features["number"])

        XCTAssertEqual(plural.words[0].features["number"], .init(value: .specified("plural"), realization: .morpheme("suffix-instance")))
        XCTAssertEqual(plural.morphemes.map(\.morphemeID), ["noun.ta", "number.plural"])
        XCTAssertEqual(plural.morphemes.map(\.spans), [
            [.init(wordIndex: 0, segments: 0..<2)], [.init(wordIndex: 0, segments: 2..<3)]
        ])
    }
}

private extension GrammaticalExpressionTests {
    typealias Feature = PreparedGrammaticalReading.Feature
    typealias Reading = PreparedGrammaticalReading

    func assertInvalid(
        _ reading: Reading, in grammar: Grammar, at path: [String], reasonContains: String? = nil,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try grammar.validate(reading), file: file, line: line) { error in
            let validationError = error as? Grammar.ValidationError
            XCTAssertEqual(validationError?.path, path, file: file, line: line)
            if let reasonContains {
                XCTAssertEqual(validationError?.reason.contains(reasonContains), true, file: file, line: line)
            }
        }
    }

    func replacingPossessorFeatures(in reading: Reading, with features: [String: Feature]) -> Reading {
        Reading(id: reading.id, languageID: reading.languageID, phrase: reading.phrase,
                words: [.withFeatures(id: "possessor", features: features), reading.words[1]], morphemes: reading.morphemes)
    }

    func sharedWordReading(_ morphemeIDs: [String], features: [String: Feature] = [:]) throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "toy", forms: ["form"], boundaries: [])
        return Reading(id: "toy", languageID: "toy", phrase: phrase, words: [.withFeatures(id: "word", features: features)],
                       morphemes: morphemeIDs.enumerated().map { index, id in
            .init(id: "\(id)-instance", morphemeID: id, grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: index..<(index + 1))])
        })
    }

    func toyGrammar() throws -> Grammar {
        try Grammar(languageID: "toy", categories: ["number": ["singular", "plural"]], morphemes: [
            .init(id: "noun.ta"), .withLicensedBundles(id: "number.plural", licensedBundles: [["number": "plural"]])
        ])
    }

    func toyReading(_ form: String, number: Feature? = nil) throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "toy", forms: [form], boundaries: [])
        let stem = Reading.MorphemeOccurrence(id: "stem-instance", morphemeID: "noun.ta", grammaticalWordID: "noun",
                                                spans: [.init(wordIndex: 0, segments: 0..<2)])
        let suffix = Reading.MorphemeOccurrence(id: "suffix-instance", morphemeID: "number.plural", grammaticalWordID: "noun",
                                                  spans: [.init(wordIndex: 0, segments: 2..<3)])
        return Reading(id: "toy", languageID: "toy", phrase: phrase,
                       words: [.withFeatures(id: "noun", features: number.map { ["number": $0] } ?? [:])],
                       morphemes: form == "ta" ? [stem] : [stem, suffix])
    }

    func welshGrammar() throws -> Grammar {
        try Grammar(languageID: "cy", categories: [
            "gender": ["feminine", "masculine"], "number": ["singular"], "person": ["third"]
        ], morphemes: [
            .init(id: "cat"),
            .withLicensedBundles(id: "poss.his", licensedBundles: [["gender": "masculine", "number": "singular", "person": "third"]]),
            .withLicensedBundles(id: "poss.her", licensedBundles: [["gender": "feminine", "number": "singular", "person": "third"]])
        ])
    }

    func welshReading(morphemeID: String, gender: Feature.Value) throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "possession", forms: ["ei", "cath"], boundaries: [.word])
        let link = Feature.Realization.morpheme("possessor-instance")
        return Reading(id: morphemeID, languageID: "cy", phrase: phrase, words: [
            .withFeatures(id: "possessor", features: [
                "gender": .init(value: gender, realization: gender == .unknown ? .unasserted : link),
                "number": .init(value: .specified("singular"), realization: link),
                "person": .init(value: .specified("third"), realization: link)
            ]),
            .init(id: "noun")
        ], morphemes: [
            .init(id: "possessor-instance", morphemeID: morphemeID, grammaticalWordID: "possessor",
                  spans: [.init(wordIndex: 0, segments: 0..<1)]),
            .init(id: "noun-instance", morphemeID: "cat", grammaticalWordID: "noun",
                  spans: [.init(wordIndex: 1, segments: 0..<3)])
        ])
    }
}
