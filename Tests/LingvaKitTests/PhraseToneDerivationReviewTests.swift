import LingvaKit
import XCTest

final class PhraseToneDerivationReviewTests: XCTestCase {
    func testCyclesEliminateAMissingTriggerThatWasRewrittenOnEveryRelevantReading() throws {
        let third = try form("third", tones: [0: .specified("3")])
        let unknown = try form("unknown")
        let sandhi = try form("sandhi", tones: [0: .specified("s")])
        let toneless = try form("toneless", tones: [0: .toneless])
        let language = try language([third, unknown, sandhi, toneless], rules: [.init(target: "3", following: "3", output: "s")])
        let tiers: [PhonologicalPhrase.ProsodicTier] = [.init(id: "fine", breaks: [1]), .init(id: "broad", breaks: [])]
        let controls: [(PhonologicalForm, PhraseProsody.Tone)] = [
            (third, .specified("s")), (sandhi, .specified("s")), (toneless, .toneless), (unknown, .unannotated)
        ]
        try controls.forEach { middle, tone in
            let result = try trace(language, [third, middle, third], tiers: tiers, analysis: .init(sandhiCycles: tiers.map(\.id)))
            XCTAssertEqual(result.prosody.tones, [[.specified("3")], [tone], [.specified("3")]])
            let rich = try XCTUnwrap(result.prosody.toneTrace)
            XCTAssertTrue(rich.undetermined.isEmpty)
            if middle == unknown {
                XCTAssertFalse(rich.realized.contains { $0.bearer == .syllable(word: 1, syllable: 0) })
            }
        }
    }

    func testCyclesReuseTheSameUnchangedDonorChoiceAcrossTwoSwaps() throws {
        let initial = try form("initial", tones: [0: .specified("A")])
        let unknown = try form("unknown")
        let donor = try form("donor", tones: [0: .specified("X")])
        let language = try language([initial, unknown, donor], rules: [
            .init(target: "A", following: "X", output: "B"),
            .init(target: "B", following: "X", output: "A")
        ])
        let tiers: [PhonologicalPhrase.ProsodicTier] = [.init(id: "fine", breaks: []), .init(id: "broad", breaks: [])]

        let once = try trace(language, [initial, unknown], tiers: tiers, analysis: .init(sandhiCycles: ["fine"]))
        XCTAssertEqual(once.prosody.tones, [[.undetermined], [.unannotated]])
        XCTAssertEqual(once.prosody.toneTrace?.undetermined.first?.targets.map(\.toneID), ["A", "B"])

        let twice = try trace(language, [initial, unknown], tiers: tiers, analysis: .init(sandhiCycles: ["fine", "broad"]))
        XCTAssertEqual(twice.prosody.tones, [[.specified("A")], [.unannotated]])
        XCTAssertEqual(twice.prosody.toneTrace?.undetermined, [])
        XCTAssertEqual(try trace(language, [initial, donor], tiers: tiers,
                                 analysis: .init(sandhiCycles: ["fine"])).prosody.tones.first, [.specified("B")])

        let words = Array(repeating: [initial, unknown], count: 256).flatMap { $0 }
        let boundaries: [PhonologicalPhrase.Boundary] = (1..<words.count).map { $0.isMultiple(of: 2) ? .prosodicBreak : .word }
        let repeated = try trace(language, words, boundaries: boundaries, tiers: tiers, analysis: .init(sandhiCycles: ["fine", "broad"]))
        XCTAssertEqual(repeated.prosody.tones, Array(repeating: [[.specified("A")], [.unannotated]], count: 256).flatMap { $0 })
    }

    func testEmptyAnalysisPreservesPossibleSyllableTriggersAfterAMoraArrives() throws {
        let move = try SequenceRule(id: "move", pattern: [.id("i"), .id("a")], output: [
            .init(material: .input(0), placement: .input(0), moras: .inherit(1))
        ])
        let incoming = MoraAddress(syllableIndex: 1, moraIndex: 0)
        let own = MoraAddress(syllableIndex: 0, moraIndex: 0)
        let leading = try form("leading", nuclei: ["u"], tones: [0: .specified("A")])
        let unknown = try form("unknown", nuclei: ["i", "a"], moras: [incoming: .specified("X")])
        let explicit = try form("explicit", nuclei: ["i", "a"], tones: [0: .specified("A")], moras: [incoming: .specified("X")])
        let toneless = try form("toneless", nuclei: ["i", "a"], tones: [0: .toneless], moras: [incoming: .specified("X")])
        let moraOnly = try form("moraOnly", nuclei: ["i"], moras: [own: .specified("X")])
        let rule = PhrasePhonology.ToneRule(target: "A", following: "A", output: "B")
        let language = try language([leading, unknown, explicit, toneless, moraOnly], rules: [rule], sequence: [move])
        let cases: [(PhonologicalForm, [PhraseProsody.Tone])] = [
            (unknown, [.undetermined, .unannotated]), (explicit, [.specified("B"), .specified("A")]),
            (toneless, [.specified("A"), .toneless]), (moraOnly, [.specified("A"), .unannotated])
        ]
        try cases.forEach { host, tones in
            let legacy = try trace(language, [leading, host])
            let overlay = try trace(language, [leading, host], analysis: .init())
            XCTAssertEqual(legacy.prosody.tones.flatMap { $0 }, tones)
            XCTAssertEqual(overlay.prosody.tones, legacy.prosody.tones)
            XCTAssertEqual(overlay.wordTraces, legacy.wordTraces)
        }

        let insert = try SequenceRule(id: "insert", pattern: [.id("i")], atStart: true, output: [
            .init(material: .phone(Phone("ə"), sources: []), placement: .newSyllable(group: 0, constituent: .nucleus),
                  moras: .specified([.new])),
            .init(material: .input(0), placement: .input(0), moras: .inherit(0))
        ])
        let lifted = try form("lifted", nuclei: ["i"], tones: [0: .specified("A")])
        let insertion = try self.language([leading, lifted], rules: [rule], sequence: [insert])
        let legacy = try trace(insertion, [leading, lifted])
        let overlay = try trace(insertion, [leading, lifted], analysis: .init())
        XCTAssertEqual(overlay.prosody.tones, [[.specified("A")], [.unannotated, .specified("A")]])
        XCTAssertEqual(overlay.prosody.tones, legacy.prosody.tones)
    }

    func testMoraProjectionKeepsCopiedSourceUnresolvedWithOrWithoutAnInheritedTone() throws {
        let split = try SequenceRule(id: "split", pattern: [.id("a")], output: [
            .init(material: .phone(Phone("a"), sources: [0]), placement: .input(0), moras: .inherit(0)),
            .init(material: .phone(Phone("i"), sources: [0]), placement: .input(0), moras: .inherit(0))
        ])
        let source = MoraAddress(syllableIndex: 0, moraIndex: 0)
        let occurrence = PhraseToneAnalysis.Occurrence(id: "H", toneID: "H", source: .lexical, bearers: [
            .mora(word: 0, syllable: 0, mora: 0)
        ])
        let forms = try [form("authored"), form("inherited", moras: [source: .specified("H")])]
        let language = try language(forms, sequence: [split])
        try forms.forEach { form in
            let result = try trace(language, [form], analysis: .init(occurrences: [occurrence]))
            XCTAssertEqual(result.wordTraces[0].prosody?.moras.map(\.source), [source, source])
            XCTAssertEqual(result.wordTraces[0].prosody?.unresolvedMoraTones, form.moraTones)
            XCTAssertEqual(result.prosody.toneTrace?.analysis.occurrences, [occurrence])
            XCTAssertEqual(result.prosody.toneTrace?.projected, [])
            XCTAssertEqual(result.prosody.toneTrace?.realized, [])
        }
    }

    func testMovedMoraCannotOverlapAnInheritedOrAuthoredSyllableAnnotation() throws {
        let move = try SequenceRule(id: "move", pattern: [.id("a"), .id("i")], output: [
            .init(material: .input(1), placement: .input(1), moras: .inherit(0))
        ])
        let source = MoraAddress(syllableIndex: 0, moraIndex: 0)
        let hosted = PhraseToneAnalysis.Bearer.syllable(word: 0, syllable: 1)
        let occurrence = PhraseToneAnalysis.Occurrence(id: "H", toneID: "H", source: .lexical, bearers: [
            .mora(word: 0, syllable: 0, mora: 0)
        ])
        let controls = [(false, false), (true, false), (false, true), (true, true)]
        try controls.forEach { inheritedSyllable, inheritedMora in
            let word = try form("word", nuclei: ["a", "i"],
                                tones: inheritedSyllable ? [1: .toneless] : [:],
                                moras: inheritedMora ? [source: .specified("H")] : [:])
            let language = try language([word], sequence: [move])
            let moraReadings = inheritedMora ? [[], [occurrence]] : [[occurrence]]
            try moraReadings.forEach { occurrences in
                let analysis = PhraseToneAnalysis(occurrences: occurrences, tonelessBearers: inheritedSyllable ? [] : [hosted])
                let result = try trace(language, [word], analysis: analysis)
                XCTAssertEqual(result.wordTraces[0].prosody?.moras.first?.source, source)
                if inheritedSyllable && inheritedMora {
                    XCTAssertEqual(result.wordTraces[0].prosody?.unresolvedMoraTones[source], .specified("H"))
                }
                if !inheritedSyllable && inheritedMora {
                    XCTAssertEqual(result.wordTraces[0].prosody?.moraTones[source], .specified("H"))
                }
                let tone = try XCTUnwrap(result.prosody.toneTrace)
                let expected: [PhraseToneTrace.Association] = [.init(bearer: .syllable(word: 0, syllable: 0), targets: [])]
                XCTAssertEqual(tone.projected, expected)
                XCTAssertEqual(tone.realized, expected)
                XCTAssertEqual(tone.analysis, analysis)
            }
        }
    }

    func testSharedToneProjectsAcrossDistinctUniqueMoraLinks() throws {
        let merge = try SequenceRule(id: "merge", pattern: [.id("a"), .id("i")], output: [
            .init(material: .phone(Phone("aː"), sources: [0, 1]), placement: .input(0),
                  moras: .specified([.input(segment: 0, mora: 0), .input(segment: 1, mora: 0)]))
        ])
        let word = try form("word", nuclei: ["a", "i"])
        let language = try language([word], sequence: [merge])
        let occurrence = PhraseToneAnalysis.Occurrence(id: "H", toneID: "H", source: .lexical, bearers: [
            .mora(word: 0, syllable: 0, mora: 0), .mora(word: 0, syllable: 1, mora: 0)
        ])
        let result = try trace(language, [word], analysis: .init(occurrences: [occurrence]))
        let output = try XCTUnwrap(result.prosody.toneTrace)
        XCTAssertEqual(output.analysis.occurrences, [occurrence])
        XCTAssertEqual(output.projected, [0, 1].map {
            .init(bearer: .mora(word: 0, syllable: 0, mora: $0), targets: [.init(toneID: "H", occurrenceIDs: ["H"])])
        })
        XCTAssertEqual(output.realized, output.projected)
    }

    func testUnknownDockingHostKeepsOccurrenceProvenanceAcrossCategoricalAndContourOutputs() throws {
        let host = try form("host")
        let empty = try form("toneless", tones: [0: .toneless])
        let low = try form("low", tones: [0: .specified("L")])
        let high = try form("high", tones: [0: .specified("H")])
        let language = try language([host, empty, low, high], rules: [.init(target: "H", following: "H", output: "L")])
        let left = PhraseToneAnalysis.Bearer.syllable(word: 0, syllable: 0)
        let analysis = PhraseToneAnalysis(
            occurrences: [.init(id: "floating", toneID: "H", source: .grammatical, bearers: [])],
            dockings: [.init(word: 0, occurrenceIDs: ["floating"], mode: .append)]
        )
        let categorical = try trace(language, [empty, high], analysis: analysis)
        XCTAssertEqual(categorical.prosody.toneTrace?.realized.first?.targets, [.init(toneID: "L", occurrenceIDs: ["floating"])])
        let contour = try trace(language, [low, high], analysis: analysis)
        XCTAssertEqual(contour.prosody.toneTrace?.realized.first?.targets, [
            .init(toneID: "L", occurrenceIDs: []), .init(toneID: "H", occurrenceIDs: ["floating"])
        ])

        let uncertain = try trace(language, [host, high], analysis: analysis)
        XCTAssertEqual(uncertain.prosody.tones, [[.undetermined], [.specified("H")]])
        XCTAssertEqual(uncertain.prosody.toneTrace?.incompleteBearers, [left])
        XCTAssertEqual(uncertain.prosody.toneTrace?.undetermined, [.init(bearer: left, targets: [
            .init(toneID: "H", occurrenceIDs: ["floating"]), .init(toneID: "L", occurrenceIDs: ["floating"])
        ])])
        XCTAssertFalse(try XCTUnwrap(uncertain.prosody.toneTrace).realized.contains { $0.bearer == left })

        let blocked = try trace(language, [host, high], boundaries: [.prosodicBreak], analysis: analysis)
        XCTAssertEqual(blocked.prosody.toneTrace?.incompleteBearers, [left])
        XCTAssertEqual(blocked.prosody.toneTrace?.realized.first?.targets, [.init(toneID: "H", occurrenceIDs: ["floating"])])
        XCTAssertEqual(blocked.prosody.toneTrace?.undetermined, [])
    }
}

private extension PhraseToneDerivationReviewTests {
    func form(
        _ id: String, nuclei: [String] = ["a"], tones: [Int: PhonologicalForm.Tone] = [:],
        moras: [MoraAddress: PhonologicalForm.Tone] = [:]
    ) throws -> PhonologicalForm {
        try PhonologicalForm(id: id, syllables: nuclei.map { try Syllable(nucleus: [$0], stress: .unannotated) },
                             syllableTones: tones, moraTones: moras)
    }

    func language(
        _ forms: [PhonologicalForm], rules: [PhrasePhonology.ToneRule] = [], sequence: [SequenceRule] = []
    ) throws -> Language {
        let inventory = Dictionary(uniqueKeysWithValues: ["a", "i", "u"].map { ($0, PhonemeFixture.vowel(id: $0)) })
        let phonology = try Phonology(
            phonemes: inventory, toneIDs: ["A", "B", "H", "L", "X", "3", "s"],
            moraicAnalysis: .init(nucleusMoras: ["a": .one, "i": .one, "u": .one], moraicCodas: []),
            sequenceRules: sequence, phrasePhonology: PhrasePhonology(toneRules: rules)
        )
        return try Language(id: "review", name: "Tone review", phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: phonology)
    }

    func trace(
        _ language: Language, _ words: [PhonologicalForm], boundaries: [PhonologicalPhrase.Boundary]? = nil,
        tiers: [PhonologicalPhrase.ProsodicTier] = [], analysis: PhraseToneAnalysis? = nil
    ) throws -> PhraseRealizationTrace {
        try language.trace(phrase: .init(id: "review", forms: words.map(\.id),
                                        boundaries: boundaries ?? Array(repeating: .word, count: words.count - 1),
                                        phrasing: tiers, toneAnalysis: analysis))
    }
}
