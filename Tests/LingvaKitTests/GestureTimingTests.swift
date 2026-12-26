import Foundation
import LingvaKit
import XCTest

final class GestureTimingTests: XCTestCase {
    func testFijianVudiHasOneMedialPrenasalizedStop() throws {
        // Riehl (2008), PDF p. 25, gives [vuⁿdi] ‘banana’ with a single medial stop.
        let stop = consonant("d", nasality: .unspecified, place: .dental)
        let bilabial = Consonant(manner: .fricative, primaryPlace: .bilabial, airstream: .pulmonicEgressive, aspiration: .unspecified)
        let v = Phoneme(id: "v", kind: .consonant(bilabial), phonation: .modal, nasality: .oral, quantity: .unmarked)
        let phonology = try Phonology(
            phonemeRules: ["d": [AllophonicRule(conditions: [], output: Phone("ⁿd"))]],
            phonemes: ["d": stop, "v": v, "i": vowel("i", backness: .front), "u": vowel("u", backness: .back)]
        )
        let form = try PhonologicalForm(id: "vudi", syllables: [
            Syllable(nucleus: ["u"], onset: ["v"], stress: .unannotated), Syllable(nucleus: ["i"], onset: ["d"], stress: .unannotated)
        ])
        let language = try Language(id: "fj", name: "Fijian", phonologicalForms: [form.id: form], phonology: phonology)
        try withURL { url in
            try language.save(to: url)
            let loaded = try Language.load(from: url)
            let restored = try XCTUnwrap(loaded.phonologicalForms[form.id])
            XCTAssertEqual(restored.syllables.flatMap { $0.onset + $0.nucleus + $0.coda }, ["v", "u", "d", "i"])
            let realization = try loaded.phonology.realize(phonologicalWord: restored.syllables)
            XCTAssertEqual(realization.last?.onset, [.realized(Phone("ⁿd"))])
            let d = try XCTUnwrap(loaded.phonology.phonemes["d"])
            XCTAssertFalse(Phoneme.Test.consonant(.gestureTiming(.nasalAirflow, .initial)).matches(d))
        }
    }

    func testGlottalTimingConditionsARealizationWhilePlaceAndMannerStayConstant() throws {
        let early = consonant("early", nasality: .nasal, phonation: .unspecified, timing: [.glottalConstriction: .initial])
        let late = consonant("late", nasality: .nasal, phonation: .unspecified, timing: [.glottalConstriction: .final])
        let triggers = PhonemeClass(id: "preglottalizedNasals", predicates: [
            .consonant(.gestureTiming(.glottalConstriction, .initial)), .nasality(.nasal)
        ])
        let previous = AllophonicRule.Neighbour(direction: .previous, domain: .sameSyllable)
        let rule = AllophonicRule(conditions: [.neighbour(previous, matches: .memberOf(triggers.id))], output: Phone("ḭ"))
        let profile = try Phonology(elsewherePhones: ["i": Phone("i")], phonemeClasses: [triggers.id: triggers],
                                    phonemeRules: ["i": [rule]], phonemes: [early.id: early, late.id: late, "i": vowel("i", backness: .front)])
        let language = Language(id: "test", name: "Glottal timing comparison", phonology: profile)
        try withURL { url in
            try language.save(to: url)
            let loaded = try Language.load(from: url).phonology
            try [(early.id, "ḭ"), (late.id, "i")].forEach { id, output in
                let syllable = try Syllable(nucleus: ["i"], onset: [id], stress: .unannotated)
                XCTAssertEqual(try loaded.realize(phonologicalWord: [syllable]).first?.nucleus, [.realized(Phone(output))])
                let nasal = try XCTUnwrap(loaded.phonemes[id])
                XCTAssertTrue(Phoneme.Test.consonant(.primaryPlace(.alveolar)).matches(nasal))
                XCTAssertTrue(Phoneme.Test.consonant(.manner(.stop)).matches(nasal))
                XCTAssertTrue(Phoneme.Test.phonation(.unspecified).matches(nasal))
                XCTAssertFalse(Phoneme.Test.phonation(.creaky).matches(nasal))
                XCTAssertEqual(Phoneme.Test.consonant(.gestureTiming(.glottalConstriction, .final)).matches(nasal), id == late.id)
            }
        }
    }

    func testInvalidTimingAndUnderspecificationReportTheirAuthoredField() throws {
        let inventoryPath = ["data", "phonology", "phonemes", "d"]
        let timingPath = inventoryPath + ["kind", "consonant", "gestureTiming"]
        let predicatePath = ["data", "phonology", "phonemeClasses", "nasals", "predicates", "0"]
        let validTiming = #","gestureTiming":{"nasalAirflow":"initial"}"#
        let predicate = #"{"kind":"consonantGestureTiming","value":"nasalAirflow","at":"initial"}"#
        try withURL { url in
            func check(version: Int = 10, timing: String = "", nasality: String = "oral", phonation: String = "modal",
                       predicate: String = "", path: [String], line: UInt = #line) throws {
                let json = #"""
                    {"schemaVersion":\#(version),"kind":"language","data":{"id":"test","name":"Test","phonologicalForms":{},"phonology":{
                    "syllabificationPreference":"unranked","moraicAnalysis":null,"primaryStressRule":null,"weightCriterion":null,
                    "syllablePatterns":{},"toneIDs":[],"classRules":{},"elsewherePhones":{},"phonemeRules":{},
                    "phonemeClasses":{"nasals":{"id":"nasals","predicates":[\#(predicate)]}},"phonemes":{"d":{"id":"d","nasality":"\#(nasality)",
                    "phonation":"\#(phonation)","quantity":"unmarked","kind":{"consonant":{"manner":"stop","aspiration":"unspecified",
                    "primaryPlaces":["alveolar"],"secondaryArticulations":[],"airstream":"pulmonicEgressive"\#(timing)}}}}}}}
                    """#
                try Data(json.utf8).write(to: url)
                XCTAssertThrowsError(try Language.load(from: url), line: line) { error in
                    switch error as? LanguageConfigurationError {
                    case let .invalidField(id, actual, reason):
                        XCTAssertEqual(id, "test", line: line)
                        XCTAssertEqual(actual, path, reason, line: line)
                    default: XCTFail("Expected a field error, got \(error)", line: line)
                    }
                }
            }
            try check(timing: #","gestureTiming":{}"#, path: timingPath)
            try check(timing: #","gestureTiming":null"#, path: timingPath)
            try check(timing: #","gestureTiming":{"rounding":"final"}"#, path: timingPath + ["rounding"])
            try check(timing: #","gestureTiming":{"nasalAirflow":"brief"}"#, path: timingPath + ["nasalAirflow"])
            try check(timing: #","gestureTiming":{"oralClosure":"initial","oralClosure":"final"}"#, path: timingPath + ["oralClosure"])
            try check(predicate: #"{"kind":"consonantGestureTiming","value":"oralClosure"}"#, path: predicatePath + ["at"])
            try check(predicate: #"{"kind":"consonantGestureTiming","value":"rounding","at":"initial"}"#, path: predicatePath + ["value"])
            try check(predicate: #"{"kind":"consonantGestureTiming","value":"nasalAirflow","at":"brief"}"#, path: predicatePath + ["at"])
            try check(version: 9, timing: validTiming, path: timingPath)
            try check(version: 9, nasality: "unspecified", path: inventoryPath + ["nasality"])
            try check(version: 9, phonation: "unspecified", path: inventoryPath + ["phonation"])
            try check(version: 9, predicate: predicate, path: predicatePath + ["kind"])
            try check(version: 9, predicate: #"{"kind":"nasality","value":"unspecified"}"#, path: predicatePath + ["value"])
            try check(version: 9, predicate: #"{"kind":"phonation","value":"unspecified"}"#, path: predicatePath + ["value"])
        }
    }

    func testPrenasalizedStopAndClusterRetainTheirOccurrenceCountsAndTimedClasses() throws {
        let contour = consonant("nd", nasality: .unspecified, timing: [.nasalAirflow: .initial, .oralClosure: .throughout])
        let nasal = consonant("n", nasality: .nasal, timing: [.nasalAirflow: .throughout, .oralClosure: .throughout])
        let earlyNasal = Phoneme.Test.consonant(.gestureTiming(.nasalAirflow, .initial))
        let closure = Phoneme.Test.consonant(.gestureTiming(.oralClosure, .throughout))
        let single = PhonemeClass(id: "prenasalizedStops", predicates: [earlyNasal, closure])
        let phonology = try Phonology(
            phonemeClasses: [single.id: single],
            phonemes: [contour.id: contour, nasal.id: nasal, "d": consonant("d", nasality: .oral), "i": vowel("i", backness: .front)],
            syllablePatterns: [.onset: [[.memberOf(single.id)], [.feature(.consonant(.gestureTiming(.nasalAirflow, .throughout))), .id("d")]]]
        )
        let unit = try PhonologicalForm(id: "unit", syllables: [Syllable(nucleus: ["i"], onset: ["nd"], stress: .unannotated)])
        let cluster = try PhonologicalForm(id: "cluster", syllables: [Syllable(nucleus: ["i"], onset: ["n", "d"], stress: .unannotated)])
        let language = try Language(id: "test", name: "Segment count comparison", phonologicalForms: [unit.id: unit, cluster.id: cluster], phonology: phonology)
        try withURL { url in
            try language.save(to: url)
            let bytes = try Data(contentsOf: url)
            let loaded = try Language.load(from: url)
            XCTAssertEqual(try XCTUnwrap(loaded.phonologicalForms[unit.id]?.syllables.first).onset, ["nd"])
            XCTAssertEqual(try XCTUnwrap(loaded.phonologicalForms[cluster.id]?.syllables.first).onset, ["n", "d"])
            let members = loaded.phonology.phonemes.values
            XCTAssertEqual(Set(members.filter(earlyNasal.matches).map(\.id)), ["nd"])
            XCTAssertEqual(Set(members.filter(closure.matches).map(\.id)), ["n", "nd"])
            XCTAssertEqual(Set(members.filter(Phoneme.Test.nasality(.unspecified).matches).map(\.id)), ["nd"])
            XCTAssertEqual(Set(members.filter(Phoneme.Test.nasality(.nasal).matches).map(\.id)), ["n"])
            let invalid = try Syllable(nucleus: ["i"], onset: ["n"], stress: .unannotated)
            XCTAssertThrowsError(try loaded.phonology.validate(phonologicalWord: [invalid]))
            XCTAssertEqual(loaded, language)
            try loaded.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
    }
}

private extension GestureTimingTests {
    func consonant(_ id: String, nasality: Phoneme.Nasality, phonation: Phoneme.Phonation = .modal,
                   place: Consonant.PlaceOfArticulation = .alveolar, timing: [Consonant.Gesture: Consonant.Timing] = [:]) -> Phoneme {
        let description = Consonant(manner: .stop, primaryPlace: place, airstream: .pulmonicEgressive,
                                    aspiration: .unspecified, gestureTiming: timing)
        return Phoneme(id: id, kind: .consonant(description), phonation: phonation, nasality: nasality, quantity: .unmarked)
    }

    func vowel(_ id: String, backness: Vowel.Backness) -> Phoneme {
        let quality = Vowel.Quality(height: .close, backness: backness, rounding: backness == .back ? .rounded : .unrounded, tongueRoot: .unmarked)
        return Phoneme(id: id, kind: .vowel(Vowel(initialQuality: quality)), phonation: .modal, nasality: .oral, quantity: .unmarked)
    }

    func withURL(_ body: (URL) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try body(url)
    }
}
