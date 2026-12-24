import LingvaKit
import XCTest

final class SyllabificationTests: XCTestCase {
    func testEverySmallParseAgreesWithIndependentPartitionsAndValidation() throws {
        let inventory = ["a": PhonemeFixture.vowel(id: "a"), "k": PhonemeFixture.consonant(id: "k")]
        let profiles = try [
            Phonology(phonemes: inventory, syllabificationPreference: .maximalOnset),
            Phonology(phonemes: inventory, syllablePatterns: [.nucleus: [[.id("a")]]], syllabificationPreference: .maximalOnset),
            Phonology(phonemes: inventory, syllablePatterns: [.onset: [[]], .coda: [[], [.id("k")]]], syllabificationPreference: .maximalOnset)
        ]
        let inputs = (1...4).flatMap { length in
            (0..<(1 << length)).map { bits in
                (0..<length).map { bits & (1 << $0) == 0 ? "a" : "k" }
            }
        }
        try inputs.forEach { ids in
            let candidates = try allPartitions(of: ids)
            try profiles.forEach { profile in
                let expected = candidates.filter { (try? profile.validate(phonologicalWord: $0)) != nil }
                let actual = Array(try profile.syllabifications(of: ids))
                // With a fixed input, the three constituent lengths per syllable uniquely identify the parse.
                let signatures = Set(actual.map(shape))
                XCTAssertEqual(signatures, Set(expected.map(shape)), "Input \(ids), patterns \(profile.syllablePatterns)")
                XCTAssertEqual(actual.count, signatures.count, "Duplicate parse of \(ids)")
                let preferred = Array(try profile.preferredSyllabifications(of: ids))
                XCTAssertEqual(Set(preferred.map(shape)), Set(maximalOnsetAnalyses(expected).map(shape)))
                try actual.forEach { word in
                    XCTAssertEqual(word.flatMap { $0.onset + $0.nucleus + $0.coda }, ids)
                    XCTAssertTrue(word.allSatisfy { $0.stress == .unannotated })
                    try profile.validate(phonologicalWord: word)
                }
            }
        }
    }

    func testNoLegalNucleusIsDifferentFromEmptyOrUnknownInput() throws {
        let profile = try pastryProfile()
        XCTAssertTrue(Array(try profile.syllabifications(of: ["s", "t", "ɹ"])).isEmpty)
        XCTAssertThrowsError(try profile.syllabifications(of: [])) {
            XCTAssertTrue($0 is EmptyPhonologicalWordError)
        }
        XCTAssertThrowsError(try profile.syllabifications(of: ["s", "t", "missing", "missing"])) {
            XCTAssertEqual($0 as? UnknownPhonemeInSequenceError, .init(id: "missing", index: 2))
        }
    }

    func testOverlappingMatchersYieldOneParseOfRepeatedConsonantNuclei() throws {
        let consonants = PhonemeClass(id: "C", predicates: [.isConsonant])
        let profile = try Phonology(
            phonemeClasses: ["C": consonants], phonemes: ["n": PhonemeFixture.consonant(id: "n")],
            syllablePatterns: [.onset: [[]], .nucleus: [[.feature(.isConsonant)], [.id("n")], [.memberOf("C")]], .coda: [[]]]
        )
        let n = try Syllable(nucleus: ["n"], stress: .unannotated)
        XCTAssertEqual(Array(try profile.syllabifications(of: ["n", "n", "n"])), [[n, n, n]])
    }

    func testPastryRetainsBothAnalysesAndCanReceiveStressAfterParsing() throws {
        // Maddieson, WALS ch. 12 §1, gives past.ry and pas.try. These patterns isolate that contrast.
        let profile = try pastryProfile()
        let input = ["p", "eɪ", "s", "t", "ɹ", "i"]
        let pastRy = try [
            Syllable(coda: ["s", "t"], nucleus: ["eɪ"], onset: ["p"], stress: .unannotated),
            Syllable(nucleus: ["i"], onset: ["ɹ"], stress: .unannotated)
        ]
        let pasTry = try [
            Syllable(coda: ["s"], nucleus: ["eɪ"], onset: ["p"], stress: .unannotated),
            Syllable(nucleus: ["i"], onset: ["t", "ɹ"], stress: .unannotated)
        ]
        let sequence = try profile.syllabifications(of: input)
        let analyses = Array(sequence)
        XCTAssertEqual(analyses.count, 2)
        XCTAssertTrue(analyses.contains(pastRy))
        XCTAssertTrue(analyses.contains(pasTry))
        XCTAssertEqual(Array(sequence), analyses)
        XCTAssertEqual(Array(try profile.syllabifications(of: input)), analyses)
        XCTAssertEqual(Array(try profile.preferredSyllabifications(of: input)), analyses)
        let ranked = try pastryProfile(preference: .maximalOnset)
        XCTAssertEqual(Array(try ranked.syllabifications(of: input)), analyses)
        XCTAssertEqual(Array(try ranked.preferredSyllabifications(of: input)), [pasTry])
        try analyses.forEach { word in
            XCTAssertEqual(word.flatMap { $0.onset + $0.nucleus + $0.coda }, input)
            try profile.validate(phonologicalWord: word)
            let assigned = try profile.assigningStress(to: word, lexicalStress: .preserve)
            XCTAssertEqual(assigned.map(\.stress), [.primary, .unstressed])
        }
    }
}

private extension SyllabificationTests {
    /// With fixed nuclei, the choices of medial split are independent. Compare the legal
    /// partitions by how many medial segments they place in onsets across the whole word.
    func maximalOnsetAnalyses(_ legal: [PhonologicalWord]) -> [PhonologicalWord] {
        let groups = Dictionary(grouping: legal) { word in
            var offset = 0
            return word.map { syllable in
                let start = offset + syllable.onset.count
                let end = start + syllable.nucleus.count
                offset = end + syllable.coda.count
                return start..<end
            }
        }
        return groups.values.flatMap { words in
            let byOnsetCount = Dictionary(grouping: words) { $0.dropFirst().reduce(0) { $0 + $1.onset.count } }
            return byOnsetCount.keys.max().flatMap { byOnsetCount[$0] } ?? []
        }
    }

    /// Enumerate syllable boundaries first, then choose a contiguous nonempty nucleus in each syllable.
    func allPartitions(of ids: [String]) throws -> [PhonologicalWord] {
        let cutMasks = 0..<(1 << (ids.count - 1))
        return try cutMasks.flatMap { cuts in
            let boundaries = [0] + (1..<ids.count).filter { cuts & (1 << ($0 - 1)) != 0 } + [ids.count]
            return try zip(boundaries, boundaries.dropFirst()).reduce([PhonologicalWord()]) { prefixes, interval in
                let (start, end) = interval
                let syllables = try (start..<end).flatMap { nucleusStart in
                    try ((nucleusStart + 1)...end).map { nucleusEnd in
                        try Syllable(coda: Array(ids[nucleusEnd..<end]), nucleus: Array(ids[nucleusStart..<nucleusEnd]),
                                     onset: Array(ids[start..<nucleusStart]), stress: .unannotated)
                    }
                }
                return prefixes.flatMap { prefix in syllables.map { prefix + [$0] } }
            }
        }
    }

    func pastryProfile(preference: SyllabificationPreference = .unranked) throws -> Phonology {
        func consonant(_ id: String, _ manner: Consonant.MannerOfArticulation, _ place: Consonant.PlaceOfArticulation) -> Phoneme {
            let sound = Consonant(manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unspecified)
            return Phoneme(id: id, kind: .consonant(sound), phonation: id == "ɹ" ? .modal : .voiceless, nasality: .oral, quantity: .unmarked)
        }
        let e = Vowel.Quality(height: .closeMid, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let offglide = Vowel.Quality(height: .nearClose, backness: .nearFront, rounding: .unrounded, tongueRoot: .unmarked)
        let i = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let members = [
            consonant("p", .stop, .bilabial), consonant("s", .fricative, .alveolar),
            consonant("t", .stop, .alveolar), consonant("ɹ", .approximant, .alveolar),
            Phoneme(id: "eɪ", kind: .vowel(.init(initialQuality: e, subsequentQualities: [offglide])),
                    phonation: .modal, nasality: .oral, quantity: .unmarked),
            Phoneme(id: "i", kind: .vowel(.init(initialQuality: i)), phonation: .modal, nasality: .oral, quantity: .unmarked)
        ]
        return try Phonology(
            phonemes: Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0) }), syllablePatterns: [
                .onset: [[.id("p")], [.id("ɹ")], [.id("t"), .id("ɹ")]],
                .nucleus: [[.feature(.isVowel)]], .coda: [[], [.id("s")], [.id("s"), .id("t")]]
            ], primaryStressRule: .initial, syllabificationPreference: preference
        )
    }

    func shape(_ word: PhonologicalWord) -> [[Int]] {
        word.map { [$0.onset.count, $0.nucleus.count, $0.coda.count] }
    }
}
