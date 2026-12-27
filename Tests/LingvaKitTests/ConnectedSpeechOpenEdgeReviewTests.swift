import LingvaKit
import XCTest

final class ConnectedSpeechOpenEdgeReviewTests: XCTestCase {
    func testAnUnrelatedInvalidSuccessorAndAnEmptySuccessorDoNotWitnessAnEdit() throws {
        let empty = try form("empty", nucleus: "i")
        let invalid = try form("invalid", nucleus: "e")
        let delete = try SequenceRule(id: "delete", pattern: [.id("i")], output: [])
        let missingMora = try SequenceRule(id: "invalid-mora", pattern: [.id("e")], output: [
            .init(material: .input(0), placement: .input(0), moras: .specified([.input(segment: 0, mora: 1)]))
        ])
        let language = try language(rules: [move(following: .only([empty.id, invalid.id]))], additional: [empty, invalid],
                                    sequenceRules: [delete, missingMora])
        XCTAssertNoThrow(try language.trace(phrase: reading(["left"]), openRight: true))
        XCTAssertNoThrow(try language.trace(formID: "left"))
        XCTAssertThrowsError(try language.trace(phrase: reading(["left", invalid.id]))) { error in
            XCTAssertTrue(error is SequenceMoraReferenceError)
        }
        let emptyReading = try language.trace(phrase: reading(["left", empty.id]))
        XCTAssertEqual(emptyReading.syllables.map(\.count), [1, 0])
        XCTAssertNil(emptyReading.connectedSpeechAlignment)
    }

    func testContinuationReadsTheSuppliedGrammaticalAnalysis() throws {
        let mutate = GrammaticalPhoneRule(id: "voice", output: Phone("d"), precedingMorphemeID: "trigger", target: .id("t"))
        let language = try language(rules: [move(Phone("d"), following: .only(["vowel"]))], grammaticalRules: [mutate])
        let visible = try reading(["left"])
        let prefix: [AnalyzedPhonologicalPhrase.MorphemeOccurrence] = [
            .init(grammaticalWordID: "left", morphemeID: "trigger", spans: [.init(wordIndex: 0, segments: 0..<1)]),
            .init(grammaticalWordID: "left", morphemeID: "tail", spans: [.init(wordIndex: 0, segments: 1..<2)])
        ]
        let analyzed = try AnalyzedPhonologicalPhrase(phrase: visible, morphemes: prefix)
        XCTAssertEqual(try language.realize(phrase: visible, openRight: true).first?.first?.coda, [realized("t")])
        XCTAssertThrowsError(try language.realize(analyzedPhrase: analyzed, openRight: true)) { error in
            XCTAssertEqual(error as? ConnectedSpeechError, .unresolved(boundary: 1, ruleID: "move"))
        }
        XCTAssertThrowsError(try language.trace(analyzedPhrase: analyzed, openRight: true)) { error in
            XCTAssertEqual(error as? ConnectedSpeechError, .unresolved(boundary: 1, ruleID: "move"))
        }

        let extended = try reading(["left", "vowel"])
        let continuation = try AnalyzedPhonologicalPhrase(phrase: extended, morphemes: prefix + [
            .init(grammaticalWordID: "right", morphemeID: "vowel", spans: [.init(wordIndex: 1, segments: 0..<1)])
        ])
        XCTAssertEqual(try language.realize(analyzedPhrase: continuation)[1][0].onset, [realized("d")])
    }

    func testContinuationUsesTheSuppliedIncomingProsodicTier() throws {
        let elide = try ConnectedSpeechRule(id: "elide", edit: .elideNucleus(Phone("e")), preceding: .only(["vowel"]), following: .only(["vowel"]))
        let progressive = PhrasePhonology.ScopedSegmentRule(level: "group", target: Phone("a"), preceding: Phone("a"), output: Phone("e"))
        let language = try language(rules: [elide], scopedRules: [progressive])
        let joined = try PhonologicalPhrase(id: "joined", forms: ["overt", "vowel"], boundaries: [.word], phrasing: [.init(id: "group", breaks: [])])
        let separated = try PhonologicalPhrase(id: "separated", forms: joined.forms, boundaries: [.word], phrasing: [.init(id: "group", breaks: [1])])
        XCTAssertThrowsError(try language.trace(phrase: joined, openRight: true)) { error in
            XCTAssertEqual(error as? ConnectedSpeechError, .unresolved(boundary: 2, ruleID: "elide"))
        }
        XCTAssertEqual(try language.realize(phrase: separated, openRight: true)[1][0].nucleus, [realized("a")])
    }

    func testLexicalIndexKeepsDeclarationOrderAndInsertionProvenance() throws {
        let second = try form("second", nucleus: "e")
        let indexed = try [
            ConnectedSpeechRule(id: "left-index", edit: .insertOnset(Phone("z")), preceding: .only(["left"]), following: .only(["vowel"])),
            ConnectedSpeechRule(id: "right-index", edit: .insertOnset(Phone("d")), preceding: .excluding(["left"]), following: .only([second.id]))
        ]
        let phrase = try reading(["left", "vowel", second.id])
        let trace = try language(rules: indexed, additional: [second]).trace(phrase: phrase)
        let alignment = try XCTUnwrap(trace.connectedSpeechAlignment)
        XCTAssertEqual(alignment.applications.map(\.ruleID), ["left-index", "right-index"])
        XCTAssertEqual(alignment.origins[1].first, .inserted(ruleID: "left-index", afterWord: 0))
        XCTAssertEqual(alignment.origins[2].first, .inserted(ruleID: "right-index", afterWord: 1))

        let conflicts = try [
            ConnectedSpeechRule(id: "excluded", edit: .insertOnset(Phone("z")), preceding: .only(["left"]), following: .excluding(["vowel"])),
            ConnectedSpeechRule(id: "first", edit: .insertOnset(Phone("t")), following: .only(["vowel"])),
            ConnectedSpeechRule(id: "second", edit: .insertOnset(Phone("z")), preceding: .excluding(["overt"])),
            ConnectedSpeechRule(id: "third", edit: .insertOnset(Phone("d")), preceding: .only(["left"]))
        ]
        XCTAssertThrowsError(try language(rules: conflicts).trace(phrase: reading(["left", "vowel"]))) { error in
            XCTAssertEqual(error as? ConnectedSpeechError, .conflicting(boundary: 1, ruleIDs: ["first", "second", "third"]))
        }
    }

    func testOpenEdgeKeepsTheCodaWhenNeitherSelectorHasAPossibleSuccessor() throws {
        let selections: [ConnectedSpeechRule.FormSelection] = [.only(["overt"]), .excluding(["left", "vowel", "overt"])]
        let singleton = try reading(["left"])
        try selections.forEach { selection in
            let language = try language(rules: [move(following: selection)])
            let open = try language.trace(phrase: singleton, openRight: true)
            let closed = try language.trace(phrase: singleton)
            let standalone = try language.trace(formID: "left")
            XCTAssertEqual(open.syllables, closed.syllables)
            XCTAssertEqual(try language.realize(phrase: singleton, openRight: true), closed.syllables)
            XCTAssertEqual(try language.realize(formID: "left"), closed.syllables[0])
            XCTAssertEqual(standalone, closed.wordTraces[0])
            XCTAssertEqual(standalone.prosody?.stresses, [.primary])
            XCTAssertEqual(standalone.syllables.first?.coda, [realized("t")])
        }
    }

    func testOpenPhoneSummaryRemainsUncertainWhenNoEligibleSuccessorLicensesTheEdit() throws {
        let voice = PhrasePhonology.SegmentRule(target: Phone("t"), following: Phone("n"), output: Phone("d"))
        let language = try language(rules: [move(Phone("d"), following: .only(["vowel", "overt"]))], segmentRules: [voice])
        let singleton = try reading(["left"])
        let open = try language.trace(phrase: singleton, openRight: true)
        XCTAssertEqual(open.syllables[0][0].coda, [.undetermined])
        XCTAssertEqual(try language.realize(phrase: singleton, openRight: true), open.syllables)
        XCTAssertEqual(try language.realize(formID: "left"), open.syllables[0])
        XCTAssertEqual(try language.trace(formID: "left").syllables, open.syllables[0])
        XCTAssertNil(try language.trace(phrase: reading(["left", "vowel"])).connectedSpeechAlignment)
        XCTAssertNil(try language.trace(phrase: reading(["left", "overt"])).connectedSpeechAlignment)
    }

    func testPostWordOnsetAndPostPhrasePhoneCanLicenseTheSameSuccessor() throws {
        let initiallyOvert = try form("initially-overt", nucleus: "a", onset: ["p"])
        let deleteOnset = try SequenceRule(id: "delete-onset", pattern: [.id("p")], atStart: true, output: [])
        let voice = PhrasePhonology.SegmentRule(target: Phone("t"), following: Phone("a"), output: Phone("d"))
        let language = try language(rules: [move(Phone("d"), following: .only([initiallyOvert.id]))], additional: [initiallyOvert],
                                    segmentRules: [voice], sequenceRules: [deleteOnset])
        let singleton = try reading(["left"])
        let expected = ConnectedSpeechError.unresolved(boundary: 1, ruleID: "move")
        XCTAssertThrowsError(try language.realize(phrase: singleton, openRight: true)) { XCTAssertEqual($0 as? ConnectedSpeechError, expected) }
        XCTAssertThrowsError(try language.trace(phrase: singleton, openRight: true)) { XCTAssertEqual($0 as? ConnectedSpeechError, expected) }
        XCTAssertThrowsError(try language.realize(formID: "left")) { XCTAssertEqual($0 as? ConnectedSpeechError, expected) }
        XCTAssertThrowsError(try language.trace(formID: "left")) { XCTAssertEqual($0 as? ConnectedSpeechError, expected) }
        XCTAssertEqual(try language.realize(phrase: singleton)[0][0].coda, [realized("t")])
        let closed = try language.trace(phrase: reading(["left", initiallyOvert.id]))
        XCTAssertEqual(closed.syllables[0][0].coda, [])
        XCTAssertEqual(closed.syllables[1][0].onset, [realized("d")])
    }
}

private extension ConnectedSpeechOpenEdgeReviewTests {
    func form(_ id: String, nucleus: String, onset: [String] = [], coda: [String] = []) throws -> PhonologicalForm {
        try .init(id: id, syllables: [.init(coda: coda, nucleus: [nucleus], onset: onset, stress: .primary)])
    }

    func language(
        rules: [ConnectedSpeechRule], additional: [PhonologicalForm] = [], grammaticalRules: [GrammaticalPhoneRule] = [],
        scopedRules: [PhrasePhonology.ScopedSegmentRule] = [], segmentRules: [PhrasePhonology.SegmentRule] = [],
        sequenceRules: [SequenceRule] = []
    ) throws -> Language {
        let forms = try [form("left", nucleus: "a", coda: ["t"]), form("vowel", nucleus: "a"), form("overt", nucleus: "a", onset: ["n"])] + additional
        let members = ["a", "e", "i"].map(PhonemeFixture.vowel(id:)) + ["t", "n", "p"].map(PhonemeFixture.consonant(id:))
        let phonology = try Phonology(
            phonemeRules: Dictionary(uniqueKeysWithValues: members.map { ($0.id, [.init(conditions: [], output: Phone($0.id))]) }),
            phonemes: Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0) }),
            moraicAnalysis: .init(nucleusMoras: ["a": .one, "e": .one, "i": .one], moraicCodas: []), sequenceRules: sequenceRules,
            phrasePhonology: PhrasePhonology(segmentRules: segmentRules, scopedSegmentRules: scopedRules, connectedSpeechRules: rules),
            grammaticalRules: grammaticalRules
        )
        return try Language(id: "test", name: "Test", phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
    }

    func move(_ phone: Phone = Phone("t"), following: ConnectedSpeechRule.FormSelection) throws -> ConnectedSpeechRule {
        try .init(id: "move", edit: .moveCoda(phone), preceding: .only(["left"]), following: following)
    }

    func reading(_ forms: [String]) throws -> PhonologicalPhrase {
        try .init(id: "reading", forms: forms, boundaries: Array(repeating: .word, count: forms.count - 1))
    }

    func realized(_ phone: String) -> PhoneRealization { .realized(Phone(phone)) }
}
