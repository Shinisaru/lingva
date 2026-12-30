import LingvaKit
import XCTest

final class JunctureSyllabificationTests: XCTestCase {
    func testFailedSuffixDoesNotRejectASplitWithAnEmptyPrecedingCoda() throws {
        let members = [PhonemeFixture.vowel(id: "a")] + ["n", "t"].map { PhonemeFixture.consonant(id: $0) }
        let phonology = try Phonology(
            phonemes: Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0) }),
            syllablePatterns: [
                .onset: [[], [.id("t")]], .nucleus: [[.id("a")], [.id("a"), .id("n"), .id("a")]],
                .coda: [[], [.id("n"), .id("a")]]
            ],
            syllabificationPreference: .maximalOnset,
            forbiddenJunctures: [.init(kind: .codaOnset, left: .id("a"), right: .id("t"))]
        )
        let input = ["a", "n", "a", "t", "a"]
        // The rejected short nucleus takes /na/ as its coda. The long nucleus
        // ends at the same onset boundary but places no /a/ in the coda.
        let licensed = try [Syllable(nucleus: ["a", "n", "a"], stress: .unannotated), syllable(onset: ["t"])]
        XCTAssertEqual(Array(try phonology.syllabifications(of: input)), [licensed])
        XCTAssertEqual(Array(try phonology.preferredSyllabifications(of: input)), [licensed])
    }

    func testFailedWordInitialContactDoesNotRejectTheSameWordInternalContact() throws {
        let members = ["a", "b", "v", "s", "t", "z"].map { PhonemeFixture.vowel(id: $0) }
        let phonology = try Phonology(
            phonemes: Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0) }),
            syllablePatterns: [
                .onset: [[], [.id("a")], [.id("t")]], .nucleus: [[.id("a"), .id("b"), .id("v")], [.id("b")], [.id("v")], [.id("z")]],
                .coda: [[], [.id("s")]]
            ],
            syllabificationPreference: .maximalOnset,
            forbiddenJunctures: [.init(kind: .codaOnset, left: .id("s"), right: .id("t"), scope: .wordInitial)]
        )
        let input = ["a", "b", "v", "s", "t", "z"]
        // /abvs.tz/ encounters the same /s.t/ split as /ab.vs.tz/, but only the first split is word-initial.
        let licensed = try [
            Syllable(nucleus: ["b"], onset: ["a"], stress: .unannotated),
            Syllable(coda: ["s"], nucleus: ["v"], stress: .unannotated),
            Syllable(nucleus: ["z"], onset: ["t"], stress: .unannotated)
        ]
        XCTAssertEqual(Array(try phonology.syllabifications(of: input)), [licensed])
        XCTAssertEqual(Array(try phonology.preferredSyllabifications(of: input)), [licensed])
    }

    func testForbiddenContactCanEliminateOneOrAllDivisions() throws {
        let ban = ForbiddenJuncture(kind: .codaOnset, left: .id("s"), right: .id("t"))
        let input = ["a", "s", "t", "a"]
        let withCluster = try profile(bans: [ban])
        let aSta = try [syllable(), syllable(onset: ["s", "t"])]
        XCTAssertEqual(Array(try withCluster.syllabifications(of: input)), [aSta])
        XCTAssertEqual(Array(try withCluster.preferredSyllabifications(of: input)), [aSta])
        let withoutCluster = try profile(onsets: [[], ["t"]], bans: [ban])
        XCTAssertTrue(Array(try withoutCluster.syllabifications(of: input)).isEmpty)
    }

    func testLongerOnsetMustSatisfyTheContactRestriction() throws {
        let ban = ForbiddenJuncture(kind: .codaOnset, left: .id("n"), right: .id("s"))
        let phonology = try profile(bans: [ban])
        let input = ["a", "n", "s", "t", "a"]
        let ansTa = try [syllable(coda: ["n", "s"]), syllable(onset: ["t"])]
        XCTAssertEqual(Array(try phonology.syllabifications(of: input)), [ansTa])
        XCTAssertEqual(Array(try phonology.preferredSyllabifications(of: input)), [ansTa])
    }

    func testScopedRestrictionsApplyToTheWholeSyllableSpanBeforeRanking() throws {
        let input = ["a", "n", "s", "t", "a"]
        let cluster = try [syllable(coda: ["n"]), syllable(onset: ["s", "t"])]
        let shorter = try [syllable(coda: ["n", "s"]), syllable(onset: ["t"])]
        let a = try syllable()
        try [ForbiddenJuncture.Scope.wordInitial, .wordFinal].forEach { scope in
            let phonology = try profile(bans: [.init(kind: .codaOnset, left: .id("n"), right: .id("s"), scope: scope)])
            let cases = [
                (input, shorter),
                (["a"] + input, [a] + (scope == .wordFinal ? shorter : cluster)),
                (input + ["a"], (scope == .wordInitial ? shorter : cluster) + [a]),
                (["a"] + input + ["a"], [a] + cluster + [a])
            ]
            try cases.forEach { input, preferred in
                XCTAssertEqual(Array(try phonology.preferredSyllabifications(of: input)), [preferred])
            }
        }
    }

    func testOneSyllableHasBothEdgesAndEmptyConstituentsHaveNoContact() throws {
        try [ForbiddenJuncture.Scope.wordInitial, .wordFinal].forEach { scope in
            let onset = try profile(bans: [.init(kind: .onsetNucleus, left: .id("t"), right: .id("a"), scope: scope)])
            let coda = try profile(bans: [.init(kind: .nucleusCoda, left: .id("a"), right: .id("n"), scope: scope)])
            XCTAssertTrue(Array(try onset.syllabifications(of: ["s", "t", "a"])).isEmpty)
            XCTAssertTrue(Array(try coda.syllabifications(of: ["a", "n", "s"])).isEmpty)
            XCTAssertEqual(Array(try onset.syllabifications(of: ["a"])), [[try syllable()]])
            XCTAssertEqual(Array(try coda.syllabifications(of: ["a"])), [[try syllable()]])
        }
    }

    func testLocalJuncturesAndContactAgreeWithValidationForEachRankedParse() throws {
        let base = try profile(bans: [])
        let phonology = try profile(bans: [
            .init(kind: .onsetNucleus, left: .id("t"), right: .id("a"), scope: .wordFinal),
            .init(kind: .nucleusCoda, left: .id("a"), right: .id("n"), scope: .wordInitial),
            .init(kind: .codaOnset, left: .id("s"), right: .id("t"))
        ])
        // A cluster interval may be empty. Every input has three fixed /a/ nuclei.
        let intervals = [[], ["n"], ["s", "t"], ["n", "s", "t"]]
        try intervals.forEach { first in
            try intervals.forEach { second in
                let input = ["a"] + first + ["a"] + second + ["a"]
                let legal = try base.syllabifications(of: input).filter { (try? phonology.validate(phonologicalWord: $0)) != nil }
                XCTAssertEqual(Array(try phonology.syllabifications(of: input)), legal)
                let onsetCounts = legal.map { $0.dropFirst().reduce(0) { $0 + $1.onset.count } }
                let maximum = onsetCounts.max()
                let preferred = zip(legal, onsetCounts).compactMap { $1 == maximum ? $0 : nil }
                XCTAssertEqual(Array(try phonology.preferredSyllabifications(of: input)), preferred)
            }
        }
    }

    func testSharedForbiddenSuffixIsRejectedAndLicensedSuffixYieldsAFirstParse() throws {
        let members = [PhonemeFixture.vowel(id: "a")] + ["x", "z"].map { PhonemeFixture.consonant(id: $0) }
        let phonology = try Phonology(
            phonemes: Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0) }),
            syllablePatterns: [.onset: [[]], .nucleus: [[.id("a")], [.id("a"), .id("a")]], .coda: [[], [.id("x")], [.id("z")]]],
            syllabificationPreference: .maximalOnset,
            forbiddenJunctures: [.init(kind: .nucleusCoda, left: .id("a"), right: .id("x"), scope: .wordFinal)]
        )
        let prefix = Array(repeating: "a", count: 40)
        let rejected = prefix + ["x"]
        XCTAssertNil(try phonology.syllabifications(of: rejected).makeIterator().next())
        XCTAssertNil(try phonology.preferredSyllabifications(of: rejected).makeIterator().next())

        let accepted = prefix + ["z"]
        let unranked = try XCTUnwrap(phonology.syllabifications(of: accepted).makeIterator().next())
        let preferred = try XCTUnwrap(phonology.preferredSyllabifications(of: accepted).makeIterator().next())
        let first = try Array(repeating: syllable(), count: prefix.count - 1) + [syllable(coda: ["z"])]
        XCTAssertEqual(unranked, first)
        XCTAssertEqual(preferred, first)
        try phonology.validate(phonologicalWord: first)
    }
}

private extension JunctureSyllabificationTests {
    func profile(onsets: [[String]] = [[], ["t"], ["s", "t"]], bans: [ForbiddenJuncture]) throws -> Phonology {
        let members = [PhonemeFixture.vowel(id: "a")] + ["n", "s", "t"].map { PhonemeFixture.consonant(id: $0) }
        return try Phonology(
            phonemes: Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0) }),
            syllablePatterns: [
                .onset: Set(onsets.map { $0.map(Phoneme.Match.id) }), .nucleus: [[.id("a")]],
                .coda: [[], [.id("s")], [.id("n")], [.id("n"), .id("s")]]
            ], syllabificationPreference: .maximalOnset, forbiddenJunctures: bans
        )
    }

    func syllable(onset: [String] = [], coda: [String] = []) throws -> Syllable {
        try Syllable(coda: coda, nucleus: ["a"], onset: onset, stress: .unannotated)
    }
}
