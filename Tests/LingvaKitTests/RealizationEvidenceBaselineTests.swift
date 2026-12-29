import LingvaKit
import XCTest

final class RealizationEvidenceBaselineTests: XCTestCase {
    func testEnglishPluralChecksFitWithEitherSuppliedMarkerSegment() throws {
        let markerID = "plural-suffix"
        let profile = try englishProfile()
        let rule = try XCTUnwrap(profile.words.featureRules["plural-value"])

        try [("cat", "cats"), ("hat", "hats")].forEach { singularID, pluralID in
            let entry = try XCTUnwrap(profile.words.entries.first { $0.id == singularID })
            let plural = try XCTUnwrap(entry.forms.first { $0.id == pluralID })
            let sample = try reading(
                plural, entryID: entry.id, language: profile.matching,
                markerID: markerID, number: .init(value: .specified("plural"), realization: .morpheme("ending-token"))
            )

            let order = try checkOrder(profile.words, entryID: entry.id, formID: plural.id)
            XCTAssertEqual(order.outcome, .fits, plural.id)
            let value = try profile.words.checkFeatures(rule, on: "word", in: sample)
            XCTAssertEqual(value.outcome, .fits, plural.id)
            XCTAssertEqual(value.requirement.evidence.form?.feature?.realization, .morpheme("ending"), plural.id)
            XCTAssertEqual(value.requirement.evidence.occurrence.feature?.realization, .morpheme("ending-token"), plural.id)
            try assertMarkerContrast(profile, reading: sample, expected: "s", contrary: "z")

            let singular = try XCTUnwrap(entry.forms.first { $0.id == singularID })
            let singularReading = try reading(singular, entryID: entry.id, language: profile.matching)
            XCTAssertEqual(try checkOrder(profile.words, entryID: entry.id, formID: singular.id).outcome, .notApplicable)
            let singularValue = try profile.words.checkFeatures(rule, on: "word", in: singularReading)
            XCTAssertEqual(singularValue.outcome, .conflicts, singular.id)
            XCTAssertEqual(singularValue.requirement.evidence.value, .specified("singular"), singular.id)
        }
    }

    func testLavukaleveDualMarkerIsIndependentOfClusivityAndScope() throws {
        let profile = try lavukaleveProfile()
        let rule = try XCTUnwrap(profile.words.featureRules["dual-clusivity"])
        let rows = [("e", "el", "exclusive"), ("me", "mel", "inclusive")]

        try rows.forEach { baseID, dualID, clusivity in
            let entry = try XCTUnwrap(profile.words.entries.first { $0.id == baseID })
            let dual = try XCTUnwrap(entry.forms.first { $0.id == dualID })
            let dualReading = try reading(
                dual, entryID: entry.id, language: profile.matching,
                markerID: "dual-l", number: .init(value: .specified("dual"), realization: .morpheme("ending-token"))
            )

            XCTAssertEqual(try checkOrder(profile.words, entryID: entry.id, formID: dual.id).outcome, .fits, dualID)
            let dualCheck = try profile.words.checkFeatures(rule, on: "word", in: dualReading)
            let dualCondition = try XCTUnwrap(dualCheck.conditions.first)
            XCTAssertEqual(dualCheck.outcome, .fits, dualID)
            XCTAssertEqual(dualCondition.evidence.value, .specified("dual"), dualID)
            XCTAssertEqual(dualCondition.evidence.form?.feature?.realization, .morpheme("ending"), dualID)
            XCTAssertEqual(dualCondition.evidence.occurrence.feature?.realization, .morpheme("ending-token"), dualID)
            XCTAssertEqual(dualCheck.requirement.evidence.value, .specified(clusivity), dualID)
            XCTAssertEqual(dualCheck.requirement.evidence.form?.feature?.realization, .unasserted, dualID)
            try assertMarkerContrast(profile, reading: dualReading, expected: "l", contrary: "n")

            let base = try XCTUnwrap(entry.forms.first { $0.id == baseID })
            let baseReading = try reading(base, entryID: entry.id, language: profile.matching)
            XCTAssertEqual(try checkOrder(profile.words, entryID: entry.id, formID: baseID).outcome, .notApplicable)
            let baseCheck = try profile.words.checkFeatures(rule, on: "word", in: baseReading)
            XCTAssertEqual(baseCheck.outcome, .notApplicable, baseID)
            XCTAssertEqual(baseCheck.conditions.first?.evidence.value, .specified("more-than-two"), baseID)
            XCTAssertEqual(baseCheck.conditions.first?.evidence.form?.feature?.realization, .unasserted, baseID)
            XCTAssertEqual(baseCheck.requirement.evidence.value, .specified(clusivity), baseID)
            let baseProjection = try profile.words.project(baseReading, in: profile.matching)
            XCTAssertEqual(baseProjection.morphemeOccurrenceIDs, ["stem-token"], baseID)
        }
    }

    func testLavukaleveExactBundleRejectsContraryOrIncompleteMarkerClaims() throws {
        let profile = try lavukaleveProfile()
        let rule = try XCTUnwrap(profile.words.featureRules["dual-clusivity"])
        let entry = try XCTUnwrap(profile.words.entries.first { $0.id == "e" })
        let dual = try XCTUnwrap(entry.forms.first { $0.id == "el" })
        let rows: [(String, Feature?, String)] = [
            ("contrary-value", .init(value: .specified("more-than-two"), realization: .morpheme("ending-token")), "value"),
            ("contrary-owner", .init(value: .specified("dual"), realization: .morpheme("stem-token")), "realization"),
            ("unasserted-owner", .init(value: .specified("dual")), "realization"),
            ("unknown-value", .init(value: .unknown), "value"),
            ("omitted-value", nil, "value")
        ]
        try rows.forEach { id, number, field in
            let sample = try reading(dual, entryID: entry.id, language: profile.matching, markerID: "dual-l", number: number)
            XCTAssertThrowsError(try profile.words.checkFeatures(rule, on: "word", in: sample), id) {
                XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["words", "0", "features", "number", field], id)
                XCTAssertTrue(($0 as? Grammar.ValidationError)?.reason.contains("ending-token") == true, id)
            }
        }
    }

    func testMissingAndUnknownEvidenceStayDistinctFromZeroAndUnassertedExpression() throws {
        let profile = try englishProfile()
        let rule = try XCTUnwrap(profile.words.featureRules["plural-value"])
        let stem = WordForm.Morpheme(id: "stem", morphemeID: "cat")
        // These stem-only readings are synthetic controls, not additional English plural forms.
        let rows: [(String, Feature?, [WordForm.Morpheme]?, WordStructure.Check.Outcome, WordStructure.FeatureCheck.Outcome)] = [
            ("no-analysis", .init(value: .specified("plural")), nil, .insufficientInformation, .fits),
            ("unasserted", .init(value: .specified("plural")), [stem], .notApplicable, .fits),
            ("explicit-zero", .init(value: .specified("plural"), realization: .zero), [stem], .notApplicable, .fits),
            ("unknown-number", .init(value: .unknown), nil, .insufficientInformation, .insufficientInformation),
            ("omitted-number", nil, nil, .insufficientInformation, .insufficientInformation)
        ]
        let forms = rows.map { id, number, morphemes, _, _ in
            WordForm(id: id, features: numberFeatures(number), morphemes: morphemes, phonologicalFormIDs: ["cat"])
        }
        let words = try WordStructure(grammar: profile.words.grammar, entries: [.init(id: "cat", senses: [], forms: forms)],
                                      patterns: profile.words.patterns.filter { $0.id == "cat-before-marker" })

        try zip(forms, rows).forEach { form, row in
            let (id, number, _, orderOutcome, featureOutcome) = row
            let sample = try reading(form, entryID: "cat", language: profile.matching, number: number)
            XCTAssertEqual(try checkOrder(words, entryID: "cat", formID: id).outcome, orderOutcome, id)
            let value = try words.checkFeatures(rule, on: "word", in: sample)
            XCTAssertEqual(value.outcome, featureOutcome, id)
            XCTAssertEqual(value.requirement.evidence.form?.feature, number, id)
            XCTAssertEqual(value.requirement.evidence.occurrence.feature, number, id)
            let projection = try words.project(sample, in: profile.matching)
            XCTAssertEqual(projection.morphemeOccurrenceIDs, ["stem-token"], id)
            XCTAssertEqual(projection.reading.words.first?.features["number"], number, id)
        }
    }

    func testOvertMarkerRemainsInspectableWithUnrecordedFormOrder() throws {
        let profile = try englishProfile()
        let rule = try XCTUnwrap(profile.words.featureRules["plural-value"])
        let pattern = try XCTUnwrap(profile.words.patterns.first { $0.id == "cat-before-marker" })
        let entry = try XCTUnwrap(profile.words.entries.first { $0.id == "cat" })
        let cats = try XCTUnwrap(entry.forms.first { $0.id == "cats" })
        let unordered = WordForm(id: cats.id, features: cats.features, morphemes: cats.morphemes,
                                 phonologicalFormIDs: cats.phonologicalFormIDs)
        let words = try WordStructure(grammar: profile.words.grammar, entries: [.init(id: entry.id, senses: [], forms: [unordered])],
                                      patterns: [pattern])
        let sample = try reading(
            unordered, entryID: entry.id, language: profile.matching,
            markerID: "plural-suffix", number: .init(value: .specified("plural"), realization: .morpheme("ending-token"))
        )

        XCTAssertEqual(try checkOrder(words, entryID: entry.id, formID: unordered.id).outcome, .insufficientInformation)
        XCTAssertEqual(try words.checkFeatures(rule, on: "word", in: sample).outcome, .fits)
        let projection = try words.project(sample, in: profile.matching)
        XCTAssertEqual(try markerSegments(in: projection, language: profile.matching), ["s"])
    }
}

private extension RealizationEvidenceBaselineTests {
    struct FormPair {
        let base: String
        let coda: [String]
        let extraFeatures: [String: Feature]
        let marked: String
        let nucleus: String
        let onset: [String]
    }

    struct Profile {
        let contrary: Language
        let matching: Language
        let words: WordStructure
    }

    typealias Feature = PreparedGrammaticalReading.Feature
    typealias Reading = PreparedGrammaticalReading

    func assertMarkerContrast(
        _ profile: Profile, reading: Reading, expected: String, contrary: String,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let matching = try profile.words.project(reading, in: profile.matching)
        let changed = try profile.words.project(reading, in: profile.contrary)
        XCTAssertEqual(matching, changed, reading.id, file: file, line: line)
        XCTAssertEqual(try markerSegments(in: matching, language: profile.matching), [expected], reading.id, file: file, line: line)
        XCTAssertEqual(try markerSegments(in: changed, language: profile.contrary), [contrary], reading.id, file: file, line: line)
    }

    func checkOrder(_ words: WordStructure, entryID: String, formID: String) throws -> WordStructure.Check {
        try words.check(entryID: entryID, formID: formID, patternID: "\(entryID)-before-marker")
    }

    func englishProfile() throws -> Profile {
        try profile(
            id: "english-plural-profile", pairs: [
                .init(base: "cat", coda: ["t"], extraFeatures: [:], marked: "cats", nucleus: "æ", onset: ["k"]),
                .init(base: "hat", coda: ["t"], extraFeatures: [:], marked: "hats", nucleus: "æ", onset: ["h"])
            ], markerID: "plural-suffix", marker: "s", contrary: "z", targetValue: "plural", baseValue: "singular",
            rule: .init(id: "plural-value", require: "number", allowedValues: ["plural"])
        )
    }

    func language(id: String, pairs: [FormPair], marker: String, markerInventory: [String]) throws -> Language {
        // Segment identities are sufficient for this test. The shared fixture supplies placeholder phonetic features.
        let vowels = Set(pairs.map(\.nucleus)).sorted().map(PhonemeFixture.vowel(id:))
        let consonantIDs = Set(pairs.flatMap { $0.onset + $0.coda } + markerInventory)
        let consonants = consonantIDs.sorted().map(PhonemeFixture.consonant(id:))
        let inventory = Dictionary(uniqueKeysWithValues: (vowels + consonants).map { ($0.id, $0) })
        let forms = try pairs.flatMap { pair in
            try [
                PhonologicalForm(id: pair.base, syllables: [.init(coda: pair.coda, nucleus: [pair.nucleus], onset: pair.onset, stress: .unannotated)]),
                PhonologicalForm(id: pair.marked, syllables: [.init(coda: pair.coda + [marker], nucleus: [pair.nucleus], onset: pair.onset, stress: .unannotated)])
            ]
        }
        return try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: Phonology(phonemes: inventory))
    }

    func lavukaleveProfile() throws -> Profile {
        // Cysouw, WALS chapter 39, §1.5, example 4, citing Terrill (2003), p. 170.
        try profile(
            id: "lavukaleve-dual-profile", pairs: [
                .init(base: "e", coda: [], extraFeatures: ["clusivity": .init(value: .specified("exclusive"))],
                      marked: "el", nucleus: "e", onset: []),
                .init(base: "me", coda: [], extraFeatures: ["clusivity": .init(value: .specified("inclusive"))],
                      marked: "mel", nucleus: "e", onset: ["m"])
            ], markerID: "dual-l", marker: "l", contrary: "n", targetValue: "dual", baseValue: "more-than-two",
            additionalCategories: ["clusivity": ["inclusive", "exclusive"]],
            rule: .init(id: "dual-clusivity", when: ["number": ["dual"]], require: "clusivity")
        )
    }

    func markerSegments(in projection: Grammar.Projection, language: Language) throws -> [String] {
        let index = try XCTUnwrap(projection.overlayIndex(for: "ending-token"))
        return try projection.analysis.morphemes[index].spans.flatMap { span in
            let formID = projection.analysis.phrase.forms[span.wordIndex]
            let form = try XCTUnwrap(language.phonologicalForms[formID])
            return Array(segments(of: form)[span.segments])
        }
    }

    func numberFeatures(_ number: Feature?) -> [String: Feature] {
        number.map { ["number": $0] } ?? [:]
    }

    func profile(
        id: String, pairs: [FormPair], markerID: String, marker: String, contrary: String, targetValue: String,
        baseValue: String, additionalCategories: [String: Set<String>] = [:], rule: WordStructure.FeatureRule
    ) throws -> Profile {
        var categories = additionalCategories
        categories["number"] = [baseValue, targetValue]
        let grammar = try Grammar(languageID: id, categories: categories, morphemes: pairs.map { .init(id: $0.base) } + [
            .withLicensedBundles(id: markerID, licensedBundles: [["number": targetValue]])
        ])
        let entries = pairs.map { pair in
            let stem = WordForm.Morpheme(id: "stem", morphemeID: pair.base)
            var baseFeatures = pair.extraFeatures
            baseFeatures["number"] = .init(value: .specified(baseValue))
            var markedFeatures = pair.extraFeatures
            markedFeatures["number"] = .init(value: .specified(targetValue), realization: .morpheme("ending"))
            let base = WordForm(id: pair.base, features: baseFeatures, morphemes: [stem], order: ["stem"],
                                phonologicalFormIDs: [pair.base])
            let marked = WordForm(id: pair.marked, features: markedFeatures,
                                  morphemes: [stem, .init(id: "ending", morphemeID: markerID)], order: ["stem", "ending"],
                                  phonologicalFormIDs: [pair.marked])
            return WordEntry(id: pair.base, senses: [], forms: [base, marked])
        }
        let patterns = pairs.map { pair in
            WordStructure.Pattern(id: "\(pair.base)-before-marker", order: .before(pair.base, markerID),
                                  entryIDs: [pair.base], when: ["number": targetValue])
        }
        let words = try WordStructure.withFeatureRules(grammar: grammar, entries: entries, patterns: patterns, featureRules: [rule])
        let markerInventory = [marker, contrary]
        return try Profile(contrary: language(id: id, pairs: pairs, marker: contrary, markerInventory: markerInventory),
                           matching: language(id: id, pairs: pairs, marker: marker, markerInventory: markerInventory),
                           words: words)
    }

    func reading(
        _ form: WordForm, entryID: String, language: Language, markerID: String? = nil, number: Feature? = nil
    ) throws -> Reading {
        let formIDs = try XCTUnwrap(form.phonologicalFormIDs)
        let spokenID = try XCTUnwrap(formIDs.first)
        let spoken = try XCTUnwrap(language.phonologicalForms[spokenID])
        let segmentCount = segments(of: spoken).count
        let stemEnd = markerID == nil ? segmentCount : segmentCount - 1
        let word = Reading.Word.withLexicalReference(id: "word", reference: .init(entryID: entryID, formID: form.id),
                                                     features: numberFeatures(number))
        let stem = Reading.MorphemeOccurrence(id: "stem-token", morphemeID: entryID, grammaticalWordID: word.id,
                                              spans: [.init(wordIndex: 0, segments: 0..<stemEnd)])
        let ending = markerID.map { morphemeID in
            Reading.MorphemeOccurrence(id: "ending-token", morphemeID: morphemeID, grammaticalWordID: word.id,
                                       spans: [.init(wordIndex: 0, segments: stemEnd..<segmentCount)])
        }
        let phrase = try PhonologicalPhrase(id: "phrase-\(form.id)", forms: formIDs, boundaries: [])
        return Reading(id: "read-\(form.id)", languageID: language.id, phrase: phrase, words: [word],
                       morphemes: [stem] + [ending].compactMap { $0 })
    }

    func segments(of form: PhonologicalForm) -> [String] {
        form.syllables.flatMap { $0.onset + $0.nucleus + $0.coda }
    }
}
