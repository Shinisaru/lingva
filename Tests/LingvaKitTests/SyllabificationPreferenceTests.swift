import Foundation
import LingvaKit
import XCTest

final class SyllabificationPreferenceTests: XCTestCase {
    func testAmbiguousSequenceCanBeConsumedOneAnalysisAtATime() throws {
        let profile = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        let ids = Array(repeating: "a", count: 40)
        let analyses = try profile.syllabifications(of: ids)
        let first = try XCTUnwrap(analyses.first(where: { _ in true }))
        XCTAssertEqual(first.flatMap { $0.onset + $0.nucleus + $0.coda }, ids)
        XCTAssertEqual(Array(analyses.prefix(1)), [first])
    }

    func testMaximalOnsetCanMoveAClusterAcrossAnUnlicensedIntermediateSplit() throws {
        let profile = try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a"), "k": PhonemeFixture.consonant(id: "k")],
            syllablePatterns: [.onset: [[], [.id("k"), .id("k")]], .nucleus: [[.id("a")]], .coda: [[], [.id("k"), .id("k")]]],
            syllabificationPreference: .maximalOnset
        )
        let ids = ["a", "k", "k", "a", "k", "k", "a"]
        XCTAssertEqual(Array(try profile.syllabifications(of: ids)).count, 4)
        let vowel = try Syllable(nucleus: ["a"], stress: .unannotated)
        let cluster = try Syllable(nucleus: ["a"], onset: ["k", "k"], stress: .unannotated)
        XCTAssertEqual(Array(try profile.preferredSyllabifications(of: ids)), [[vowel, cluster, cluster]])
    }

    func testMaximalOnsetYieldsAllThreeAnalysesAcrossALongMedialCluster() throws {
        let profile = try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a"), "k": PhonemeFixture.consonant(id: "k")],
            syllablePatterns: [.nucleus: [[.id("a")]]], syllabificationPreference: .maximalOnset
        )
        let cluster = Array(repeating: "k", count: 2_048)
        let iterator = try profile.preferredSyllabifications(of: ["a"] + cluster + ["a"]).makeIterator()
        let vowel = try Syllable(nucleus: ["a"], stress: .unannotated)
        let secondSyllable = try Syllable(nucleus: ["a"], onset: cluster, stress: .unannotated)
        let firstNucleusOnly = try Syllable(coda: cluster + ["a"], nucleus: ["a"], stress: .unannotated)
        let lastNucleusOnly = try Syllable(nucleus: ["a"], onset: ["a"] + cluster, stress: .unannotated)

        XCTAssertEqual(iterator.next(), [vowel, secondSyllable])
        XCTAssertEqual(iterator.next(), [firstNucleusOnly])
        XCTAssertEqual(iterator.next(), [lastNucleusOnly])
        XCTAssertNil(iterator.next())
    }

    func testPreferencePreservesAlternativeNucleusPositionsAndSpans() throws {
        let profile = try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a")], syllabificationPreference: .maximalOnset
        )
        let ids = ["a", "a"]
        // A two-member nucleus, either single member as nucleus, or two syllables.
        let all = Array(try profile.syllabifications(of: ids))
        XCTAssertEqual(all.count, 4)
        XCTAssertEqual(Array(try profile.preferredSyllabifications(of: ids)), all)
    }

    func testPreferenceRespectsTheRemainingCoda() throws {
        let profile = try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a"), "k": PhonemeFixture.consonant(id: "k")],
            syllablePatterns: [.nucleus: [[.id("a")]], .coda: [[.id("k")]]],
            syllabificationPreference: .maximalOnset
        )
        let ids = ["a", "k", "a", "k"]
        let closed = try Syllable(coda: ["k"], nucleus: ["a"], stress: .unannotated)
        XCTAssertTrue(Array(try profile.preferredSyllabifications(of: ids)).contains([closed, closed]))
    }

    func testVersionNinePersistsEachVarietysPreferenceAndLocatesInvalidSettings() throws {
        let inventory = ["a": PhonemeFixture.vowel(id: "a")]
        let plain = Language(id: "plain", name: "Plain", phonology: try Phonology(phonemes: inventory))
        let ranked = Language(id: "ranked", name: "Ranked", phonology: try Phonology(phonemes: inventory, syllabificationPreference: .maximalOnset))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }

        try plain.save(to: url)
        XCTAssertEqual(try Language.load(from: url).phonology.syllabificationPreference, .unranked)
        let configuration = try LanguageConfiguration(languages: [plain, ranked])
        try configuration.save(to: url)
        let bytes = try Data(contentsOf: url)
        let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        XCTAssertEqual(saved["schemaVersion"] as? Int, 9)
        let entries = try XCTUnwrap(saved["data"] as? [[String: Any]])
        let profiles = try entries.map { try XCTUnwrap($0["phonology"] as? [String: Any]) }
        XCTAssertEqual(profiles.compactMap { $0["syllabificationPreference"] as? String }, ["unranked", "maximalOnset"])
        let loaded = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(loaded.languages, configuration.languages)
        try loaded.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)
        XCTAssertEqual(try JSONDecoder().decode(Language.self, from: JSONEncoder().encode(ranked)), ranked)

        func check(version: Int, setting: Any?, line: UInt = #line) throws {
            var changed = entries
            var profile = profiles[1]
            profile["syllabificationPreference"] = setting
            changed[1]["phonology"] = profile
            if version == 8 {
                changed[0]["phonology"] = profiles[0].filter { $0.key != "syllabificationPreference" }
            }
            var invalid = saved
            invalid["schemaVersion"] = version
            invalid["data"] = changed
            try JSONSerialization.data(withJSONObject: invalid).write(to: url)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: url), line: line) {
                switch $0 as? LanguageConfigurationError {
                case let .invalidField(id, path, reason):
                    XCTAssertEqual(id, "ranked", line: line)
                    XCTAssertEqual(path, ["data", "1", "phonology", "syllabificationPreference"], reason, line: line)
                default: XCTFail("Expected a located field error, received \($0)", line: line)
                }
            }
        }
        try check(version: 9, setting: nil)
        try check(version: 9, setting: "first")
        try check(version: 9, setting: NSNull())
        try check(version: 8, setting: "maximalOnset")
    }
}
