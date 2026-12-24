import Foundation
import LingvaKit
import XCTest

final class ClassNeighbourTests: XCTestCase {
    func testClassNeighbourUsesBothFeaturesAtTheSameVowelTarget() throws {
        let front = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let back = Vowel.Quality(height: .close, backness: .back, rounding: .rounded, tongueRoot: .unmarked)
        let open = Vowel.Quality(height: .openMid, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let vowels = PhonemeClass(
            id: "closeFront", predicates: [.vowel(.height(.close, at: .initial)), .vowel(.backness(.front, at: .initial))]
        )
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let rule = AllophonicRule(conditions: [.neighbour(next, matches: .memberOf(vowels.id))], output: Phone("tʲ"))
        let inventory = [
            "i": vowel("i", initial: front), "uɛ": vowel("uɛ", initial: back, subsequent: [open]),
            "t": consonant("t", place: .alveolar)
        ]
        let rules = try ["t": AllophonicRuleSet(elsewhere: Phone("t"), rules: [rule])]
        let phonology = try Phonology(allophonicRules: rules, phonemeClasses: [vowels.id: vowels], phonemes: inventory)
        let target = try Syllable(coda: ["t"], nucleus: ["i"], stress: .unstressed)
        let yes = try Syllable(nucleus: ["i"], stress: .unstressed)
        let no = try Syllable(nucleus: ["uɛ"], stress: .unstressed)

        XCTAssertEqual(try phonology.realize(phonologicalWord: [target, yes])[0].coda, [.realized(Phone("tʲ"))])
        XCTAssertEqual(try phonology.realize(phonologicalWord: [target, no])[0].coda, [.realized(Phone("t"))])
        XCTAssertEqual(try phonology.realize(phonologicalWord: [target])[0].coda, [.realized(Phone("t"))])
        XCTAssertEqual(try phonology.realize(target).coda, [.undetermined])

        let contradictory = AllophonicRule(
            conditions: rule.conditions.union([.neighbour(next, matches: .feature(.isConsonant))]), output: rule.output
        )
        let impossible = try Phonology(
            allophonicRules: ["t": AllophonicRuleSet(elsewhere: Phone("t"), rules: [contradictory])],
            phonemeClasses: [vowels.id: vowels], phonemes: inventory
        )
        XCTAssertEqual(try impossible.realize(target).coda, [.realized(Phone("t"))])
        XCTAssertTrue(impossible.authoringDiagnostics.contains { diagnostic in
            switch diagnostic {
            case let .unreachableRule(target, reported, _): target == "t" && reported == contradictory
            default: false
            }
        })

        let revised = PhonemeClass(id: vowels.id, predicates: [.vowel(.backness(.back, at: .initial))])
        let other = try Phonology(allophonicRules: rules, phonemeClasses: [vowels.id: revised], phonemes: inventory)
        XCTAssertNotEqual(other, phonology)
        XCTAssertEqual(try other.realize(phonologicalWord: [target, no])[0].coda, [.realized(Phone("tʲ"))])
    }

    func testClassTargetsRealizeEnglishStopsWithTheirOwnPhones() throws {
        let phonology = try englishStops()
        let examples = [("p", "ɪ", "n"), ("t", "ɑ", "p"), ("k", "ɪ", "n")]
        try examples.forEach { stop, vowel, coda in
            // pin/spin, top/stop and kin/skin
            let simple = try Syllable(coda: [coda], nucleus: [vowel], onset: [stop], stress: .primary)
            let cluster = try Syllable(coda: [coda], nucleus: [vowel], onset: ["s", stop], stress: .primary)
            XCTAssertEqual(try phonology.realize(phonologicalWord: [simple])[0].onset, [.realized(Phone(stop + "ʰ"))])
            XCTAssertEqual(try phonology.realize(phonologicalWord: [cluster])[0].onset, [.unmapped, .realized(Phone(stop))])
        }
        let unknownStress = try Syllable(nucleus: ["ɪ"], onset: ["p"], stress: .unannotated)
        XCTAssertEqual(try phonology.realize(unknownStress).onset, [.undetermined])
        XCTAssertEqual(Set(phonology.allophonicRules.keys), ["p", "t", "k"])
    }

    func testConfigurationPreservesAuthoredClassRulesAndRejectsInvalidMemberTables() throws {
        let phonology = try englishStops()
        let language = Language(id: "test", name: "Test", phonology: phonology)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }

        try language.save(to: url)
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let data = try XCTUnwrap(file["data"] as? [String: Any])
        let saved = try XCTUnwrap(data["phonology"] as? [String: Any])
        XCTAssertEqual(file["schemaVersion"] as? Int, 5)
        XCTAssertEqual(Set(saved.keys), ["phonemes", "phonemeRules", "phonemeClasses", "classRules", "elsewherePhones"])
        let groups = try XCTUnwrap(saved["classRules"] as? [String: [[String: Any]]])
        let rule = try XCTUnwrap(groups["stops"]?.first)
        let loaded = try Language.load(from: url)
        XCTAssertEqual(loaded, language)
        XCTAssertEqual(loaded.phonology.classRules, phonology.classRules)
        XCTAssertTrue(loaded.phonology.phonemeRules.isEmpty)

        try ["classRules", "elsewherePhones", "phonemeClasses", "phonemeRules", "phonemes"].forEach { field in
            var missing = saved
            missing.removeValue(forKey: field)
            try writeConfiguration(file: file, data: data, phonology: missing, to: url)
            assertInvalidField(in: url, pathPrefix: ["data", "phonology", field])
        }

        let tables = [
            ["k": Phone("kʰ"), "t": Phone("tʰ")],
            ["k": Phone("kʰ"), "p": Phone("pʰ"), "s": Phone("sʰ"), "t": Phone("tʰ")]
        ]
        try tables.forEach { table in
            let invalid = ClassAllophonicRule(conditions: [.firstInOnset], output: .byMember(table))
            XCTAssertThrowsError(try Phonology(
                classRules: ["stops": [invalid]], phonemeClasses: phonology.phonemeClasses, phonemes: phonology.phonemes
            ))
            let output = try JSONSerialization.jsonObject(with: JSONEncoder().encode(invalid.output))
            let changedRule = rule.merging(["output": output]) { _, new in new }
            let changed = saved.merging(["classRules": ["stops": [changedRule]]]) { _, new in new }
            try writeConfiguration(file: file, data: data, phonology: changed, to: url)
            assertInvalidField(in: url, pathPrefix: ["data", "phonology", "classRules", "stops", "0", "output"])
        }

        let dangling = saved.merging(["phonemeClasses": [String: Any]()]) { _, new in new }
        try writeConfiguration(file: file, data: data, phonology: dangling, to: url)
        assertInvalidField(in: url, pathPrefix: ["data", "phonology", "classRules", "stops"])

        let duplicate = try JSONSerialization.data(withJSONObject: file, options: [.sortedKeys])
        let compact = String(decoding: duplicate, as: UTF8.self)
        let duplicateClasses = compact.replacingOccurrences(
            of: #""phonemeClasses":{"#, with: #""phonemeClasses":{"stops":{},"#
        )
        XCTAssertNotEqual(duplicateClasses, compact)
        try Data(duplicateClasses.utf8).write(to: url)
        assertInvalidField(in: url, pathPrefix: ["data", "phonology", "phonemeClasses", "stops"])
    }

    func testDanglingNeighbourAndDuplicatePredicateReportTheirConfigurationPaths() throws {
        let stops = PhonemeClass(id: "stops", predicates: [.consonant(.manner(.stop))])
        let next = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let rule = AllophonicRule(conditions: [.neighbour(next, matches: .memberOf(stops.id))], output: Phone("p"))
        let inventory = ["p": consonant("p", place: .bilabial)]
        XCTAssertThrowsError(try Phonology(phonemeRules: ["p": [rule]], phonemes: inventory)) { error in
            XCTAssertEqual(error as? LanguageConfigurationError, .unknownPhonemeClass(id: stops.id))
        }
        let phonology = try Phonology(
            phonemeClasses: [stops.id: stops], phonemeRules: ["p": [rule]], phonemes: inventory
        )
        let language = Language(id: "test", name: "Test", phonology: phonology)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }

        try language.save(to: url)
        XCTAssertEqual(try Language.load(from: url), language)
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let data = try XCTUnwrap(file["data"] as? [String: Any])
        let saved = try XCTUnwrap(data["phonology"] as? [String: Any])
        let dangling = saved.merging(["phonemeClasses": [String: Any]()]) { _, new in new }
        try writeConfiguration(file: file, data: data, phonology: dangling, to: url)
        assertInvalidField(in: url, pathPrefix: ["data", "phonology", "phonemeRules", "p", "0", "conditions", "0", "matches", "value"])

        let classes = try XCTUnwrap(saved["phonemeClasses"] as? [String: [String: Any]])
        let definition = try XCTUnwrap(classes[stops.id])
        let predicates = try XCTUnwrap(definition["predicates"] as? [[String: Any]])
        let duplicate = definition.merging(["predicates": predicates + predicates]) { _, new in new }
        let repeated = saved.merging(["phonemeClasses": [stops.id: duplicate]]) { _, new in new }
        try writeConfiguration(file: file, data: data, phonology: repeated, to: url)
        assertInvalidField(in: url, pathPrefix: ["data", "phonology", "phonemeClasses", stops.id, "predicates", "1"])
    }

    func testEmptyClassTargetReportsItsUnreachableRules() throws {
        let vowels = PhonemeClass(id: "vowels", predicates: [.isVowel])
        let rule = ClassAllophonicRule(conditions: [], output: .fixed(Phone("i")))
        let phonology = try Phonology(
            classRules: [vowels.id: [rule]], phonemeClasses: [vowels.id: vowels],
            phonemes: ["p": consonant("p", place: .bilabial)]
        )
        XCTAssertEqual(phonology.authoringDiagnostics, [.emptyTargetClass(id: vowels.id)])
        XCTAssertTrue(phonology.allophonicRules.isEmpty)
    }

    func testMixedCollectionUsesTheSameVersionFiveShapeForEveryLanguage() throws {
        let stops = try englishStops()
        let plain = try Phonology(phonemes: stops.phonemes)
        let languages = [
            Language(id: "plain", name: "Plain", phonology: plain),
            Language(id: "stops", name: "Stops", phonology: stops)
        ]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }

        try LanguageConfiguration(languages: languages).save(to: url)
        let bytes = try Data(contentsOf: url)
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        XCTAssertEqual(file["schemaVersion"] as? Int, 5)
        let entries = try XCTUnwrap(file["data"] as? [[String: Any]])
        XCTAssertEqual(entries.count, languages.count)
        try entries.forEach { entry in
            let phonology = try XCTUnwrap(entry["phonology"] as? [String: Any])
            XCTAssertEqual(Set(phonology.keys), ["phonemes", "phonemeRules", "classRules", "phonemeClasses", "elsewherePhones"])
        }
        let reloaded = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(reloaded.languages, languages)
        try reloaded.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)
    }

    func testNewFeatureAloneSelectsVersionFiveWhileExistingMatcherKeepsVersionFour() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let id = "p"
        let inventory = [id: consonant(id, place: .bilabial)]
        let examples: [(AllophonicRule.NeighbourMatch, Int)] = [
            (.feature(.phonation(.voiceless)), 5), (.feature(.consonant(.manner(.stop))), 4), (.id(id), 4)
        ]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }

        try examples.forEach { matcher, version in
            let rule = AllophonicRule(conditions: [.neighbour(next, matches: matcher)], output: Phone("p"))
            let phonology = try Phonology(phonemeRules: [id: [rule]], phonemes: inventory)
            let language = Language(id: "test", name: "Test", phonology: phonology)
            try language.save(to: url)
            let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            XCTAssertEqual(file["schemaVersion"] as? Int, version)
            XCTAssertEqual(try Language.load(from: url), language)
        }
    }

    func testOverlappingClassAndPhonemeRulesAggregateDistinctOutputsBeforeElsewhere() throws {
        let reference = try englishStops()
        let labial = PhonemeClass(id: "labials", predicates: [.consonant(.primaryPlace(.bilabial))])
        let same = ClassAllophonicRule(conditions: [.firstInOnset], output: .fixed(Phone("pʰ")))
        let direct = AllophonicRule(conditions: [.inConstituent(.onset)], output: Phone("p"))
        let phonology = try Phonology(
            classRules: reference.classRules.merging([labial.id: [same]]) { $0.union($1) },
            elsewherePhones: reference.elsewherePhones,
            phonemeClasses: reference.phonemeClasses.merging([labial.id: labial]) { _, added in added },
            phonemeRules: ["p": [direct]], phonemes: reference.phonemes
        )
        let word = try Syllable(coda: ["p"], nucleus: ["ɪ"], onset: ["p"], stress: .primary)
        let realized = try phonology.realize(phonologicalWord: [word])[0]
        XCTAssertEqual(realized.onset, [.ambiguous([Phone("p"), Phone("pʰ")])])
        XCTAssertEqual(realized.coda, [.realized(Phone("p"))])
    }
}

private extension ClassNeighbourTests {
    func assertInvalidField(in url: URL, pathPrefix: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try Language.load(from: url), file: file, line: line) { error in
            switch error as? LanguageConfigurationError {
            case let .invalidField(id, path, _):
                XCTAssertEqual(id, "test", file: file, line: line)
                XCTAssertTrue(path.starts(with: pathPrefix), "Got \(path)", file: file, line: line)
            default: XCTFail("Expected a field error, got \(error)", file: file, line: line)
            }
        }
    }

    func consonant(
        _ id: String, place: Consonant.PlaceOfArticulation, manner: Consonant.MannerOfArticulation = .stop,
        phonation: Phoneme.Phonation = .voiceless, nasality: Phoneme.Nasality = .oral
    ) -> Phoneme {
        Phoneme(
            id: id, kind: .consonant(.init(
                manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unspecified
            )), phonation: phonation, nasality: nasality, quantity: .unmarked
        )
    }

    func englishStops() throws -> Phonology {
        let stops = PhonemeClass(
            id: "stops", predicates: [.consonant(.manner(.stop)), .nasality(.oral), .phonation(.voiceless)]
        )
        let phones = ["p": Phone("pʰ"), "t": Phone("tʰ"), "k": Phone("kʰ")]
        let rule = ClassAllophonicRule(conditions: [.firstInOnset, .inStressedSyllable], output: .byMember(phones))
        return try Phonology(
            classRules: [stops.id: [rule]], elsewherePhones: ["p": Phone("p"), "t": Phone("t"), "k": Phone("k")],
            phonemeClasses: [stops.id: stops], phonemes: [
                "k": consonant("k", place: .velar),
                "n": consonant("n", place: .alveolar, phonation: .modal, nasality: .nasal),
                "p": consonant("p", place: .bilabial), "s": consonant("s", place: .alveolar, manner: .fricative),
                "t": consonant("t", place: .alveolar),
                "ɑ": vowel("ɑ", initial: .init(height: .open, backness: .back, rounding: .unrounded, tongueRoot: .unmarked)),
                "ɪ": vowel("ɪ", initial: .init(height: .nearClose, backness: .nearFront, rounding: .unrounded, tongueRoot: .unmarked))
            ]
        )
    }

    func vowel(_ id: String, initial: Vowel.Quality, subsequent: [Vowel.Quality] = []) -> Phoneme {
        Phoneme(
            id: id, kind: .vowel(.init(initialQuality: initial, subsequentQualities: subsequent)),
            phonation: .modal, nasality: .oral, quantity: .unmarked
        )
    }

    func writeConfiguration(file: [String: Any], data: [String: Any], phonology: [String: Any], to url: URL) throws {
        let changedData = data.merging(["phonology": phonology]) { _, new in new }
        let changedFile = file.merging(["data": changedData]) { _, new in new }
        try JSONSerialization.data(withJSONObject: changedFile).write(to: url)
    }
}
