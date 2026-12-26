import Foundation
import LingvaKit
import XCTest

final class PhraseProsodyTests: XCTestCase {
    // "T3 Sandhi Acquisition by Heritage Speakers and L2 Learners", §2, p. 5, illustrates nǐ hǎo.
    func testMandarinGreetingRetainsLexicalTonesAcrossTwoReopenedIntonationalReadings() throws {
        let ni = try PhonologicalForm(id: "ni", syllables: [Syllable(nucleus: ["i"], onset: ["n"], stress: .unannotated)],
                                      syllableTones: [0: .specified("T3")])
        let hao = try PhonologicalForm(id: "hao", syllables: [Syllable(nucleus: ["au"], onset: ["x"], stress: .unannotated)],
                                       syllableTones: [0: .specified("T3")])
        // These are two authored boundary labels for the same segmental/tone fixture.
        let readings = try ["rise", "fall"].map { label in
            try PhonologicalPhrase(id: label, forms: [ni.id, hao.id], boundaries: [.word],
                                   intonation: [.init(label: label, anchor: .boundary(2))])
        }
        let profile = try PhrasePhonology(boundaryLabels: ["rise", "fall"], toneRules: [.init(target: "T3", following: "T3", output: "T2")])
        let phonology = try Phonology(phonemes: mandarinSegments(), toneIDs: ["T2", "T3"], phrasePhonology: profile)
        let language = try Language(id: "mandarin", name: "Mandarin greeting", phonologicalForms: [ni.id: ni, hao.id: hao],
                                    phonologicalPhrases: Dictionary(uniqueKeysWithValues: readings.map { ($0.id, $0) }), phonology: phonology)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let restored = try Language.load(from: url)
        try readings.forEach { reading in
            let trace = try restored.trace(phraseID: reading.id)
            XCTAssertEqual(trace.wordTraces.map { $0.prosody?.syllableTones[0] }, [.specified("T3"), .specified("T3")])
            XCTAssertEqual(trace.prosody.tones, [[.specified("T2")], [.specified("T3")]])
            let event = try XCTUnwrap(reading.intonation.first)
            XCTAssertEqual(trace.prosody.intonation, [.init(source: event, surfaceAnchor: .boundary(2))])
        }
    }

    func testKnownMissingAndBlockedTriggersAtWordEdges() throws {
        let word = try [Syllable(nucleus: ["a"], stress: .unannotated)]
        let forms = try ["T1", "T3", "unknown", "toneless"].map { id in
            let tones: [Int: PhonologicalForm.Tone] = switch id {
            case "unknown": [:]
            case "toneless": [0: .toneless]
            default: [0: .specified(id)]
            }
            return try PhonologicalForm(id: id, syllables: word, syllableTones: tones)
        }
        let profile = try PhrasePhonology(toneRules: [.init(target: "T3", following: "T3", output: "T2")])
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")], toneIDs: ["T1", "T2", "T3"], phrasePhonology: profile)
        let language = try Language(id: "test", name: "Tone controls",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
        let cases: [([String], [PhonologicalPhrase.Boundary], Bool, [[PhraseProsody.Tone]])] = [
            (["T3", "T1"], [.word], false, [[.specified("T3")], [.specified("T1")]]),
            (["T3", "unknown"], [.word], false, [[.undetermined], [.unannotated]]),
            (["T3", "toneless"], [.word], false, [[.specified("T3")], [.toneless]]),
            (["T3", "T3"], [.prosodicBreak], false, [[.specified("T3")], [.specified("T3")]]),
            (["T3"], [], true, [[.undetermined]]),
            (["T3"], [], false, [[.specified("T3")]]),
            // Both junctions read the same input snapshot in this synthetic domain.
            (["T3", "T3", "T3"], [.word, .word], false, [[.specified("T2")], [.specified("T2")], [.specified("T3")]])
        ]
        try cases.forEach { ids, boundaries, openRight, expected in
            let phrase = try PhonologicalPhrase(id: "control", forms: ids, boundaries: boundaries)
            XCTAssertEqual(try language.trace(phrase: phrase, openRight: openRight).prosody.tones, expected)
        }
    }

    func testDeletedBearersPreserveDisplacedEventsAndBlockSandhiAcrossTheEmptyWord() throws {
        let a = try Syllable(nucleus: ["a"], stress: .unstressed)
        let i = try Syllable(nucleus: ["i"], stress: .primary)
        let long = try PhonologicalForm(id: "ai", syllables: [a, i], syllableTones: [1: .specified("T3")])
        let empty = try PhonologicalForm(id: "a", syllables: [a])
        let delete = try SequenceRule(id: "delete-a", pattern: [.id("a")], output: [])
        let profile = try PhrasePhonology(accentLabels: ["H*"], boundaryLabels: ["L%"],
                                          toneRules: [.init(target: "T3", following: "T3", output: "T2")])
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a"), "i": PhonemeFixture.vowel(id: "i")],
                                      toneIDs: ["T2", "T3"], sequenceRules: [delete], phrasePhonology: profile)
        let language = try Language(id: "test", name: "Projection", phonologicalForms: [long.id: long, empty.id: empty], phonology: phonology)
        let events: [PhonologicalPhrase.Event] = [
            .init(label: "H*", anchor: .syllable(word: 0, syllable: 0)),
            .init(label: "H*", anchor: .syllable(word: 2, syllable: 1)),
            .init(label: "L%", anchor: .boundary(3))
        ]
        let phrase = try PhonologicalPhrase(id: "repeated", forms: [long.id, empty.id, long.id], boundaries: [.word, .word], intonation: events)
        let trace = try language.trace(phrase: phrase)
        XCTAssertEqual(trace.prosody.tones, [[.specified("T3")], [], [.specified("T3")]])
        XCTAssertEqual(trace.prosody.intonation.map(\.source), events)
        XCTAssertEqual(trace.prosody.intonation.map(\.surfaceAnchor), [nil, .syllable(word: 2, syllable: 0), .boundary(3)])
    }

    func testPhraseStructureAndTaggedAnchorDecodingLocateInvalidEvents() throws {
        let cases: [(String, [String], [Int?])] = [
            (#"{"label":"H*","anchor":{"kind":"syllable","word":1,"syllable":0}}"#, ["anchor", "word"], [nil, nil]),
            (#"{"label":"H*","anchor":{"kind":"syllable","word":0,"syllable":-1}}"#, ["anchor", "syllable"], [nil, nil]),
            (#"{"label":"L%","anchor":{"kind":"boundary","index":1,"word":0}}"#, ["anchor", "word"], [nil, nil]),
            (#"{"label":"L%","anchor":{"kind":"boundary","index":2}}"#, ["anchor", "index"], [nil, nil])
        ]
        try cases.forEach { row, path, indices in
            let json = #"{"id":"p","forms":["f"],"boundaries":[],"intonation":["# + row + "]}"
            XCTAssertThrowsError(try JSONDecoder().decode(PhonologicalPhrase.self, from: Data(json.utf8))) { error in
                guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("Expected a located decoding error: \(error)") }
                XCTAssertEqual(context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }, ["intonation", "0"] + path)
                XCTAssertEqual(context.codingPath.map(\.intValue), [nil, 0] + indices)
            }
        }
        let event = PhonologicalPhrase.Event(label: "L%", anchor: .boundary(1))
        XCTAssertThrowsError(try PhonologicalPhrase(id: "empty", forms: [], boundaries: []))
        XCTAssertThrowsError(try PhonologicalPhrase(id: "no-juncture", forms: ["f", "f"], boundaries: []))
        XCTAssertThrowsError(try PhonologicalPhrase(id: "internal-word-edge", forms: ["f", "f"], boundaries: [.word], intonation: [event]))
        XCTAssertThrowsError(try PhonologicalPhrase(id: "duplicate", forms: ["f", "f"], boundaries: [.prosodicBreak], intonation: [event, event]))
        XCTAssertNoThrow(try PhonologicalPhrase(id: "edge", forms: ["f", "f"], boundaries: [.prosodicBreak], intonation: [event]))
    }
}

private extension PhraseProsodyTests {
    func mandarinSegments() -> [String: Phoneme] {
        let i = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let a = Vowel.Quality(height: .open, backness: .central, rounding: .unrounded, tongueRoot: .unmarked)
        let u = Vowel.Quality(height: .nearClose, backness: .nearBack, rounding: .rounded, tongueRoot: .unmarked)
        func vowel(_ id: String, _ qualities: Vowel) -> Phoneme {
            Phoneme(id: id, kind: .vowel(qualities), phonation: .modal, nasality: .oral, quantity: .unmarked)
        }
        let n = Consonant(manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unspecified)
        let x = Consonant(manner: .fricative, primaryPlace: .velar, airstream: .pulmonicEgressive, aspiration: .unspecified)
        return ["n": Phoneme(id: "n", kind: .consonant(n), phonation: .modal, nasality: .nasal, quantity: .unmarked),
                "x": Phoneme(id: "x", kind: .consonant(x), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
                "i": vowel("i", Vowel(initialQuality: i)), "au": vowel("au", Vowel(initialQuality: a, subsequentQualities: [u]))]
    }
}
