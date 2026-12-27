import LingvaKit
import XCTest

final class ConnectedSpeechRuleEvaluationTests: XCTestCase {
    func testAdjacentEditsUseOneSnapshotAndRetainBothSourceOccurrences() throws {
        let move = try ConnectedSpeechRule(id: "move", edit: .moveCoda(Phone("t")))
        let profile = try PhrasePhonology(connectedSpeechRules: [move])
        let language = try variety(profile: profile)
        let reading = try phrase(["closed", "closed", "open"])
        let trace = try language.trace(phrase: reading)
        XCTAssertEqual(trace.syllables.map { $0.first?.onset }, [[], [.realized(Phone("t"))], [.realized(Phone("t"))]])
        XCTAssertEqual(trace.syllables.map { $0.first?.coda }, [[], [], []])
        XCTAssertEqual(trace.connectedSpeechAlignment?.origins, [
            [.wordOutput(.init(word: 0, segment: 0))],
            [.wordOutput(.init(word: 0, segment: 1)), .wordOutput(.init(word: 1, segment: 0))],
            [.wordOutput(.init(word: 1, segment: 1)), .wordOutput(.init(word: 2, segment: 0))]
        ])
    }

    func testConflictsReportTheSingleOnsetOrDeletedReceivingSyllable() throws {
        let move = try ConnectedSpeechRule(id: "move", edit: .moveCoda(Phone("t")))
        let insert = try ConnectedSpeechRule(id: "insert", edit: .insertOnset(Phone("z")))
        let elide = try ConnectedSpeechRule(id: "elide", edit: .elideNucleus(Phone("a")), preceding: .only(["open"]))
        let cases: [([ConnectedSpeechRule], [String], [String])] = [
            ([move, insert], ["closed", "open"], ["move", "insert"]),
            ([move, elide], ["closed", "open", "open"], ["move", "elide"])
        ]
        try cases.forEach { rules, forms, ids in
            let language = try variety(profile: .init(connectedSpeechRules: rules))
            let reading = try phrase(forms)
            XCTAssertThrowsError(try language.realize(phrase: reading)) { error in
                XCTAssertEqual(error as? ConnectedSpeechError, .conflicting(boundary: 1, ruleIDs: ids))
            }
            XCTAssertThrowsError(try language.trace(phrase: reading)) { error in
                XCTAssertEqual(error as? ConnectedSpeechError, .conflicting(boundary: 1, ruleIDs: ids))
            }
        }
    }

    func testExactPhoneGuardPreservesStructuralAmbiguityAndWildcardMovesAllVariants() throws {
        let exact = try ConnectedSpeechRule(id: "move-t", edit: .moveCoda(Phone("t")))
        let wildcard = try ConnectedSpeechRule(id: "move-any", edit: .moveCoda(nil))
        let variation = try AllophonicVariation(conditions: [], outputs: [Phone("t"), Phone("d")])
        let reading = try phrase(["closed", "open"])
        let guarded = try variety(profile: .init(connectedSpeechRules: [exact]), variations: ["t": [variation]])
        XCTAssertThrowsError(try guarded.trace(phrase: reading)) { error in
            XCTAssertEqual(error as? ConnectedSpeechError, .ambiguous(boundary: 1, ruleID: exact.id))
        }

        let general = try variety(profile: .init(connectedSpeechRules: [wildcard]), variations: ["t": [variation]])
        let trace = try general.trace(phrase: reading)
        XCTAssertEqual(trace.wordTraces[0].syllables[0].coda, [.variants([Phone("d"), Phone("t")])])
        XCTAssertEqual(trace.syllables[0][0].coda, [])
        XCTAssertEqual(trace.syllables[1][0].onset, trace.wordTraces[0].syllables[0].coda)
        XCTAssertEqual(trace.connectedSpeechAlignment?.origins[1][0], .wordOutput(.init(word: 0, segment: 1)))
    }

    func testNamedTierReadsTheEarlierPhrasePhoneAndRespectsSplitAndOmittedGroupings() throws {
        let move = try ConnectedSpeechRule(id: "move-d", edit: .moveCoda(Phone("d")), level: "ap")
        let substitution = PhrasePhonology.SegmentRule(target: Phone("t"), following: Phone("a"), output: Phone("d"))
        let language = try variety(profile: .init(segmentRules: [substitution], connectedSpeechRules: [move]))
        let forms = ["closed", "open"]
        let joined = try language.trace(phrase: phrase(forms, tiers: [.init(id: "ap", breaks: [])]))
        XCTAssertEqual(joined.wordTraces[0].syllables[0].coda, [.realized(Phone("t"))])
        XCTAssertEqual(joined.syllables[0][0].coda, [])
        XCTAssertEqual(joined.syllables[1][0].onset, [.realized(Phone("d"))])
        let split = try language.trace(phrase: phrase(forms, tiers: [.init(id: "ap", breaks: [1])]))
        XCTAssertEqual(split.syllables[0][0].coda, [.realized(Phone("d"))])
        XCTAssertNil(split.connectedSpeechAlignment)
        XCTAssertThrowsError(try language.trace(phrase: phrase(forms))) { error in
            XCTAssertEqual(error as? ConnectedSpeechError, .ambiguous(boundary: 1, ruleID: move.id))
        }
    }
}

private extension ConnectedSpeechRuleEvaluationTests {
    func phrase(_ forms: [String], tiers: [PhonologicalPhrase.ProsodicTier] = []) throws -> PhonologicalPhrase {
        try PhonologicalPhrase(id: "reading", forms: forms, boundaries: Array(repeating: .word, count: forms.count - 1), phrasing: tiers)
    }

    func variety(profile: PhrasePhonology, variations: [Phoneme.ID: Set<AllophonicVariation>] = [:]) throws -> Language {
        let inventory = ["a": PhonemeFixture.vowel(id: "a"), "t": PhonemeFixture.consonant(id: "t")]
        let rules = inventory.filter { variations[$0.key] == nil }
            .mapValues { Set([AllophonicRule(conditions: [], output: Phone($0.id))]) }
        let phonology = try Phonology(phonemeRules: rules, phonemes: inventory, variationRules: variations, phrasePhonology: profile)
        let open = try PhonologicalForm(id: "open", syllables: [.init(nucleus: ["a"], stress: .unstressed)])
        let closed = try PhonologicalForm(id: "closed", syllables: [.init(coda: ["t"], nucleus: ["a"], stress: .unstressed)])
        return try Language(id: "rules", name: "Rules", phonologicalForms: [closed.id: closed, open.id: open], phonology: phonology)
    }
}
