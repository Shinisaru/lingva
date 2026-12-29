import LingvaKit
import XCTest

final class DerivationTests: XCTestCase {
    func testChainsExposeOnlyDirectNeighbors() throws {
        let words = try structure(entryIDs: ["c", "a", "b", "isolated"]).replacingDerivations([
            .init(baseEntryID: "b", derivedEntryID: "c"),
            .init(baseEntryID: "a", derivedEntryID: "b")
        ])

        XCTAssertNil(try words.directBase(of: "a"))
        XCTAssertEqual(try words.directBase(of: "b")?.id, "a")
        XCTAssertEqual(try words.directBase(of: "c")?.id, "b")
        XCTAssertEqual(try words.directDerivatives(of: "a").map(\.id), ["b"])
        XCTAssertEqual(try words.directDerivatives(of: "b").map(\.id), ["c"])
        XCTAssertEqual(try words.directDerivatives(of: "c"), [])
        XCTAssertNil(try words.directBase(of: "isolated"))
        XCTAssertEqual(try words.directDerivatives(of: "isolated"), [])
    }

    func testDerivationDoesNotTreatAnInflectedFormAsAnEntry() throws {
        let spoken = try PhonologicalForm(id: "wrote", syllables: [
            .init(coda: ["t"], nucleus: ["oʊ"], onset: ["ɹ"], stress: .primary)
        ])
        let language = try variety(id: "writing", forms: [spoken])
        let grammar = try Grammar(languageID: language.id, categories: ["tense": ["past"]], morphemes: [.init(id: "stem")])
        let write = WordEntry.withParadigm(id: "write", senses: [.init(id: "compose", gloss: "compose a text")], forms: [
            .init(id: "wrote", features: ["tense": .init(value: .specified("past"))], phonologicalFormIDs: [spoken.id])
        ], cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["wrote"])])
        let writer = WordEntry(id: "writer", senses: [.init(id: "agent", gloss: "a person who writes")], forms: [.init(id: "base")])
        let rewrite = WordEntry(id: "rewrite", senses: [.init(id: "revise", gloss: "write again")], forms: [.init(id: "base")])
        let original = try WordStructure(grammar: grammar, entries: [writer, write, rewrite])
        let links: [Link] = [.init(baseEntryID: "write", derivedEntryID: "writer"), .init(baseEntryID: "write", derivedEntryID: "rewrite")]
        let derived = try original.replacingDerivations(links)
        let reversed = try original.replacingDerivations(Array(links.reversed()))

        XCTAssertEqual(derived.derivations, Array(links.reversed()))
        XCTAssertEqual(derived, reversed)
        XCTAssertNotEqual(derived, original)
        XCTAssertEqual(original.derivations, [])
        XCTAssertEqual(try original.directDerivatives(of: "write"), [])
        XCTAssertEqual(try derived.directBase(of: "writer"), write)
        XCTAssertEqual(try derived.directBase(of: "rewrite"), write)
        XCTAssertEqual(try derived.directDerivatives(of: "write"), [rewrite, writer])
        assertInvalid(["entryID"]) { try derived.directBase(of: "wrote") }
        assertInvalid(["entryID"]) { try derived.directDerivatives(of: "wrote") }

        let reference = Reference.selectingCell(entryID: "write", cellID: "past", formID: "wrote", senseID: "compose")
        let sample = try reading(in: language, spokenID: spoken.id, reference: reference)
        let inspection = try derived.inspectParadigm(on: "word", in: sample)
        XCTAssertEqual(inspection.entry, write)
        XCTAssertEqual(inspection.selectedCell?.id, "past")
        XCTAssertEqual(inspection.formID, "wrote")
        XCTAssertEqual(inspection.evidence["tense"]?.value, .specified("past"))
        XCTAssertEqual(try derived.project(sample, in: language), try original.project(sample, in: language))
    }

    func testIdenticalSpeechDoesNotCreateAnUnrecordedDerivation() throws {
        let spoken = try PhonologicalForm(id: "lum", syllables: [
            .init(coda: ["m"], nucleus: ["u"], onset: ["l"], stress: .primary)
        ])
        let language = try variety(id: "signals", forms: [spoken])
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "stem")])
        let verb = WordEntry(id: "lum-verb", senses: [.init(id: "main", gloss: "to signal")],
                             forms: [.init(id: "base", phonologicalFormIDs: [spoken.id])])
        let noun = WordEntry(id: "lum-noun", senses: [.init(id: "main", gloss: "a signal")],
                             forms: [.init(id: "base", phonologicalFormIDs: [spoken.id])])
        let homophone = WordEntry(id: "lum-name", senses: [.init(id: "main", gloss: "a name")],
                                  forms: [.init(id: "base", phonologicalFormIDs: [spoken.id])])
        let original = try WordStructure(grammar: grammar, entries: [verb, noun, homophone])
        let derived = try original.replacingDerivations([.init(baseEntryID: verb.id, derivedEntryID: noun.id)])

        XCTAssertNil(try original.directBase(of: noun.id))
        XCTAssertEqual(try derived.directBase(of: noun.id), verb)
        XCTAssertNil(try derived.directBase(of: homophone.id))
        XCTAssertEqual(try derived.directDerivatives(of: verb.id), [noun])
        try [verb, noun, homophone].forEach { entry in
            let sample = try reading(in: language, spokenID: spoken.id,
                                     reference: .init(entryID: entry.id, formID: "base", senseID: "main"))
            XCTAssertEqual(try derived.inspectParadigm(on: "word", in: sample).entry, entry)
            XCTAssertEqual(try derived.project(sample, in: language).analysis.phrase.forms, [spoken.id])
        }
    }

    func testLegacyInitializersAndRuleFactoriesRemainCallable() throws {
        let grammar = try Grammar(languageID: "fixture", categories: [:], morphemes: [])
        let initialize = WordStructure.init
        let withFeatures = WordStructure.withFeatureRules
        let withRealizations = WordStructure.withRealizationRules
        let withExceptions = WordStructure.withRealizationExceptions
        let original = try initialize(grammar, [], [], [])

        XCTAssertEqual(try withFeatures(grammar, [], [], [], []), original)
        XCTAssertEqual(try withRealizations(grammar, [], [], [], [], []), original)
        XCTAssertEqual(try withExceptions(grammar, [], [], [], [], [], []), original)
        XCTAssertEqual(try original.replacingDerivations([]), original)
    }

    func testLongChainAndClosingEdgeAreHandledWithoutRecursion() throws {
        let count = 16_384
        let ids = (0..<count).map { "entry-\($0)" }
        let links = zip(ids, ids.dropFirst()).map { Link(baseEntryID: $0, derivedEntryID: $1) }
        let original = try structure(entryIDs: ids)
        let chain = try original.replacingDerivations(links)

        XCTAssertEqual(chain.derivations.count, links.count)
        XCTAssertEqual(try chain.directBase(of: ids[count - 1])?.id, ids[count - 2])
        XCTAssertEqual(try chain.directDerivatives(of: ids[0]).map(\.id), [ids[1]])
        XCTAssertNil(try chain.directBase(of: ids[0]))
        XCTAssertEqual(try chain.directDerivatives(of: ids[count - 1]), [])
        assertInvalid(["derivations", String(count - 1), "baseEntryID"]) {
            try chain.replacingDerivations(links + [.init(baseEntryID: ids[count - 1], derivedEntryID: ids[0])])
        }
        XCTAssertEqual(try chain.directBase(of: ids[count - 1])?.id, ids[count - 2])
    }

    func testRejectsEachInvalidDeclarationAtItsAuthoredField() throws {
        let words = try structure(entryIDs: ["a", "b", "c"])
        let first = Link(baseEntryID: "a", derivedEntryID: "b")
        let rows: [(Link, String)] = [
            (.init(baseEntryID: "foreign", derivedEntryID: "c"), "baseEntryID"),
            (.init(baseEntryID: "a", derivedEntryID: "foreign"), "derivedEntryID"),
            (.init(baseEntryID: "c", derivedEntryID: "c"), "derivedEntryID"),
            (first, "derivedEntryID"),
            (.init(baseEntryID: "c", derivedEntryID: "b"), "baseEntryID")
        ]
        rows.forEach { link, field in
            assertInvalid(["derivations", "1", field]) { try words.replacingDerivations([first, link]) }
        }
        let cycle: [Link] = [
            first, .init(baseEntryID: "b", derivedEntryID: "c"), .init(baseEntryID: "c", derivedEntryID: "a")
        ]
        assertInvalid(["derivations", "2", "baseEntryID"]) { try words.replacingDerivations(cycle) }
        assertInvalid(["derivations", "2", "baseEntryID"]) { try words.replacingDerivations(Array(cycle.reversed())) }
        XCTAssertEqual(words.derivations, [])
    }

    func testReplacementAndRemovalPreserveParadigmsReadingsRulesAndExceptions() throws {
        let (original, language, sample) = try morphologyFixture()
        let first = try original.replacingDerivations([.init(baseEntryID: "base", derivedEntryID: "derived")])
        let revised = try first.replacingDerivations([.init(baseEntryID: "other", derivedEntryID: "derived")])
        let cleared = try revised.replacingDerivations([])
        let order = try original.check(entryID: "base", formID: "alternate", patternID: "order")
        let feature = try XCTUnwrap(original.featureRules["plural"])
        let featureCheck = try original.checkFeatures(feature, on: "word", in: sample)
        let regular = try original.checkRealization(ruleID: "plural-marker", on: "word", in: sample, using: language)
        let exception = try original.checkRealizationWithExceptions(ruleID: "plural-marker", on: "word", in: sample, using: language)
        let inspection = try original.inspectParadigm(on: "word", in: sample)
        let projection = try original.project(sample, in: language)

        XCTAssertEqual(order.outcome, .licensedByException)
        XCTAssertEqual(order.patternOutcome, .conflicts)
        XCTAssertEqual(featureCheck.outcome, .fits)
        XCTAssertEqual(regular.outcome, .conflicts)
        XCTAssertEqual(exception.outcome, .licensedByException)
        XCTAssertEqual(inspection.selectedCell?.id, "plural")
        XCTAssertEqual(inspection.formID, "alternate")
        XCTAssertEqual(try first.directBase(of: "derived")?.id, "base")
        XCTAssertEqual(try revised.directBase(of: "derived")?.id, "other")
        XCTAssertEqual(try revised.directDerivatives(of: "base"), [])
        XCTAssertNil(try cleared.directBase(of: "derived"))
        XCTAssertEqual(cleared, original)

        try [first, revised, cleared].forEach { words in
            XCTAssertEqual(words.entries, original.entries)
            XCTAssertEqual(words.grammar, original.grammar)
            XCTAssertEqual(words.patterns, original.patterns)
            XCTAssertEqual(words.exceptions, original.exceptions)
            XCTAssertEqual(words.featureRules, original.featureRules)
            XCTAssertEqual(words.realizationRules, original.realizationRules)
            XCTAssertEqual(words.realizationExceptions, original.realizationExceptions)
            XCTAssertEqual(try words.check(entryID: "base", formID: "alternate", patternID: "order"), order)
            XCTAssertEqual(try words.checkFeatures(feature, on: "word", in: sample), featureCheck)
            XCTAssertEqual(try words.checkRealization(ruleID: "plural-marker", on: "word", in: sample, using: language), regular)
            XCTAssertEqual(try words.checkRealizationWithExceptions(ruleID: "plural-marker", on: "word", in: sample, using: language), exception)
            XCTAssertEqual(try words.inspectParadigm(on: "word", in: sample), inspection)
            XCTAssertEqual(try words.project(sample, in: language), projection)
        }
    }

    func testSiblingVarietiesWithReusedIDsKeepTheirOwnLinks() throws {
        let firstLanguage = try variety(id: "first")
        let secondLanguage = try variety(id: "second")
        let first = try structure(entryIDs: ["a", "b"], languageID: firstLanguage.id).replacingDerivations([
            .init(baseEntryID: "a", derivedEntryID: "b")
        ])
        let second = try structure(entryIDs: ["a", "b", "sibling-only"], languageID: secondLanguage.id).replacingDerivations([
            .init(baseEntryID: "b", derivedEntryID: "a")
        ])
        let configuration = try LanguageConfiguration(entries: [
            .init(language: firstLanguage, description: .init(language: firstLanguage, words: first), familyName: "family"),
            .init(language: secondLanguage, description: .init(language: secondLanguage, words: second), familyName: "family")
        ])

        XCTAssertEqual(configuration.families.first?.members.map(\.id), [firstLanguage.id, secondLanguage.id])
        XCTAssertNil(try first.directBase(of: "a"))
        XCTAssertEqual(try first.directBase(of: "b")?.id, "a")
        XCTAssertEqual(try second.directBase(of: "a")?.id, "b")
        XCTAssertNil(try second.directBase(of: "b"))
        XCTAssertNil(try second.directBase(of: "sibling-only"))
        assertInvalid(["derivations", "0", "baseEntryID"]) {
            try first.replacingDerivations([.init(baseEntryID: "sibling-only", derivedEntryID: "b")])
        }
        assertInvalid(["derivations", "0", "derivedEntryID"]) {
            try first.replacingDerivations([.init(baseEntryID: "a", derivedEntryID: "sibling-only")])
        }
        assertInvalid(["entryID"]) { try first.directBase(of: "sibling-only") }
        assertInvalid(["entryID"]) { try first.directDerivatives(of: "sibling-only") }
    }
}

private extension DerivationTests {
    typealias Link = WordStructure.Derivation
    typealias Reading = PreparedGrammaticalReading
    typealias Reference = Reading.Word.LexicalReference

    func assertInvalid<Value>(_ path: [String], file: StaticString = #filePath, line: UInt = #line, _ body: () throws -> Value) {
        XCTAssertThrowsError(try body(), file: file, line: line) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, path, file: file, line: line)
        }
    }

    func morphologyFixture() throws -> (WordStructure, Language, Reading) {
        let regularSpeech = try PhonologicalForm(id: "regular", syllables: [.init(coda: ["t"], nucleus: ["a"], stress: .unannotated)])
        let alternateSpeech = try PhonologicalForm(id: "alternate", syllables: [.init(nucleus: ["a"], onset: ["s"], stress: .unannotated)])
        let language = try variety(id: "morphology", forms: [regularSpeech, alternateSpeech])
        let marker = Grammar.Morpheme.withLicensedBundles(id: "marker", licensedBundles: [["number": "pl"]])
        let grammar = try Grammar(languageID: language.id, categories: ["number": ["pl"]], morphemes: [.init(id: "stem"), marker])
        let parts: [WordForm.Morpheme] = [.init(id: "stem", morphemeID: "stem"), .init(id: "ending", morphemeID: "marker")]
        let forms: [WordForm] = [
            .init(id: "regular", features: ["number": .init(value: .specified("pl"), realization: .morpheme("ending"))],
                  morphemes: parts, order: ["stem", "ending"], phonologicalFormIDs: [regularSpeech.id]),
            .init(id: "alternate", features: ["number": .init(value: .specified("pl"), realization: .morpheme("ending"))],
                  morphemes: parts, order: ["ending", "stem"], phonologicalFormIDs: [alternateSpeech.id])
        ]
        let entry = WordEntry.withParadigm(id: "base", senses: [.init(id: "main", gloss: "base entry")], forms: forms,
                                           cells: [.init(id: "plural", values: ["number": "pl"], formIDs: forms.map(\.id))])
        let words = try WordStructure.withRealizationExceptions(
            grammar: grammar, entries: [entry, .init(id: "derived", senses: [], forms: []), .init(id: "other", senses: [], forms: [])],
            patterns: [.init(id: "order", order: .before("stem", "marker"))],
            exceptions: [.init(id: "old-order-alternative", entryID: entry.id, formID: "alternate", patternID: "order", effect: .additional)],
            featureRules: [.init(id: "plural", require: "number", allowedValues: ["pl"])],
            realizationRules: [.init(id: "plural-marker", category: "number", value: "pl",
                                     expected: .overt(phonemeIDs: ["t"], morphemeID: "marker"))],
            realizationExceptions: [
                .init(id: "new-realization-alternative", entryID: entry.id, cellID: "plural",
                      formID: "alternate", ruleID: "plural-marker", effect: .additional)
            ]
        )
        let reference = Reference.selectingCell(entryID: entry.id, cellID: "plural", formID: "alternate", senseID: "main")
        let sample = try reading(in: language, spokenID: alternateSpeech.id, reference: reference,
                                 features: ["number": .init(value: .specified("pl"), realization: .morpheme("marker-token"))],
                                 occurrences: [
                                     .init(id: "marker-token", morphemeID: "marker", grammaticalWordID: "word",
                                           spans: [.init(wordIndex: 0, segments: 0..<1)]),
                                     .init(id: "stem-token", morphemeID: "stem", grammaticalWordID: "word",
                                           spans: [.init(wordIndex: 0, segments: 1..<2)])
                                 ])
        return (words, language, sample)
    }

    func reading(
        in language: Language, spokenID: String, reference: Reference,
        features: [String: Reading.Feature] = [:], occurrences: [Reading.MorphemeOccurrence]? = nil
    ) throws -> Reading {
        let spoken = try XCTUnwrap(language.phonologicalForms[spokenID])
        let count = spoken.syllables.reduce(0) { $0 + $1.onset.count + $1.nucleus.count + $1.coda.count }
        let word = Reading.Word.withLexicalReference(id: "word", reference: reference, features: features)
        let stem = Reading.MorphemeOccurrence(id: "stem-token", morphemeID: "stem", grammaticalWordID: word.id,
                                              spans: [.init(wordIndex: 0, segments: 0..<count)])
        return try Reading(id: spokenID, languageID: language.id, phrase: .init(id: spokenID, forms: [spokenID], boundaries: []),
                           words: [word], morphemes: occurrences ?? [stem])
    }

    func structure(entryIDs: [String], languageID: String = "fixture") throws -> WordStructure {
        let grammar = try Grammar(languageID: languageID, categories: [:], morphemes: [])
        return try WordStructure(grammar: grammar, entries: entryIDs.map { .init(id: $0, senses: [], forms: []) })
    }

    func variety(id: String, forms: [PhonologicalForm] = []) throws -> Language {
        // These feature records are placeholders for the supplied phoneme IDs.
        let vowels = Set(forms.flatMap { $0.syllables.flatMap(\.nucleus) }).union(["a"])
        let consonants = Set(forms.flatMap { $0.syllables.flatMap { $0.onset + $0.coda } }).subtracting(vowels)
        let vowel = Vowel(initialQuality: .init(height: .open, backness: .central, rounding: .unrounded, tongueRoot: .unmarked))
        let consonant = Consonant(manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let phonemes = vowels.map {
            Phoneme(id: $0, kind: .vowel(vowel), phonation: .modal, nasality: .oral, quantity: .unmarked)
        } + consonants.map {
            Phoneme(id: $0, kind: .consonant(consonant), phonation: .voiceless, nasality: .oral, quantity: .unmarked)
        }
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        return try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: phonology)
    }
}
