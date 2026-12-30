import LingvaKit
import XCTest

final class ConnectedSpeechTests: XCTestCase {
    func testElisionDisplacesTheDeletedAccentAndToneButKeepsTheJunctureEvent() throws {
        let left = Tone.Bearer.syllable(word: 0, syllable: 0)
        let right = Tone.Bearer.syllable(word: 1, syllable: 0)
        let analysis = Tone(occurrences: [
            .init(id: "deleted", toneID: "L", source: .lexical, bearers: [left]),
            .init(id: "retained", toneID: "H", source: .lexical, bearers: [right])
        ])
        let events: [PhonologicalPhrase.Event] = [
            .init(label: "L*", anchor: .syllable(word: 0, syllable: 0)),
            .init(label: "L%", anchor: .boundary(0)),
            .init(label: "L%", anchor: .prosodicEdge(level: "group", index: 1)),
            .init(label: "H*", anchor: .syllable(word: 1, syllable: 0))
        ]
        let language = try french()
        let phrase = try PhonologicalPhrase(id: "elision-with-prosody", forms: ["le", "ami"], boundaries: [.word],
                                             intonation: events, phrasing: [.init(id: "group", breaks: [1])], toneAnalysis: analysis)
        let trace = try language.trace(phrase: phrase)
        let prosody = trace.prosody
        let before = try XCTUnwrap(trace.prosodyBeforeConnectedSpeech)
        XCTAssertEqual(before.tones, [[.specified("L")], [.specified("H"), .unannotated]])
        XCTAssertEqual(before.intonation.map(\.surfaceAnchor), events.map { Optional($0.anchor) })
        XCTAssertEqual(before.toneTrace?.realized.map(\.bearer), [left, right])
        XCTAssertEqual(prosody.tones, [[], [.specified("H"), .unannotated]])
        XCTAssertEqual(prosody.intonation, [
            .init(source: events[0], surfaceAnchor: nil),
            .init(source: events[1], surfaceAnchor: .boundary(0)),
            .init(source: events[2], surfaceAnchor: .prosodicEdge(level: "group", index: 1)),
            .init(source: events[3], surfaceAnchor: .syllable(word: 1, syllable: 0))
        ])
        let tone = try XCTUnwrap(prosody.toneTrace)
        XCTAssertEqual(tone.analysis, analysis)
        XCTAssertEqual(tone.projected.map(\.bearer), [left, right])
        XCTAssertEqual(tone.realized, [.init(bearer: right, targets: [.init(toneID: "H", occurrenceIDs: ["retained"])])])
        XCTAssertEqual(trace.wordTraces[0].syllables.first?.nucleus, [.realized(Phone("ə"))])
    }

    func testFrenchElisionRetainsTheLeftOnsetOriginAndUsesLexicalLicensing() throws {
        // Gabriel & Meisenburg's categorical le + ami and le Hongrois readings.
        // l’homme and le onze hold spelling and lexical licensing apart.
        let le = [surface(onset: ["l"], nucleus: ["ə"])]
        let cases: [([String], [[SyllableRealization]])] = [
            (["le", "ami"], [[], [surface(onset: ["l"], nucleus: ["a"]), surface(onset: ["m"], nucleus: ["i"])]]),
            (["le", "Hongrois"], [le, [surface(nucleus: ["ɔ̃"]), surface(onset: ["ɡ", "ʁ", "w"], nucleus: ["a"])]]),
            (["le", "homme"], [[], [surface(onset: ["l"], nucleus: ["ɔ"], coda: ["m"])]]),
            (["le", "onze"], [le, [surface(nucleus: ["ɔ̃"], coda: ["z"])]])
        ]
        let language = try french()
        try cases.forEach { forms, expected in
            let trace = try language.trace(phrase: reading(forms))
            XCTAssertEqual(trace.syllables, expected)
            guard let alignment = trace.connectedSpeechAlignment else {
                XCTAssertFalse(expected[0].isEmpty)
                return
            }
            XCTAssertTrue(expected[0].isEmpty)
            XCTAssertEqual(alignment.syllableSources[0], [])
            XCTAssertEqual(alignment.origins[0], [])
            XCTAssertEqual(alignment.origins[1].first, .wordOutput(.init(word: 0, segment: 0)))
            XCTAssertFalse(alignment.origins.joined().contains(.wordOutput(.init(word: 0, segment: 1))))
            XCTAssertEqual(alignment.applications.map(\.ruleID), ["elide"])
        }
    }

    func testFrenchLiaisonIntroducesAnOnsetWithRuleProvenance() throws {
        let language = try french()
        let licensed = try language.trace(phrase: reading(["les", "amis"]))
        XCTAssertEqual(licensed.syllables, [
            [surface(onset: ["l"], nucleus: ["e"])],
            [surface(onset: ["z"], nucleus: ["a"]), surface(onset: ["m"], nucleus: ["i"])]
        ])
        let alignment = try XCTUnwrap(licensed.connectedSpeechAlignment)
        XCTAssertEqual(alignment.origins[1], [
            .inserted(ruleID: "liaison", afterWord: 0), .wordOutput(.init(word: 1, segment: 0)),
            .wordOutput(.init(word: 1, segment: 1)), .wordOutput(.init(word: 1, segment: 2))
        ])
        XCTAssertEqual(alignment.applications.map(\.boundary), [1])
        XCTAssertEqual(alignment.applications.map(\.ruleID), ["liaison"])

        let blocked = try language.trace(phrase: reading(["les", "Hongrois"]))
        XCTAssertNil(blocked.connectedSpeechAlignment)
        XCTAssertEqual(blocked.syllables, blocked.wordTraces.map(\.syllables))
    }

    func testFrenchResyllabificationMovesTheExistingCodaAndKeepsItsOrigin() throws {
        let phrase = try reading(["sept", "amis"])
        let language = try french(phrases: [phrase])
        let direct = try language.trace(phrase: phrase)
        let stored = try language.trace(phraseID: phrase.id)
        let analysis = try analyzed(phrase, counts: [3, 3])
        let analyzedTrace = try language.trace(analyzedPhrase: analysis)
        XCTAssertEqual(direct, stored)
        XCTAssertEqual(direct, analyzedTrace.phraseTrace)
        XCTAssertEqual(try language.realize(phrase: phrase), direct.syllables)
        XCTAssertEqual(try language.realize(phraseID: phrase.id), direct.syllables)
        XCTAssertEqual(try language.realize(analyzedPhrase: analysis), direct.syllables)
        XCTAssertEqual(direct.syllables, [
            [surface(onset: ["s"], nucleus: ["ɛ"])],
            [surface(onset: ["t"], nucleus: ["a"]), surface(onset: ["m"], nucleus: ["i"])]
        ])
        XCTAssertEqual(direct.wordTraces[0].syllables, [surface(onset: ["s"], nucleus: ["ɛ"], coda: ["t"])])
        let alignment = try XCTUnwrap(direct.connectedSpeechAlignment)
        XCTAssertEqual(alignment.origins[0], [.wordOutput(.init(word: 0, segment: 0)), .wordOutput(.init(word: 0, segment: 1))])
        XCTAssertEqual(alignment.origins[1].first, .wordOutput(.init(word: 0, segment: 2)))
        XCTAssertEqual(alignment.syllableSources, [[0], [0, 1]])
        XCTAssertEqual(alignment.applications.map(\.ruleID), ["resyllabify"])

        let blocked = try language.trace(phrase: reading(["sept", "Hongrois"]))
        XCTAssertNil(blocked.connectedSpeechAlignment)
        XCTAssertEqual(blocked.syllables, blocked.wordTraces.map(\.syllables))
    }

    func testHardBreakOvertOnsetAndEmptyInterveningWordBlockTheEdit() throws {
        let language = try french()
        let blocked = try [
            reading(["sept", "amis"], boundaries: [.prosodicBreak]),
            reading(["sept", "garçons"]),
            reading(["les", "garçons"]),
            reading(["le", "garçons"]),
            reading(["sept", "empty-output", "amis"])
        ]
        try blocked.forEach { phrase in
            let trace = try language.trace(phrase: phrase)
            XCTAssertNil(trace.connectedSpeechAlignment)
            XCTAssertEqual(trace.syllables, trace.wordTraces.map(\.syllables))
        }
        let empty = try language.trace(phrase: try XCTUnwrap(blocked.last))
        XCTAssertEqual(empty.syllables.map(\.count), [1, 0, 2])
    }

    func testIncompleteDockingAndToneAlternativesFollowOnlyTheSurvivingHost() throws {
        let host = Tone.Bearer.syllable(word: 0, syllable: 0)
        let trigger = Tone.Bearer.syllable(word: 1, syllable: 0)
        let analysis = Tone(occurrences: [
            .init(id: "floating", toneID: "H", source: .grammatical, bearers: []),
            .init(id: "trigger", toneID: "L", source: .lexical, bearers: [trigger])
        ], dockings: [.init(word: 0, occurrenceIDs: ["floating"], mode: .append)])
        let language = try french(toneRules: [.init(target: "H", following: "L", output: "L")])
        let liaison = try PhonologicalPhrase(id: "retain-host", forms: ["les", "amis"], boundaries: [.word], toneAnalysis: analysis)
        let elision = try PhonologicalPhrase(id: "remove-host", forms: ["le", "ami"], boundaries: [.word], toneAnalysis: analysis)

        let retained = try language.trace(phrase: liaison)
        let retainedTone = try XCTUnwrap(retained.prosody.toneTrace)
        XCTAssertNotNil(retained.connectedSpeechAlignment)
        XCTAssertEqual(retained.prosody.tones, [[.undetermined], [.specified("L"), .unannotated]])
        XCTAssertEqual(retainedTone.incompleteBearers, [host])
        XCTAssertEqual(retainedTone.undetermined, [.init(bearer: host, targets: [
            .init(toneID: "H", occurrenceIDs: ["floating"]), .init(toneID: "L", occurrenceIDs: ["floating"])
        ])])

        let removed = try language.trace(phrase: elision)
        let removedTone = try XCTUnwrap(removed.prosody.toneTrace)
        let beforeElision = try XCTUnwrap(removed.prosodyBeforeConnectedSpeech?.toneTrace)
        XCTAssertNotNil(removed.connectedSpeechAlignment)
        XCTAssertEqual(beforeElision.incompleteBearers, retainedTone.incompleteBearers)
        XCTAssertEqual(beforeElision.undetermined, retainedTone.undetermined)
        XCTAssertEqual(removed.prosody.tones, [[], [.specified("L"), .unannotated]])
        XCTAssertEqual(removedTone.analysis, analysis)
        XCTAssertEqual(removedTone.projected, retainedTone.projected)
        XCTAssertEqual(removedTone.incompleteBearers, [])
        XCTAssertEqual(removedTone.undetermined, [])
    }

    func testMovingAMoraicCodaDoesNotReassignItsToneToTheRightNucleus() throws {
        // A synthetic mora tier exercises alignment; the French fixture makes no claim about moraicity.
        let leftNucleus = Tone.Bearer.mora(word: 0, syllable: 0, mora: 0)
        let moved = Tone.Bearer.mora(word: 0, syllable: 0, mora: 1)
        let rightNucleus = Tone.Bearer.mora(word: 1, syllable: 0, mora: 0)
        let analysis = Tone(occurrences: [
            .init(id: "left", toneID: "H", source: .lexical, bearers: [leftNucleus]),
            .init(id: "moved", toneID: "L", source: .lexical, bearers: [moved]),
            .init(id: "right", toneID: "H", source: .lexical, bearers: [rightNucleus])
        ])
        let phrase = try PhonologicalPhrase(id: "mora", forms: ["sept", "amis"], boundaries: [.word], toneAnalysis: analysis)
        let trace = try french().trace(phrase: phrase)
        let tone = try XCTUnwrap(trace.prosody.toneTrace)
        let before = try XCTUnwrap(trace.prosodyBeforeConnectedSpeech?.toneTrace)
        XCTAssertEqual(before.realized.map(\.bearer), [leftNucleus, moved, rightNucleus])
        XCTAssertEqual(before.realized.first { $0.bearer == moved }?.targets, [.init(toneID: "L", occurrenceIDs: ["moved"])])
        XCTAssertEqual(tone.analysis, analysis)
        XCTAssertEqual(tone.projected.map(\.bearer), [leftNucleus, moved, rightNucleus])
        XCTAssertEqual(tone.realized, [
            .init(bearer: leftNucleus, targets: [.init(toneID: "H", occurrenceIDs: ["left"])]),
            .init(bearer: rightNucleus, targets: [.init(toneID: "H", occurrenceIDs: ["right"])])
        ])
    }

    func testOpenEdgeKeepsDeterminedJuncturesAndReportsOnlyVisibleStructuralUncertainty() throws {
        let language = try french()
        let move = try reading(["sept", "amis"])
        XCTAssertEqual(try language.realize(phrase: move, openRight: true), try language.realize(phrase: move))
        let insertion = try reading(["les"])
        XCTAssertEqual(try language.realize(phrase: insertion, openRight: true), try language.realize(phrase: insertion))
        let elision = try reading(["le"])
        XCTAssertThrowsError(try language.trace(phrase: elision, openRight: true)) { error in
            XCTAssertEqual(error as? ConnectedSpeechError, .unresolved(boundary: 1, ruleID: "elide"))
        }
    }
}

private extension ConnectedSpeechTests {
    typealias Tone = PhraseToneAnalysis

    func analyzed(_ phrase: PhonologicalPhrase, counts: [Int]) throws -> AnalyzedPhonologicalPhrase {
        try .init(phrase: phrase, morphemes: counts.enumerated().map { word, count in
            .init(grammaticalWordID: String(word), morphemeID: phrase.forms[word], spans: [.init(wordIndex: word, segments: 0..<count)])
        })
    }

    func french(phrases: [PhonologicalPhrase] = [], toneRules: [PhrasePhonology.ToneRule] = []) throws -> Language {
        let vocabulary = try [
            form("sept", [syllable(onset: ["s"], nucleus: "ɛ", coda: ["t"])]),
            form("les", [syllable(onset: ["l"], nucleus: "e")]),
            form("le", [syllable(onset: ["l"], nucleus: "ə")]),
            form("amis", [syllable(nucleus: "a"), syllable(onset: ["m"], nucleus: "i")]),
            form("ami", [syllable(nucleus: "a"), syllable(onset: ["m"], nucleus: "i")]),
            form("Hongrois", [syllable(nucleus: "ɔ̃"), syllable(onset: ["ɡ", "ʁ", "w"], nucleus: "a")]),
            form("homme", [syllable(nucleus: "ɔ", coda: ["m"])]),
            form("onze", [syllable(nucleus: "ɔ̃", coda: ["z"])]),
            form("garçons", [syllable(onset: ["ɡ"], nucleus: "a", coda: ["ʁ"]), syllable(onset: ["s"], nucleus: "ɔ̃")]),
            form("empty-output", [syllable(nucleus: "ɨ")])
        ]
        let vowels = ["a", "e", "i", "ɛ", "ə", "ɔ", "ɔ̃", "ɨ"]
        let inventory = vowels.map(PhonemeFixture.vowel(id:)) + ["s", "t", "l", "m", "ɡ", "ʁ", "w", "z"].map(PhonemeFixture.consonant(id:))
        let profile = try PhrasePhonology(accentLabels: ["H*", "L*"], boundaryLabels: ["L%"], toneRules: toneRules,
                                         connectedSpeechRules: frenchRules())
        let phonology = try Phonology(
            phonemeRules: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, [.init(conditions: [], output: Phone($0.id))]) }),
            phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }), toneIDs: ["H", "L"],
            moraicAnalysis: .init(nucleusMoras: Dictionary(uniqueKeysWithValues: vowels.map { ($0, .one) }), moraicCodas: ["t"]),
            sequenceRules: [try SequenceRule(id: "omit-control", pattern: [.id("ɨ")], output: [])], phrasePhonology: profile
        )
        return try .init(id: "fra", name: "French", phonologicalForms: Dictionary(uniqueKeysWithValues: vocabulary.map { ($0.id, $0) }),
                         phonologicalPhrases: Dictionary(uniqueKeysWithValues: phrases.map { ($0.id, $0) }), phonology: phonology)
    }

    func frenchRules() throws -> [ConnectedSpeechRule] {
        let eligible = ConnectedSpeechRule.FormSelection.excluding(["Hongrois", "onze"])
        return try [
            .init(id: "resyllabify", edit: .moveCoda(Phone("t")), preceding: .only(["sept"]), following: eligible),
            .init(id: "liaison", edit: .insertOnset(Phone("z")), preceding: .only(["les"]), following: eligible),
            .init(id: "elide", edit: .elideNucleus(Phone("ə")), preceding: .only(["le"]), following: eligible)
        ]
    }

    func form(_ id: String, _ syllables: PhonologicalWord) throws -> PhonologicalForm {
        try .init(id: id, syllables: syllables)
    }

    func reading(_ forms: [String], boundaries: [PhonologicalPhrase.Boundary]? = nil) throws -> PhonologicalPhrase {
        try .init(id: forms.joined(separator: "-"), forms: forms, boundaries: boundaries ?? Array(repeating: .word, count: forms.count - 1))
    }

    func surface(onset: [String] = [], nucleus: [String], coda: [String] = []) -> SyllableRealization {
        .init(coda: coda.map { .realized(Phone($0)) }, nucleus: nucleus.map { .realized(Phone($0)) }, onset: onset.map { .realized(Phone($0)) })
    }

    func syllable(onset: [Phoneme.ID] = [], nucleus: Phoneme.ID, coda: [Phoneme.ID] = []) throws -> Syllable {
        try .init(coda: coda, nucleus: [nucleus], onset: onset, stress: .unstressed)
    }
}
