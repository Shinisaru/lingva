import LingvaKit
import XCTest

final class ConnectedSpeechProsodyReviewTests: XCTestCase {
    func testEditedLexicalMoraProjectionAgreesWithAnExplicitEmptyToneAnalysis() throws {
        typealias Bearer = PhraseToneAnalysis.Bearer
        let first = MoraAddress(syllableIndex: 0, moraIndex: 0)
        let coda = MoraAddress(syllableIndex: 0, moraIndex: 1)
        let left = try PhonologicalForm(
            id: "at", syllables: [.init(coda: ["t"], nucleus: ["a"], stress: .unstressed)],
            moraTones: [first: .specified("H"), coda: .specified("L")]
        )
        let right = try PhonologicalForm(
            id: "a", syllables: [.init(nucleus: ["a"], stress: .unstressed)], moraTones: [first: .specified("H")]
        )
        let rename = try SequenceRule(id: "voice-coda", pattern: [.id("t")], atEnd: true, output: [
            .init(material: .phone(Phone("d"), sources: [0]), placement: .input(0), moras: .inherit(0))
        ])
        let move = try ConnectedSpeechRule(id: "move", edit: .moveCoda(Phone("d")), preceding: .only([left.id]), following: .only([right.id]))
        let phonology = try Phonology(
            phonemeRules: ["a": [.init(conditions: [], output: Phone("a"))]],
            phonemes: ["a": PhonemeFixture.vowel(id: "a"), "t": PhonemeFixture.consonant(id: "t")],
            toneIDs: ["H", "L"], moraicAnalysis: .init(nucleusMoras: ["a": .one], moraicCodas: ["t"]),
            sequenceRules: [rename], phrasePhonology: PhrasePhonology(connectedSpeechRules: [move])
        )
        let language = try Language(id: "lexical", name: "Lexical", phonologicalForms: [left.id: left, right.id: right], phonology: phonology)
        let forms = [left.id, right.id]
        let implicit = try PhonologicalPhrase(id: "implicit", forms: forms, boundaries: [.word])
        let explicit = try PhonologicalPhrase(id: "explicit", forms: forms, boundaries: [.word], toneAnalysis: .init())
        let implicitTrace = try language.trace(phrase: implicit)
        let explicitTrace = try language.trace(phrase: explicit)
        XCTAssertEqual(implicitTrace.syllables, explicitTrace.syllables)
        XCTAssertEqual(implicitTrace.syllables[1][0].onset, [.realized(Phone("d"))])
        XCTAssertEqual(implicitTrace.prosody, explicitTrace.prosody)
        XCTAssertEqual(implicitTrace.prosodyBeforeConnectedSpeech, explicitTrace.prosodyBeforeConnectedSpeech)
        XCTAssertEqual(implicitTrace.wordTraces[0].prosody?.moraTones, left.moraTones)

        let leftVowel = Bearer.mora(word: 0, syllable: 0, mora: 0)
        let leftCoda = Bearer.mora(word: 0, syllable: 0, mora: 1)
        let rightVowel = Bearer.mora(word: 1, syllable: 0, mora: 0)
        let before = try XCTUnwrap(implicitTrace.prosodyBeforeConnectedSpeech?.toneTrace)
        let after = try XCTUnwrap(implicitTrace.prosody.toneTrace)
        XCTAssertEqual(before.realized.map(\.bearer), [leftVowel, leftCoda, rightVowel])
        XCTAssertEqual(before.realized.flatMap(\.targets).map(\.toneID), ["H", "L", "H"])
        XCTAssertEqual(after.realized.map(\.bearer), [leftVowel, rightVowel])
        XCTAssertEqual(after.realized.flatMap(\.targets).map(\.toneID), ["H", "H"])
        XCTAssertTrue(after.realized.flatMap(\.targets).allSatisfy { $0.occurrenceIDs.isEmpty })

        let blocked = try PhonologicalPhrase(id: "break", forms: forms, boundaries: [.prosodicBreak])
        XCTAssertNil(try language.trace(phrase: blocked).prosody.toneTrace)
    }
}
