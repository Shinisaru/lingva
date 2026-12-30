import LingvaKit
import XCTest

final class RealizationRuleTests: XCTestCase {
    func testDescriptionAndQueryCheckTheInventoryOfUnusedRules() throws {
        let language = try syntheticLanguage()
        let rules: [Rule] = [
            .init(id: "plural-marker", category: "number", value: "plural", expected: .overt(phonemeIDs: ["s"])),
            .init(id: "unused", category: "number", value: "singular", expected: .overt(phonemeIDs: ["s", "absent"]))
        ]
        let words = try syntheticWords(languageID: language.id, rules: rules)
        let sample = try reading(language, forms: ["token"], features: ["number": .init(value: .specified("plural"))],
                                 occurrences: [occurrence("body", "stem", [.init(wordIndex: 0, segments: 0..<3)])])
        let path = ["realizationRules", "unused", "expected", "phonemeIDs", "1"]
        XCTAssertThrowsError(try check(words, "plural-marker", in: sample, using: language)) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, path)
        }
        XCTAssertThrowsError(try LanguageDescription(language: language, words: words)) { error in
            switch error {
            case let LanguageConfigurationError.invalidField(id, field, _):
                XCTAssertEqual(id, language.id)
                XCTAssertEqual(field, ["description", "words"] + path)
            default:
                XCTFail("Expected an inventory diagnostic, got \(error)")
            }
        }
    }

    func testEnglishPluralSChecksCatsAndHatsIndependentlyOfOrder() throws {
        let ordered = try englishProfile()
        let unordered = try englishProfile(recordOrder: false)
        let profiles: [(Profile, WordStructure.Check.Outcome)] = [(ordered, .fits), (unordered, .insufficientInformation)]
        try profiles.forEach { profile, orderOutcome in
            try [("cat", "cats"), ("hat", "hats")].forEach { entryID, marked in
                try assertSuffix(profile, entryID: entryID, marked: marked, expected: "s", wrong: "z", value: "plural",
                                 orderOutcome: orderOutcome, featureOutcomeForBase: .conflicts)
            }
        }
    }

    func testFormOnlyOvertEvidenceCanConflictWithExpectedMorphemeIdentity() throws {
        let language = try syntheticLanguage(coda: ["s", "s"])
        let rules: [Rule] = [
            .init(id: "matching", category: "number", value: "plural", expected: .overt(phonemeIDs: ["s"], morphemeID: "marker")),
            .init(id: "different", category: "number", value: "plural", expected: .overt(phonemeIDs: ["s"], morphemeID: "homophone"))
        ]
        try ["marker", "homophone"].forEach { other in
            let form = WordForm(id: "form", features: ["number": linked("plural", to: "ending")], morphemes: [
                .init(id: "stem", morphemeID: "stem"), .init(id: "ending", morphemeID: "marker"),
                .init(id: "other", morphemeID: other)
            ])
            let entry = WordEntry(id: "entry", senses: [], forms: [form])
            let words = try syntheticWords(languageID: language.id, entries: [entry], rules: rules)
            let reference = Reading.Word.LexicalReference(entryID: entry.id, formID: form.id)
            let sample = try reading(language, forms: ["token"], reference: reference, occurrences: [
                occurrence("stem-token", "stem", [.init(wordIndex: 0, segments: 0..<1)]),
                occurrence("first-token", "marker", [.init(wordIndex: 0, segments: 1..<2)]),
                occurrence("other-token", other, [.init(wordIndex: 0, segments: 2..<3)])
            ])
            let mismatch = try check(words, "different", in: sample, using: language)
            XCTAssertEqual(mismatch.outcome, .conflicts)
            XCTAssertEqual(mismatch.reason, .morphemeMismatch)
            XCTAssertEqual(mismatch.target.form?.feature?.realization, .morpheme("ending"))
            XCTAssertNil(mismatch.target.occurrence.feature)
            XCTAssertEqual(mismatch.observed, .unlinkedOvert(.init(
                localID: "ending", morphemeID: "marker", path: ["entries", "0", "forms", "0", "morphemes", "1"]
            )))
            let match = try check(words, "matching", in: sample, using: language)
            XCTAssertEqual(match.outcome, .insufficientInformation)
            XCTAssertEqual(match.reason, .unlinkedOvert)
            XCTAssertEqual(match.observed, mismatch.observed)
        }
    }

    func testLavukaleveDualLChecksBothClusivityValues() throws {
        let profile = try lavukaleveProfile()
        try [("e", "el", "exclusive"), ("me", "mel", "inclusive")].forEach { entryID, marked, clusivity in
            try assertSuffix(profile, entryID: entryID, marked: marked, expected: "l", wrong: "n", value: "dual",
                             orderOutcome: .fits, featureOutcomeForBase: .notApplicable)
            let sample = try suffixReading(profile, entryID: entryID, formID: marked, feature: linked("dual", to: "ending-token"))
            let featureRule = try XCTUnwrap(profile.words.featureRules["value"])
            let evidence = try profile.words.checkFeatures(featureRule, on: "word", in: sample).requirement.evidence
            XCTAssertEqual(evidence.value, .specified(clusivity))
        }
    }

    func testM02RetainsLegacySwiftInitializerAndFactoryReferences() throws {
        let language = try syntheticLanguage()
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [])
        let makeWords = WordStructure.init
        let makeWithFeatures = WordStructure.withFeatureRules
        let words = try makeWords(grammar, [], [], [])
        XCTAssertEqual(words, try makeWithFeatures(grammar, [], [], [], []))
        XCTAssertTrue(words.realizationRules.isEmpty)
    }

    func testMarkerMaterialComesFromTheLinkedOccurrenceInPhraseOrder() throws {
        let language = try syntheticLanguage(coda: ["s", "z", "s"])
        let expected = ["s", "s", "z"]
        let rules = [
            Rule(id: "all", category: "number", value: "plural", expected: .overt(phonemeIDs: expected)),
            Rule(id: "short", category: "number", value: "plural", expected: .overt(phonemeIDs: ["s", "z"])),
            Rule(id: "reordered", category: "number", value: "plural", expected: .overt(phonemeIDs: ["z", "s", "s"]))
        ]
        let words = try syntheticWords(languageID: language.id, rules: rules)
        let spans: [Span] = [.init(wordIndex: 0, segments: 1..<2), .init(wordIndex: 0, segments: 3..<4),
                              .init(wordIndex: 1, segments: 2..<3)]
        let stem = occurrence("body", "stem", [
            .init(wordIndex: 0, segments: 0..<1), .init(wordIndex: 0, segments: 2..<3),
            .init(wordIndex: 1, segments: 0..<2), .init(wordIndex: 1, segments: 3..<4)
        ])
        let ending = occurrence("linked-token", "marker", Array(spans.reversed()))
        let sample = try reading(language, forms: ["token", "token"], features: ["number": linked("plural", to: ending.id)],
                                 occurrences: [stem, ending])
        let result = try check(words, "all", in: sample, using: language)
        XCTAssertEqual(result.outcome, .fits)
        try assertOvert(result, occurrenceID: ending.id, morphemeID: "marker", phonemeIDs: expected, spans: spans,
                        path: ["morphemes", "1"])
        try ["short", "reordered"].forEach {
            XCTAssertEqual(try check(words, $0, in: sample, using: language).outcome, .conflicts)
        }
    }

    func testMorphemeIdentityAndPhoneticOutputAreIndependentOfPhonemeMatching() throws {
        let language = try syntheticLanguage(coda: ["s", "s"])
        let ruleSet = try AllophonicRuleSet(rules: [.init(conditions: [], output: Phone("z"))])
        let phoneticVariant = try syntheticLanguage(coda: ["s", "s"], allophonicRules: ["s": ruleSet])
        let ordinaryForm = try XCTUnwrap(language.phonologicalForms["token"])
        let variantForm = try XCTUnwrap(phoneticVariant.phonologicalForms["token"])
        let ordinaryPronunciation = try language.phonology.realize(form: ordinaryForm)
        let alternatePronunciation = try phoneticVariant.phonology.realize(form: variantForm)
        XCTAssertNotEqual(ordinaryPronunciation, alternatePronunciation)
        XCTAssertEqual(alternatePronunciation.first?.coda, [.realized(Phone("z")), .realized(Phone("z"))])

        let rules: [Rule] = [
            .init(id: "sounds", category: "number", value: "plural", expected: .overt(phonemeIDs: ["s"])),
            .init(id: "identity", category: "number", value: "plural", expected: .overt(phonemeIDs: ["s"], morphemeID: "marker"))
        ]
        let words = try syntheticWords(languageID: language.id, rules: rules)
        let occurrences = [
            occurrence("body", "stem", [.init(wordIndex: 0, segments: 0..<1)]),
            occurrence("plural-token", "marker", [.init(wordIndex: 0, segments: 1..<2)]),
            occurrence("homophone-token", "homophone", [.init(wordIndex: 0, segments: 2..<3)])
        ]
        let plural = try reading(language, forms: ["token"], features: ["number": linked("plural", to: "plural-token")],
                                 occurrences: occurrences)
        let homophone = try reading(language, forms: ["token"], features: ["number": linked("plural", to: "homophone-token")],
                                    occurrences: occurrences)
        let matched = try check(words, "identity", in: plural, using: language)
        XCTAssertEqual(matched.outcome, .fits)
        XCTAssertEqual(matched.reason, .matches)
        XCTAssertEqual(matched, try check(words, "identity", in: plural, using: phoneticVariant))
        XCTAssertEqual(try check(words, "sounds", in: homophone, using: language).outcome, .fits)
        let wrongIdentity = try check(words, "identity", in: homophone, using: language)
        XCTAssertEqual(wrongIdentity.outcome, .conflicts)
        XCTAssertEqual(wrongIdentity.reason, .morphemeMismatch)
        try assertOvert(wrongIdentity, occurrenceID: "homophone-token", morphemeID: "homophone", phonemeIDs: ["s"],
                        spans: [.init(wordIndex: 0, segments: 2..<3)], path: ["morphemes", "2"])
    }

    func testOutOfScopeTakesPrecedenceOverUnresolvedConditions() throws {
        let language = try syntheticLanguage()
        let entries = [WordEntry(id: "inside", senses: [], forms: []), WordEntry(id: "outside", senses: [], forms: [])]
        let rule = Rule(id: "scoped", category: "number", value: "plural", entryIDs: ["inside"], when: ["case": "nom"],
                        expected: .overt(phonemeIDs: ["s"]))
        let words = try syntheticWords(languageID: language.id, entries: entries, rules: [rule])
        let rows: [(String?, [String: Feature], Check.Outcome, Check.Reason)] = [
            ("outside", [:], .notApplicable, .entryExcluded),
            ("inside", ["case": .init(value: .inapplicable)], .notApplicable, .conditionMismatch),
            ("inside", ["case": .init(value: .specified("acc")), "number": .init(value: .unknown)], .notApplicable, .conditionMismatch),
            ("inside", ["number": .init(value: .specified("singular"))], .notApplicable, .conditionMismatch),
            ("inside", ["number": linked("plural", to: "token")], .insufficientInformation, .unresolvedScope),
            (nil, ["case": .init(value: .specified("nom")), "number": linked("plural", to: "token")], .insufficientInformation, .unresolvedScope),
            ("inside", ["case": .init(value: .specified("nom")), "number": linked("plural", to: "token")], .fits, .matches)
        ]
        let parts = [occurrence("body", "stem", [.init(wordIndex: 0, segments: 0..<1)]),
                     occurrence("token", "marker", [.init(wordIndex: 0, segments: 1..<2)]),
                     occurrence("tail", "stem", [.init(wordIndex: 0, segments: 2..<3)])]
        try rows.forEach { entryID, features, expected, reason in
            let sample = try reading(language, forms: ["token"], reference: entryID.map { .init(entryID: $0) },
                                     features: features, occurrences: parts)
            let result = try check(words, rule.id, in: sample, using: language)
            XCTAssertEqual(result.entryID, entryID)
            XCTAssertEqual(result.outcome, expected)
            XCTAssertEqual(result.reason, reason)
            XCTAssertEqual(result.target.occurrence.feature, features["number"])
            XCTAssertEqual(result.conditions.map(\.evidence.endpoint.category), ["case", "number"])
            if expected != .fits { XCTAssertNil(result.observed) }
        }
    }

    func testRuleDeclarationsRejectInvalidAuthoredFields() throws {
        let language = try syntheticLanguage()
        let entry = WordEntry(id: "entry", senses: [], forms: [])
        let valid = Rule(id: "rule", category: "number", value: "plural", expected: .zero)
        let invalid: [([Rule], [String])] = [
            ([.init(id: "", category: "number", value: "plural", expected: .zero)], ["0", "id"]),
            ([valid, valid], ["1", "id"]),
            ([.init(id: "rule", category: "foreign", value: "plural", expected: .zero)], ["0", "category"]),
            ([.init(id: "rule", category: "number", value: "foreign", expected: .zero)], ["0", "value"]),
            ([.init(id: "rule", category: "number", value: "plural", entryIDs: ["missing"], expected: .zero)], ["0", "entryIDs"]),
            ([.init(id: "rule", category: "number", value: "plural", entryIDs: [], expected: .zero)], ["0", "entryIDs"]),
            ([.init(id: "rule", category: "number", value: "plural", when: ["foreign": "nom"], expected: .zero)], ["0", "when", "foreign"]),
            ([.init(id: "rule", category: "number", value: "plural", when: ["case": "foreign"], expected: .zero)], ["0", "when", "case"]),
            ([.init(id: "rule", category: "number", value: "plural", when: ["number": "singular"], expected: .zero)], ["0", "when", "number"]),
            ([.init(id: "rule", category: "number", value: "plural", expected: .overt(phonemeIDs: []))], ["0", "expected", "phonemeIDs"]),
            ([.init(id: "rule", category: "number", value: "plural", expected: .overt(phonemeIDs: ["s", ""]))], ["0", "expected", "phonemeIDs", "1"]),
            ([.init(id: "rule", category: "number", value: "plural",
                    expected: .overt(phonemeIDs: ["s"], morphemeID: "missing"))], ["0", "expected", "morphemeID"])
        ]
        try invalid.forEach { rules, field in
            XCTAssertThrowsError(try syntheticWords(languageID: language.id, entries: [entry], rules: rules)) {
                let expected = ["realizationRules"] + field
                let path = ($0 as? Grammar.ValidationError)?.path
                XCTAssertEqual(path, expected)
            }
        }
    }

    func testSheepSelectionSuppliesValueAndDoesNotInventRealization() throws {
        let language = try syntheticLanguage()
        let sheep = WordEntry.withParadigm(id: "sheep", senses: [], forms: [.init(id: "sheep")], cells: [
            .init(id: "sg", values: ["number": "singular"], formIDs: ["sheep"]),
            .init(id: "pl", values: ["number": "plural"], formIDs: ["sheep"])
        ])
        let rule = Rule(id: "sheep-plural", category: "number", value: "plural", entryIDs: ["sheep"],
                        expected: .overt(phonemeIDs: ["s"]))
        let words = try syntheticWords(languageID: language.id, entries: [sheep], rules: [rule])
        let parts = [occurrence("body", "stem", [.init(wordIndex: 0, segments: 0..<3)])]
        let bare = try reading(language, forms: ["token"], reference: .init(entryID: "sheep", formID: "sheep"), occurrences: parts)
        let report = try words.inspectParadigm(on: "word", in: bare)
        XCTAssertEqual(Set(report.candidates.map(\.id)), ["sg", "pl"])
        XCTAssertNil(report.selectedCell)
        let bareCheck = try check(words, rule.id, in: bare, using: language)
        XCTAssertEqual(bareCheck.outcome, .insufficientInformation)
        XCTAssertEqual(bareCheck.reason, .unresolvedScope)
        XCTAssertNil(bareCheck.target.occurrence.feature)
        XCTAssertNil(bareCheck.target.cell)
        XCTAssertNil(bareCheck.observed)

        let selected = try reading(language, forms: ["token"], reference: .selectingCell(entryID: "sheep", cellID: "pl", formID: "sheep"),
                                   features: ["number": .init(value: .unknown)], occurrences: parts)
        let selectedCheck = try check(words, rule.id, in: selected, using: language)
        XCTAssertEqual(selectedCheck.outcome, .insufficientInformation)
        XCTAssertEqual(selectedCheck.reason, .unresolvedExpression)
        XCTAssertEqual(selectedCheck.entryID, "sheep")
        XCTAssertEqual(selectedCheck.cellID, "pl")
        XCTAssertEqual(selectedCheck.formID, "sheep")
        XCTAssertEqual(selectedCheck.target.value, .specified("plural"))
        XCTAssertEqual(selectedCheck.target.occurrence.feature?.value, .unknown)
        XCTAssertEqual(selectedCheck.target.form?.path, ["entries", "0", "forms", "0", "features", "number"])
        XCTAssertEqual(selectedCheck.target.cell?.path, ["entries", "0", "paradigm", "1", "values", "number"])
        XCTAssertEqual(selectedCheck.observed, .unresolved)
    }

    func testValidationStillRejectsMissingBundleLinksAndUncoveredSegments() throws {
        let profile = try lavukaleveProfile()
        let illFormed: [(Feature?, String)] = [
            (linked("more-than-two", to: "ending-token"), "value"),
            (linked("dual", to: "stem-token"), "realization"),
            (.init(value: .specified("dual")), "realization"),
            (.init(value: .unknown), "value"),
            (nil, "value")
        ]
        try illFormed.forEach { feature, field in
            let sample = try suffixReading(profile, entryID: "e", formID: "el", feature: feature)
            XCTAssertThrowsError(try check(profile.words, "exponent", in: sample, using: profile.matching)) {
                XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["words", "0", "features", "number", field])
            }
        }
        let language = try syntheticLanguage()
        let rule = Rule(id: "rule", category: "number", value: "plural", expected: .zero)
        let words = try syntheticWords(languageID: language.id, rules: [rule])
        let invalid = try reading(language, forms: ["token"], features: ["number": .init(value: .specified("singular"))],
                                  occurrences: [occurrence("body", "stem", [.init(wordIndex: 0, segments: 0..<2)])])
        XCTAssertThrowsError(try check(words, rule.id, in: invalid, using: language)) {
            XCTAssertEqual(($0 as? AnalyzedPhonologicalPhrase.ValidationError)?.path, ["forms", "0", "segments", "2"])
        }
        let badLink = try reading(language, forms: ["token"], features: ["number": linked("plural", to: "missing")],
                                  occurrences: [occurrence("body", "stem", [.init(wordIndex: 0, segments: 0..<3)])])
        XCTAssertThrowsError(try check(words, rule.id, in: badLink, using: language)) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["words", "0", "features", "number", "realization"])
        }
    }

    func testVarietiesCanReuseLocalIDsAndCannotQueryEachOthersReadings() throws {
        let first = try syntheticLanguage(id: "first")
        let other = try syntheticLanguage(id: "other")
        let rule = Rule(id: "plural-marker", category: "number", value: "plural", expected: .overt(phonemeIDs: ["s"]))
        let firstWords = try syntheticWords(languageID: first.id, rules: [rule])
        let otherWords = try syntheticWords(languageID: other.id, rules: [rule])
        let parts = [occurrence("stem-token", "stem", [.init(wordIndex: 0, segments: 0..<1)]),
                     occurrence("marker-token", "marker", [.init(wordIndex: 0, segments: 1..<2)]),
                     occurrence("tail", "stem", [.init(wordIndex: 0, segments: 2..<3)])]
        let features = ["number": linked("plural", to: "marker-token")]
        let firstReading = try reading(first, forms: ["token"], features: features, occurrences: parts)
        let otherReading = try reading(other, forms: ["token"], features: features, occurrences: parts)
        XCTAssertEqual(try check(firstWords, rule.id, in: firstReading, using: first).outcome, .fits)
        XCTAssertEqual(try check(otherWords, rule.id, in: otherReading, using: other).outcome, .fits)
        XCTAssertThrowsError(try check(firstWords, rule.id, in: firstReading, using: other)) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["languageID"])
        }
        XCTAssertThrowsError(try check(firstWords, rule.id, in: otherReading, using: first)) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["languageID"])
        }
        XCTAssertThrowsError(try LanguageDescription(language: other, words: firstWords)) { error in
            switch error {
            case let LanguageConfigurationError.invalidField(id, field, _):
                XCTAssertEqual(id, other.id)
                XCTAssertEqual(field, ["description", "words", "grammar"])
            default:
                XCTFail("Expected a variety diagnostic, got \(error)")
            }
        }
    }

    func testZeroAndFormOnlyOvertEvidenceStayDistinctFromOmission() throws {
        let language = try syntheticLanguage()
        let overtForm = WordForm(id: "overt", features: ["number": linked("plural", to: "ending")], morphemes: [
            .init(id: "body", morphemeID: "stem"), .init(id: "ending", morphemeID: "marker"), .init(id: "other", morphemeID: "marker")
        ])
        let zeroForm = WordForm(id: "zero", features: ["number": .init(value: .specified("plural"), realization: .zero)])
        let rules: [Rule] = [
            .init(id: "zero", category: "number", value: "plural", expected: .zero),
            .init(id: "overt", category: "number", value: "plural", expected: .overt(phonemeIDs: ["s"]))
        ]
        let words = try syntheticWords(languageID: language.id, entries: [.init(id: "entry", senses: [], forms: [zeroForm, overtForm])],
                                       rules: rules)
        let stem = [occurrence("body-token", "stem", [.init(wordIndex: 0, segments: 0..<3)])]
        let zero = Feature(value: .specified("plural"), realization: .zero)
        let formZero = try reading(language, forms: ["token"], reference: .init(entryID: "entry", formID: "zero"), occurrences: stem)
        let occurrenceZero = try reading(language, forms: ["token"], features: ["number": zero], occurrences: stem)
        let unasserted = try reading(language, forms: ["token"], features: ["number": .init(value: .specified("plural"))], occurrences: stem)
        let parts = [occurrence("body-token", "stem", [.init(wordIndex: 0, segments: 0..<1)]),
                     occurrence("s-token", "marker", [.init(wordIndex: 0, segments: 1..<2)]),
                     occurrence("z-token", "marker", [.init(wordIndex: 0, segments: 2..<3)])]
        let reference = Reading.Word.LexicalReference(entryID: "entry", formID: "overt")
        let formOnly = try reading(language, forms: ["token"], reference: reference, occurrences: parts)
        try [formZero, occurrenceZero].forEach { sample in
            XCTAssertEqual(try check(words, "zero", in: sample, using: language).outcome, .fits)
            let overt = try check(words, "overt", in: sample, using: language)
            XCTAssertEqual(overt.outcome, .conflicts)
            XCTAssertEqual(overt.reason, .expressionMismatch)
            XCTAssertEqual(overt.observed, .zero)
            XCTAssertEqual(overt.target.form?.feature ?? overt.target.occurrence.feature, zero)
        }
        let unresolved = try check(words, "zero", in: unasserted, using: language)
        XCTAssertEqual(unresolved.outcome, .insufficientInformation)
        XCTAssertEqual(unresolved.observed, .unresolved)
        XCTAssertEqual(try check(words, "zero", in: formOnly, using: language).outcome, .conflicts)
        let formOnlyOvert = try check(words, "overt", in: formOnly, using: language)
        XCTAssertEqual(formOnlyOvert.outcome, .insufficientInformation)
        XCTAssertEqual(formOnlyOvert.reason, .unlinkedOvert)
        XCTAssertEqual(formOnlyOvert.observed, .unlinkedOvert(.init(
            localID: "ending", morphemeID: "marker", path: ["entries", "0", "forms", "1", "morphemes", "1"]
        )))
        XCTAssertEqual(formOnlyOvert.target.form?.feature?.realization, .morpheme("ending"))
        XCTAssertNil(formOnlyOvert.target.occurrence.feature)

        let towardS = try reading(language, forms: ["token"], reference: reference, features: ["number": linked("plural", to: "s-token")],
                                  occurrences: parts)
        let towardZ = try reading(language, forms: ["token"], reference: reference, features: ["number": linked("plural", to: "z-token")],
                                  occurrences: parts)
        XCTAssertEqual(try check(words, "overt", in: towardS, using: language).outcome, .fits)
        let linkedToZ = try check(words, "overt", in: towardZ, using: language)
        XCTAssertEqual(linkedToZ.outcome, .conflicts)
        XCTAssertEqual(linkedToZ.reason, .phonemeMismatch)
        try assertOvert(linkedToZ, occurrenceID: "z-token", morphemeID: "marker", phonemeIDs: ["z"],
                        spans: [.init(wordIndex: 0, segments: 2..<3)], path: ["morphemes", "2"])

        let contradiction = try reading(language, forms: ["token"], reference: .init(entryID: "entry", formID: "zero"),
                                        features: ["number": linked("plural", to: "body-token")], occurrences: stem)
        XCTAssertThrowsError(try check(words, "zero", in: contradiction, using: language)) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["words", "0", "features", "number", "realization"])
        }
    }
}

private extension RealizationRuleTests {
    struct Pair {
        let base: String
        let coda: [String]
        let features: [String: Feature]
        let marked: String
        let nucleus: String
        let onset: [String]
    }

    struct Profile {
        let contrary: Language
        let markerID: String
        let matching: Language
        let words: WordStructure
    }

    typealias Check = WordStructure.RealizationCheck
    typealias Feature = PreparedGrammaticalReading.Feature
    typealias Reading = PreparedGrammaticalReading
    typealias Rule = WordStructure.RealizationRule
    typealias Span = PreparedGrammaticalReading.Span

    func assertOvert(
        _ result: Check, occurrenceID: String, morphemeID: String, phonemeIDs: [String], spans: [Span], path: [String],
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        switch try XCTUnwrap(result.observed, file: file, line: line) {
        case let .overt(evidence):
            XCTAssertEqual(evidence.occurrenceID, occurrenceID, file: file, line: line)
            XCTAssertEqual(evidence.morphemeID, morphemeID, file: file, line: line)
            XCTAssertEqual(evidence.phonemeIDs, phonemeIDs, file: file, line: line)
            XCTAssertEqual(evidence.spans, spans, file: file, line: line)
            XCTAssertEqual(evidence.path, path, file: file, line: line)
        default:
            XCTFail("Expected overt evidence", file: file, line: line)
        }
    }

    func assertSuffix(
        _ profile: Profile, entryID: String, marked: String, expected: String, wrong: String, value: String,
        orderOutcome: WordStructure.Check.Outcome, featureOutcomeForBase: WordStructure.FeatureCheck.Outcome
    ) throws {
        let featureRule = try XCTUnwrap(profile.words.featureRules["value"])
        let sample = try suffixReading(profile, entryID: entryID, formID: marked, feature: linked(value, to: "ending-token"))
        XCTAssertEqual(try profile.words.check(entryID: entryID, formID: marked, patternID: entryID).outcome, orderOutcome)
        XCTAssertEqual(try profile.words.checkFeatures(featureRule, on: "word", in: sample).outcome, .fits)
        let result = try check(profile.words, "exponent", in: sample, using: profile.matching)
        let contrary = try check(profile.words, "exponent", in: sample, using: profile.contrary)
        XCTAssertEqual(result.outcome, .fits, marked)
        XCTAssertEqual(result.expected, .overt(phonemeIDs: [expected], morphemeID: profile.markerID))
        XCTAssertEqual(result.ruleID, "exponent")
        XCTAssertEqual(result.rulePath, ["realizationRules", "exponent"])
        XCTAssertEqual(result.wordID, "word")
        XCTAssertEqual(result.entryID, entryID)
        XCTAssertEqual(result.formID, marked)
        XCTAssertEqual(contrary.outcome, .conflicts, marked)
        XCTAssertEqual(result.target, contrary.target)
        XCTAssertEqual(result.target.occurrence.path, ["words", "0", "features", "number"])
        XCTAssertEqual(result.target.occurrence.feature?.realization, .morpheme("ending-token"))
        XCTAssertEqual(result.target.form?.feature?.realization, .morpheme("ending"))
        let spans = try XCTUnwrap(sample.morphemes.last?.spans)
        try assertOvert(result, occurrenceID: "ending-token", morphemeID: profile.markerID, phonemeIDs: [expected],
                        spans: spans, path: ["morphemes", "1"])
        try assertOvert(contrary, occurrenceID: "ending-token", morphemeID: profile.markerID, phonemeIDs: [wrong],
                        spans: spans, path: ["morphemes", "1"])

        let base = try suffixReading(profile, entryID: entryID, formID: entryID, marked: false)
        XCTAssertEqual(try profile.words.check(entryID: entryID, formID: entryID, patternID: entryID).outcome, .notApplicable)
        XCTAssertEqual(try profile.words.checkFeatures(featureRule, on: "word", in: base).outcome, featureOutcomeForBase)
        let outOfScope = try check(profile.words, "exponent", in: base, using: profile.matching)
        XCTAssertEqual(outOfScope.outcome, .notApplicable)
        XCTAssertNil(outOfScope.observed)
    }

    func check(_ words: WordStructure, _ ruleID: String, in sample: Reading, using language: Language) throws -> Check {
        try words.checkRealization(ruleID: ruleID, on: "word", in: sample, using: language)
    }

    func englishProfile(recordOrder: Bool = true) throws -> Profile {
        try suffixProfile(
            id: "english", pairs: [
                .init(base: "cat", coda: ["t"], features: [:], marked: "cats", nucleus: "æ", onset: ["k"]),
                .init(base: "hat", coda: ["t"], features: [:], marked: "hats", nucleus: "æ", onset: ["h"])
            ], markerID: "plural-suffix", marker: "s", contrary: "z", markedValue: "plural", baseValue: "singular",
            featureRule: .init(id: "value", require: "number", allowedValues: ["plural"]), recordOrder: recordOrder
        )
    }

    func language(id: String, syllables: [String: Syllable], inventory: Set<String>,
                  allophonicRules: [String: AllophonicRuleSet] = [:]) throws -> Language {
        // These fixtures compare segment IDs. Their phonetic properties only make the syllables well-formed.
        let nuclei = Set(syllables.values.flatMap(\.nucleus))
        let phonemes = Dictionary(uniqueKeysWithValues: inventory.map { id in
            let kind: Phoneme.Kind = nuclei.contains(id)
                ? .vowel(.init(initialQuality: .init(height: .open, backness: .central, rounding: .unrounded, tongueRoot: .unmarked)))
                : .consonant(.init(manner: .stop, primaryPlace: .alveolar, additionalPrimaryPlaces: [], secondaryArticulations: [],
                                   airstream: .pulmonicEgressive, aspiration: .unaspirated))
            return (id, Phoneme(id: id, kind: kind, phonation: .modal, nasality: .oral, quantity: .unmarked))
        })
        let forms = try syllables.map { id, syllable in (id, try PhonologicalForm(id: id, syllables: [syllable])) }
        return try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms),
                            phonology: Phonology(allophonicRules: allophonicRules, phonemes: phonemes))
    }

    func lavukaleveProfile() throws -> Profile {
        // Cysouw, WALS chapter 39, §1.5, example 4, citing Terrill (2003), p. 170.
        try suffixProfile(
            id: "lavukaleve", pairs: [
                .init(base: "e", coda: [], features: ["clusivity": .init(value: .specified("exclusive"))], marked: "el", nucleus: "e", onset: []),
                .init(base: "me", coda: [], features: ["clusivity": .init(value: .specified("inclusive"))], marked: "mel", nucleus: "e", onset: ["m"])
            ], markerID: "dual-l", marker: "l", contrary: "n", markedValue: "dual", baseValue: "more-than-two",
            categories: ["clusivity": ["inclusive", "exclusive"]], featureRule: .init(id: "value", when: ["number": ["dual"]], require: "clusivity")
        )
    }

    func linked(_ value: String, to id: String) -> Feature {
        .init(value: .specified(value), realization: .morpheme(id))
    }

    func occurrence(_ id: String, _ morphemeID: String, _ spans: [Span]) -> Reading.MorphemeOccurrence {
        .init(id: id, morphemeID: morphemeID, grammaticalWordID: "word", spans: spans)
    }

    func reading(
        _ language: Language, forms: [String], reference: Reading.Word.LexicalReference? = nil, features: [String: Feature] = [:],
        occurrences: [Reading.MorphemeOccurrence]
    ) throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "phrase", forms: forms, boundaries: Array(repeating: .word, count: forms.count - 1))
        let word: Reading.Word = reference.map { .withLexicalReference(id: "word", reference: $0, features: features) }
            ?? .withFeatures(id: "word", features: features)
        return Reading(id: "reading", languageID: language.id, phrase: phrase, words: [word], morphemes: occurrences)
    }

    func suffixLanguage(id: String, pairs: [Pair], suffix: String, inventory: Set<String>) throws -> Language {
        let syllables = try pairs.flatMap { pair in
            try [(pair.base, Syllable(coda: pair.coda, nucleus: [pair.nucleus], onset: pair.onset, stress: .unannotated)),
                 (pair.marked, Syllable(coda: pair.coda + [suffix], nucleus: [pair.nucleus], onset: pair.onset, stress: .unannotated))]
        }
        return try language(id: id, syllables: Dictionary(uniqueKeysWithValues: syllables), inventory: inventory)
    }

    func suffixProfile(
        id: String, pairs: [Pair], markerID: String, marker: String, contrary: String, markedValue: String, baseValue: String,
        categories: [String: Set<String>] = [:], featureRule: WordStructure.FeatureRule, recordOrder: Bool = true
    ) throws -> Profile {
        let local = categories.merging(["number": [baseValue, markedValue]]) { _, number in number }
        let markerMorpheme = Grammar.Morpheme.withLicensedBundles(id: markerID, licensedBundles: [["number": markedValue]])
        let grammar = try Grammar(languageID: id, categories: local, morphemes: pairs.map { .init(id: $0.base) } + [markerMorpheme])
        let entries = pairs.map { pair in
            let stem = WordForm.Morpheme(id: "stem", morphemeID: pair.base)
            let baseFeatures = pair.features.merging(["number": .init(value: .specified(baseValue))]) { _, number in number }
            let markedFeatures = pair.features.merging(["number": linked(markedValue, to: "ending")]) { _, number in number }
            let base = WordForm(id: pair.base, features: baseFeatures, morphemes: [stem], order: ["stem"], phonologicalFormIDs: [pair.base])
            let marked = WordForm(id: pair.marked, features: markedFeatures, morphemes: [stem, .init(id: "ending", morphemeID: markerID)],
                                  order: recordOrder ? ["stem", "ending"] : nil, phonologicalFormIDs: [pair.marked])
            return WordEntry(id: pair.base, senses: [], forms: [base, marked])
        }
        let patterns = pairs.map {
            WordStructure.Pattern(id: $0.base, order: .before($0.base, markerID), entryIDs: [$0.base], when: ["number": markedValue])
        }
        let rule = Rule(id: "exponent", category: "number", value: markedValue, entryIDs: Set(entries.map(\.id)),
                        expected: .overt(phonemeIDs: [marker], morphemeID: markerID))
        let words = try WordStructure.withRealizationRules(grammar: grammar, entries: entries, patterns: patterns,
                                                           featureRules: [featureRule], realizationRules: [rule])
        let inventory = Set(pairs.flatMap { $0.onset + [$0.nucleus] + $0.coda } + [marker, contrary])
        return try Profile(contrary: suffixLanguage(id: id, pairs: pairs, suffix: contrary, inventory: inventory), markerID: markerID,
                           matching: suffixLanguage(id: id, pairs: pairs, suffix: marker, inventory: inventory), words: words)
    }

    func suffixReading(
        _ profile: Profile, entryID: String, formID: String, feature: Feature? = nil, marked: Bool = true
    ) throws -> Reading {
        let language = profile.matching
        let form = try XCTUnwrap(language.phonologicalForms[formID])
        let count = form.syllables.reduce(0) { $0 + $1.onset.count + $1.nucleus.count + $1.coda.count }
        let stemEnd = marked ? count - 1 : count
        let stem = occurrence("stem-token", entryID, [.init(wordIndex: 0, segments: 0..<stemEnd)])
        let ending = occurrence("ending-token", profile.markerID, [.init(wordIndex: 0, segments: stemEnd..<count)])
        return try reading(language, forms: [formID], reference: .init(entryID: entryID, formID: formID),
                           features: feature.map { ["number": $0] } ?? [:], occurrences: marked ? [stem, ending] : [stem])
    }

    func syntheticLanguage(
        id: String = "fixture", coda: [String] = ["s", "z"], allophonicRules: [String: AllophonicRuleSet] = [:]
    ) throws -> Language {
        try language(id: id, syllables: ["token": .init(coda: coda, nucleus: ["a"], stress: .unannotated)],
                     inventory: Set(coda + ["a", "s", "z"]), allophonicRules: allophonicRules)
    }

    func syntheticWords(languageID: String, entries: [WordEntry] = [], rules: [Rule]) throws -> WordStructure {
        let grammar = try Grammar(languageID: languageID, categories: ["number": ["plural", "singular"], "case": ["nom", "acc"]],
                                  morphemes: [.init(id: "stem"), .init(id: "marker"), .init(id: "homophone")])
        return try .withRealizationRules(grammar: grammar, entries: entries, realizationRules: rules)
    }
}
