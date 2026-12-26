import Foundation
import LingvaKit
import XCTest

final class SequenceIntegrationTests: XCTestCase {
    func testCentralCatalanFinalStopDeletionSurvivesReopening() throws {
        // Mascaró (1976), chapter II §6, examples 25–26. Test citation-form final /mp/ and its medial control.
        let rule = try SequenceRule(id: "final-mp", pattern: [.id("m"), .id("p")], atEnd: true,
                                    output: [.init(material: .input(0), placement: .input(0), moras: .inherit(0))])
        let segments = [stop("k", at: .velar), vowel("a", height: .open, backness: .central),
                        stop("m", at: .bilabial, nasal: true), stop("p", at: .bilabial),
                        vowel("ɛ", height: .openMid, backness: .front), stop("t", at: .dental)]
        var fixed = Dictionary(uniqueKeysWithValues: segments.map {
            ($0.id, Set([AllophonicRule(conditions: [], output: Phone($0.id))]))
        })
        fixed["a"] = [.init(conditions: [.inStressedSyllable], output: Phone("a")),
                      .init(conditions: [.stress(.unstressed)], output: Phone("ə"))]
        let phonology = try Phonology(phonemeRules: fixed, phonemes: Dictionary(uniqueKeysWithValues: segments.map { ($0.id, $0) }),
                                      sequenceRules: [rule])
        let camp = try PhonologicalForm(id: "camp", syllables: [Syllable(coda: ["m", "p"], nucleus: ["a"], onset: ["k"], stress: .primary)])
        let campet = try PhonologicalForm(id: "campet", syllables: [
            Syllable(coda: ["m"], nucleus: ["a"], onset: ["k"], stress: .unstressed),
            Syllable(coda: ["t"], nucleus: ["ɛ"], onset: ["p"], stress: .primary)
        ])
        let language = try Language(id: "ca-central", name: "Central Catalan", phonologicalForms: [camp.id: camp, campet.id: campet],
                                    phonology: phonology)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let restored = try Language.load(from: url)
        let result = try restored.phonology.trace(form: XCTUnwrap(restored.phonologicalForms[camp.id]))
        XCTAssertEqual(result.syllables, [.init(coda: [.realized(Phone("m"))], nucleus: [.realized(Phone("a"))], onset: [.realized(Phone("k"))])])
        XCTAssertEqual(result.alignment.outputSources, [[0], [1], [2]])
        XCTAssertEqual(result.alignment.inputOutputs, [[0], [1], [2], []])
        XCTAssertEqual(result.alignment.applications, [.init(ruleID: rule.id, inputRange: 2..<4, outputRange: 2..<3)])
        XCTAssertEqual(result.prosody?.stresses, [.primary])
        XCTAssertEqual(try restored.phonology.realize(phonologicalWord: camp.syllables), result.syllables)
        XCTAssertThrowsError(try restored.phonology.realize(camp.syllables[0])) { XCTAssertTrue($0 is CompletePhonologicalWordRequiredError) }

        let medial = try restored.phonology.trace(form: XCTUnwrap(restored.phonologicalForms[campet.id]))
        XCTAssertTrue(medial.alignment.applications.isEmpty)
        XCTAssertEqual(medial.syllables[0].coda, [.realized(Phone("m"))])
        XCTAssertEqual(medial.syllables[1].onset, [.realized(Phone("p"))])
        XCTAssertEqual(medial.alignment.inputOutputs, (0..<6).map { [$0] })
    }

    func testMovedOccurrenceCarriesItsEarlierChangeAndOriginalDonorIndex() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let copy = AllophonicRule.FeatureChange(conditions: [], stageID: "spread", operation: .copy(.nasality, from: next))
        let reorder = try SequenceRule(id: "exchange", pattern: [.id("a"), .id("ĩ")], output: [
            .init(material: .input(1), placement: .input(0), moras: .inherit(1)),
            .init(material: .input(0), placement: .input(1), moras: .inherit(0))
        ])
        let a = vowel("a", height: .open, backness: .front)
        let i = vowel("ĩ", height: .close, backness: .front, nasality: .nasal)
        let phonology = try Phonology(phonemeRules: [i.id: [.init(conditions: [], output: Phone("ĩ"))]], phonemes: [a.id: a, i.id: i],
                                      surfaceProfiles: [a.id: SurfaceProfile(rules: [copy])],
                                      processStages: [.init(id: "spread", input: .underlying)], sequenceRules: [reorder])
        let trace = try phonology.trace(phonologicalWord: [Syllable(nucleus: ["a", "ĩ"], stress: .primary)])
        XCTAssertEqual(trace.syllables[0].nucleus, [.realized(Phone("ĩ")), .realized(Phone("ã"))])
        XCTAssertEqual(trace.guaranteedChanges, [.init(rule: copy, targetIndex: 0, triggerIndex: nil, donorIndex: 1)])
        XCTAssertEqual(trace.alignment.outputSources, [[1], [0]])
    }

    func testOpaqueOutputRequiresNoTranscriptionOfTheSupersededInput() throws {
        let q = vowel("q", height: .openMid, backness: .central)
        let change = AllophonicRule.FeatureChange(conditions: [], operation: .set(.quantity(.long)))
        let profile = try SurfaceProfile(rules: [change])
        let syllable = try Syllable(nucleus: ["q"], stress: .primary)
        let original = try Phonology(phonemes: [q.id: q], surfaceProfiles: [q.id: profile])
        XCTAssertThrowsError(try original.realize(phonologicalWord: [syllable])) { XCTAssertTrue($0 is SurfaceRealizationError) }

        let rule = try SequenceRule(id: "split", pattern: [.id(q.id)], output: [
            .init(material: .phone(Phone("ə"), sources: [0]), placement: .input(0), moras: .inherit(0)),
            .init(material: .phone(Phone("j"), sources: [0]), placement: .inSyllable(of: 0, constituent: .coda), moras: .specified([]))
        ])
        let phonology = try Phonology(phonemes: [q.id: q], surfaceProfiles: [q.id: profile], sequenceRules: [rule])
        let trace = try phonology.trace(phonologicalWord: [syllable])
        XCTAssertEqual(trace.alignment.inputOutputs, [[0, 1]])
        XCTAssertEqual(trace.syllables, [.init(coda: [.realized(Phone("j"))], nucleus: [.realized(Phone("ə"))], onset: [])])
        XCTAssertEqual(trace.guaranteedChanges.map(\.rule), [change])
    }

    func testSmallRewritesHaveReciprocalLinksIncludingRepeatedPhonemeIDs() throws {
        let segments = [vowel("a", height: .open, backness: .front), vowel("i", height: .close, backness: .front)]
        let inventory = Dictionary(uniqueKeysWithValues: segments.map { ($0.id, $0) })
        let pattern: [Phoneme.Match] = [.id("a"), .id("a"), .id("i")]
        let word = try [Syllable(nucleus: ["a", "a", "i"], stress: .primary)]
        let identity = try Phonology(phonemes: inventory).trace(phonologicalWord: word)
        XCTAssertEqual(identity.alignment.inputOutputs, [[0], [1], [2]])
        XCTAssertTrue(identity.alignment.applications.isEmpty)

        // Exhaust the output lists of length 0 through 3 drawn from these five correspondences.
        let sources = [[0], [1], [2], [], [0, 2]]
        var lists: [[Int]] = [[]]
        var layer = lists
        (1...3).forEach { _ in
            layer = layer.flatMap { prefix in sources.indices.map { prefix + [$0] } }
            lists.append(contentsOf: layer)
        }
        try lists.forEach { choices in
            let rows = choices.map { choice -> SequenceRule.Output in
                let material: SequenceRule.Material = choice < 3 ? .input(choice) : .phone(Phone("e"), sources: sources[choice])
                return .init(material: material, placement: .input(0), moras: .specified([]))
            }
            let rule = try SequenceRule(id: "rewrite", pattern: pattern, atStart: true, atEnd: true, output: rows)
            let phonology = try Phonology(phonemes: inventory, sequenceRules: [rule])
            let result = try phonology.trace(phonologicalWord: word)
            let expected = choices.map { sources[$0] }
            XCTAssertEqual(result.alignment.outputSources, expected)
            XCTAssertEqual(result.alignment.inputOutputs, (0..<3).map { source in
                expected.indices.filter { expected[$0].contains(source) }
            })
            XCTAssertEqual(result.alignment.applications, [.init(ruleID: "rewrite", inputRange: 0..<3, outputRange: 0..<rows.count)])
            XCTAssertEqual(result.syllables.flatMap(\.nucleus), choices.map { $0 < 3 ? .unmapped : .realized(Phone("e")) })
        }
    }
}

private extension SequenceIntegrationTests {
    func stop(_ id: String, at place: Consonant.PlaceOfArticulation, nasal: Bool = false) -> Phoneme {
        let kind = Consonant(manner: .stop, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        return Phoneme(id: id, kind: .consonant(kind), phonation: nasal ? .modal : .voiceless, nasality: nasal ? .nasal : .oral, quantity: .short)
    }

    func vowel(_ id: String, height: Vowel.Height, backness: Vowel.Backness, nasality: Phoneme.Nasality = .oral) -> Phoneme {
        let quality = Vowel.Quality(height: height, backness: backness, rounding: .unrounded, tongueRoot: .unmarked)
        return Phoneme(id: id, kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: nasality, quantity: .short)
    }
}
