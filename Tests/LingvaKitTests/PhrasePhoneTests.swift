import LingvaKit
import XCTest

final class PhrasePhoneTests: XCTestCase {
    func testAssimilationUsesWordEdgesAndStopsAtTheBreak() throws {
        let language = try variety()
        let connected = try phrase(["an", "pa"])
        let blocked = try phrase(["an", "pa"], boundaries: [.prosodicBreak])
        let trace = try language.trace(phrase: connected)
        XCTAssertEqual(trace.syllables[0][0].coda, [.realized(Phone("m"))])
        XCTAssertEqual(trace.wordTraces[0].syllables[0].coda, [.realized(Phone("n"))])
        XCTAssertEqual(try language.realize(phrase: connected), trace.syllables)
        XCTAssertEqual(try language.realize(phrase: blocked)[0][0].coda, [.realized(Phone("n"))])
        XCTAssertEqual(try language.realize(phrase: phrase(["anpa"]))[0][0].coda, [.realized(Phone("n"))])
    }

    func testClosedOneWordAndOpenFollowingContext() throws {
        let language = try variety()
        let singleton = try phrase(["an"])
        let form = try XCTUnwrap(language.phonologicalForms["an"])
        XCTAssertEqual(try language.realize(phrase: singleton)[0][0].coda, [.realized(Phone("n"))])
        XCTAssertEqual(try language.realize(phrase: singleton, openRight: true)[0][0].coda, [.undetermined])
        XCTAssertEqual(try language.realize(formID: form.id)[0].coda, [.undetermined])
        XCTAssertEqual(try language.trace(formID: form.id).syllables[0].coda, [.undetermined])
        XCTAssertEqual(try language.phonology.realize(phonologicalWord: form.syllables)[0].coda, [.undetermined])
        XCTAssertEqual(try language.phonology.trace(phonologicalWord: form.syllables).syllables[0].coda, [.undetermined])
        XCTAssertEqual(try language.phonology.realize(form.syllables[0]).coda, [.undetermined])
        XCTAssertEqual(try language.realize(formID: "pa")[0].nucleus, [.realized(Phone("a"))])
    }

    func testDeletedWordBlocksAssimilationAndAllRulesReadTheSameSnapshot() throws {
        let deletion = try SequenceRule(id: "delete", pattern: [.id("i")], output: [])
        let language = try variety(sequences: [deletion])
        let trace = try language.trace(phrase: phrase(["an", "i", "pa"]))
        XCTAssertEqual(trace.syllables[0][0].coda, [.realized(Phone("n"))])
        XCTAssertTrue(trace.syllables[1].isEmpty)
        XCTAssertEqual(trace.wordTraces[1].alignment.inputOutputs, [[]])
        let adjacent = try language.realize(phrase: phrase(["an", "p", "ka"]))
        XCTAssertEqual(adjacent[0][0].coda, [.realized(Phone("m"))])
        XCTAssertEqual(adjacent[1][0].nucleus, [.realized(Phone("b"))])
    }

    func testFollowingVariantsConflictsAndUnmappedPhones() throws {
        let alternatives = try AllophonicVariation(conditions: [], outputs: [Phone("p"), Phone("k")])
        let language = try variety(variations: ["v": [alternatives]])
        func coda(before id: String) throws -> [PhoneRealization] {
            try language.realize(phrase: phrase(["an", id]))[0][0].coda
        }
        XCTAssertEqual(try coda(before: "v"), [.variants([Phone("m"), Phone("n")])])
        XCTAssertEqual(try coda(before: "conflict"), [.ambiguous([Phone("m"), Phone("n")])])
        XCTAssertEqual(try coda(before: "unmapped"), [.undetermined])
        let unchanged = try language.realize(phrase: phrase(["ka", "unmapped"]))
        XCTAssertEqual(unchanged[0][0].nucleus, [.realized(Phone("a"))])
        XCTAssertEqual(unchanged[1][0].nucleus, [.unmapped])
    }

    func testInsertedPhoneAndLexicalExceptionCanTriggerAssimilation() throws {
        let insertion = try SequenceRule(id: "insert", pattern: [.id("i")], atStart: true, output: [
            .init(material: .phone(Phone("p"), sources: []), placement: .inSyllable(of: 0, constituent: .onset), moras: .specified([])),
            .init(material: .input(0), placement: .input(0), moras: .inherit(0))
        ])
        let language = try variety(sequences: [insertion])
        let trace = try language.trace(phrase: phrase(["an", "i"]))
        XCTAssertEqual(trace.syllables[0][0].coda, [.realized(Phone("m"))])
        XCTAssertEqual(trace.wordTraces[1].alignment.outputSources, [[], [0]])
        XCTAssertEqual(try language.realize(phrase: phrase(["an", "ka"]))[0][0].coda, [.realized(Phone("n"))])
        XCTAssertEqual(try language.realize(phrase: phrase(["an", "exception"]))[0][0].coda, [.realized(Phone("m"))])
    }

    func testLicensedTargetVariantsConvergeOnlyWhenTheTriggerIsKnown() throws {
        let target = try AllophonicVariation(conditions: [], outputs: [Phone("n"), Phone("m")])
        let language = try variety(variations: ["v": [target]])
        let assimilated = try language.trace(phrase: phrase(["v", "pa"]))
        XCTAssertEqual(assimilated.wordTraces[0].syllables[0].nucleus, [.variants([Phone("m"), Phone("n")])])
        XCTAssertEqual(assimilated.syllables[0][0].nucleus, [.realized(Phone("m"))])
        XCTAssertEqual(try language.realize(formID: "v")[0].nucleus, [.undetermined])
    }

    func testConflictingTriggersRetainTheLicensedTargetPhones() throws {
        let alternatives = try AllophonicVariation(conditions: [], outputs: [Phone("a"), Phone("b")])
        let rules = ["a", "b"].flatMap { target in
            [PhrasePhonology.SegmentRule(target: Phone(target), following: Phone("p"), output: Phone("x")),
             .init(target: Phone(target), following: Phone("k"), output: Phone("y"))]
        }
        let language = try edgeLanguage(target: [], trigger: fixed("p", "k", "t"), rules: rules, variation: [alternatives])
        let trace = try checkEdges(language, expected: .ambiguous(["a", "b", "x", "y"].map { Phone($0) }))
        XCTAssertEqual(trace.wordTraces[0].syllables[0].nucleus, [.variants([Phone("a"), Phone("b")])])
        XCTAssertEqual(trace.wordTraces[1].syllables[0].nucleus, [.ambiguous(["k", "p", "t"].map { Phone($0) })])
    }

    func testTargetAndTriggerConflictsCanConverge() throws {
        let rules = ["p", "k"].map { PhrasePhonology.SegmentRule(target: Phone("n"), following: Phone($0), output: Phone("m")) }
        let triggerConflict = try edgeLanguage(target: fixed("n"), trigger: fixed("p", "k"), rules: rules)
        let targetConflict = try edgeLanguage(target: fixed("m", "n"), trigger: fixed("p"), rules: rules)
        _ = try checkEdges(triggerConflict, expected: .realized(Phone("m")))
        _ = try checkEdges(targetConflict, expected: .realized(Phone("m")))
    }

    func testMissingTargetStressConvergesAfterPhraseAssimilation() throws {
        let primary = AllophonicRule(conditions: [.stress(.primary)], output: Phone("n"))
        let rules = [PhrasePhonology.SegmentRule(target: Phone("n"), following: Phone("p"), output: Phone("m"))]
        try [Syllable.Stress.primary, .secondary, .unstressed, .unannotated].forEach { stress in
            let language = try edgeLanguage(target: [primary], trigger: fixed("p"), rules: rules,
                                            elsewhere: ["target": Phone("m")], targetStress: stress)
            let trace = try checkEdges(language, expected: .realized(Phone("m")))
            if stress == .unannotated {
                XCTAssertEqual(trace.wordTraces[0].syllables[0].nucleus, [.undetermined])
                XCTAssertEqual(try language.realize(phrase: phrase(["target"]), openRight: true)[0][0].nucleus, [.undetermined])
            }
        }
    }

    func testFeatureTranscriptionAlternativesConvergeAtTheJuncture() throws {
        let profile = try SurfaceProfile(
            rules: [.init(conditions: [.stress(.primary)], operation: .set(.quantity(.long)))],
            overrides: [.init(values: [.quantity(.long)], phone: Phone("n")), .init(values: [.quantity(.unmarked)], phone: Phone("m"))]
        )
        let rules = [PhrasePhonology.SegmentRule(target: Phone("n"), following: Phone("p"), output: Phone("m"))]
        let language = try edgeLanguage(target: [], trigger: fixed("p"), rules: rules, surfaceProfiles: ["target": profile],
                                        targetStress: .unannotated)
        let trace = try checkEdges(language, expected: .realized(Phone("m")))
        XCTAssertEqual(trace.wordTraces[0].syllables[0].nucleus, [.undetermined])
        XCTAssertEqual(trace.wordTraces[0].possibleChanges.count, 1)
    }

    func testIsolatedFragmentOnlyReceivesPhraseRulesAtALicensedWordEnd() throws {
        let fragment = try Syllable(coda: ["n"], nucleus: ["i"], stress: .unstressed)
        let pi = try Syllable(nucleus: ["i"], onset: ["p"], stress: .unstressed)
        let ban = ForbiddenJuncture(kind: .nucleusCoda, left: .id("i"), right: .id("n"), scope: .wordFinal)
        let rule = PhrasePhonology.SegmentRule(target: Phone("n"), following: Phone("p"), output: Phone("m"))
        let constrained = try fragmentPhonology(bans: [ban], phraseRules: [rule])
        let internalWord = [fragment, pi]
        try constrained.validate(phonologicalWord: internalWord)
        XCTAssertEqual(try constrained.realize(phonologicalWord: internalWord)[0].coda, [.realized(Phone("n"))])
        XCTAssertEqual(try constrained.realize(fragment).coda, [.realized(Phone("n"))])

        let open = try fragmentPhonology(bans: [], phraseRules: [rule])
        let forms = try [PhonologicalForm(id: "in", syllables: [fragment]), PhonologicalForm(id: "pi", syllables: [pi])]
        let language = try Language(id: "test", name: "Test", phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                                    phonology: open)
        XCTAssertEqual(try language.realize(phrase: phrase(["in"]))[0][0].coda, [.realized(Phone("n"))])
        XCTAssertEqual(try language.realize(phrase: phrase(["in", "pi"]))[0][0].coda, [.realized(Phone("m"))])
        XCTAssertEqual(try open.realize(fragment).coda, [.undetermined])
    }

    func testFragmentKeepsWordFinalStressCompletionsUntilAfterPhraseProcessing() throws {
        let end: AllophonicRule.Condition = .atWordEdge(.end)
        let local = fixed("a", "b").union([
            .init(conditions: [end, .stress(.primary)], output: Phone("x")),
            .init(conditions: [end, .stress(.secondary)], output: Phone("j")),
            .init(conditions: [end, .stress(.unstressed)], output: Phone("j"))
        ])
        let rules: [PhrasePhonology.SegmentRule] = [
            .init(target: Phone("a"), following: Phone("p"), output: Phone("v")),
            .init(target: Phone("x"), following: Phone("p"), output: Phone("a")),
            .init(target: Phone("j"), following: Phone("p"), output: Phone("a"))
        ]
        let phonology = try fragmentPhonology(
            bans: [.init(kind: .onsetNucleus, left: .id("p"), right: .id("i"), scope: .wordFinal)],
            phraseRules: rules, codaRules: local
        )
        // [a] survives internally or at a phrase end. Before [p] at a word boundary,
        // either [x] or [j] restores [a] in every stress completion.
        let fragment = try Syllable(coda: ["n"], nucleus: ["i"], stress: .unannotated)
        XCTAssertEqual(try phonology.realize(fragment).coda, [.ambiguous([Phone("a"), Phone("b")])])
    }

    func testSharedTriggerConflictIsOnlyPartOfTheMissingStressEvidence() throws {
        let trigger = fixed("p", "k").union([.init(conditions: [.stress(.secondary)], output: Phone("t"))])
        let rules = ["p", "k"].map { PhrasePhonology.SegmentRule(target: Phone("n"), following: Phone($0), output: Phone("m")) }
        let partial = try edgeLanguage(target: fixed("n"), trigger: trigger, rules: rules, triggerStress: .unannotated)
        let trace = try checkEdges(partial, expected: .undetermined)
        XCTAssertEqual(trace.wordTraces[1].syllables[0].nucleus, [.ambiguous([Phone("k"), Phone("p")])])
        let primary = try edgeLanguage(target: fixed("n"), trigger: trigger, rules: rules)
        _ = try checkEdges(primary, expected: .realized(Phone("m")))
        let secondary = try edgeLanguage(target: fixed("n"), trigger: trigger, rules: rules, triggerStress: .secondary)
        _ = try checkEdges(secondary, expected: .ambiguous([Phone("m"), Phone("n")]))
    }
}

private extension PhrasePhoneTests {
    func checkEdges(_ language: Language, expected: PhoneRealization) throws -> PhraseRealizationTrace {
        let reading = try phrase(["target", "trigger"])
        let trace = try language.trace(phrase: reading)
        XCTAssertEqual(trace.syllables[0][0].nucleus, [expected])
        XCTAssertEqual(try language.realize(phrase: reading), trace.syllables)
        return trace
    }

    func edgeLanguage(
        target: Set<AllophonicRule>, trigger: Set<AllophonicRule>, rules: [PhrasePhonology.SegmentRule],
        elsewhere: [String: Phone] = [:], variation: Set<AllophonicVariation> = [], surfaceProfiles: [String: SurfaceProfile] = [:],
        targetStress: Syllable.Stress = .primary, triggerStress: Syllable.Stress = .primary
    ) throws -> Language {
        let forms = try [("target", targetStress), ("trigger", triggerStress)].map { id, stress in
            try PhonologicalForm(id: id, syllables: [.init(nucleus: [id], stress: stress)])
        }
        let inventory = Dictionary(uniqueKeysWithValues: forms.map { ($0.id, PhonemeFixture.consonant(id: $0.id)) })
        let phonology = try Phonology(elsewherePhones: elsewhere, phonemeRules: ["target": target, "trigger": trigger].filter { !$0.value.isEmpty },
                                      phonemes: inventory, surfaceProfiles: surfaceProfiles, variationRules: variation.isEmpty ? [:] : ["target": variation],
                                      phrasePhonology: PhrasePhonology(segmentRules: rules))
        return try Language(id: "synthetic", name: "Synthetic", phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: phonology)
    }

    func fixed(_ outputs: String...) -> Set<AllophonicRule> {
        Set(outputs.map { .init(conditions: [], output: Phone($0)) })
    }

    func fragmentPhonology(
        bans: [ForbiddenJuncture], phraseRules: [PhrasePhonology.SegmentRule],
        codaRules: Set<AllophonicRule> = [.init(conditions: [], output: Phone("n"))]
    ) throws -> Phonology {
        try Phonology(phonemeRules: ["i": fixed("i"), "n": codaRules, "p": fixed("p")],
                      phonemes: ["i": PhonemeFixture.vowel(id: "i"), "n": PhonemeFixture.consonant(id: "n"),
                                 "p": PhonemeFixture.consonant(id: "p")],
                      syllablePatterns: [.onset: [[], [.id("p")]], .nucleus: [[.id("i")]], .coda: [[], [.id("n")]]],
                      phrasePhonology: PhrasePhonology(segmentRules: phraseRules), forbiddenJunctures: bans)
    }

    func phrase(_ forms: [String], boundaries: [PhonologicalPhrase.Boundary]? = nil) throws -> PhonologicalPhrase {
        try .init(id: "test", forms: forms, boundaries: boundaries ?? Array(repeating: .word, count: forms.count - 1))
    }

    func variety(sequences: [SequenceRule] = [], variations: [String: Set<AllophonicVariation>] = [:]) throws -> Language {
        let profile = try PhrasePhonology(segmentRules: [
            .init(target: Phone("n"), following: Phone("p"), output: Phone("m")),
            .init(target: Phone("p"), following: Phone("k"), output: Phone("b"))
        ])
        let ids = ["a", "n", "p", "k", "i", "v", "conflict", "unmapped"]
        let inventory = Dictionary(uniqueKeysWithValues: ids.map { id in
            (id, ["a", "i"].contains(id) ? PhonemeFixture.vowel(id: id) : PhonemeFixture.consonant(id: id))
        })
        var fixed = Dictionary(uniqueKeysWithValues: ["a", "n", "p", "k", "i"].map { id in
            (id, Set([AllophonicRule(conditions: [], output: Phone(id))]))
        })
        fixed["conflict"] = [.init(conditions: [], output: Phone("p")), .init(conditions: [], output: Phone("k"))]
        let phonology = try Phonology(phonemeRules: fixed, phonemes: inventory, sequenceRules: sequences,
                                      variationRules: variations, phrasePhonology: profile)
        let an = try Syllable(coda: ["n"], nucleus: ["a"], stress: .unstressed)
        let pa = try Syllable(nucleus: ["a"], onset: ["p"], stress: .unstressed)
        let ka = try Syllable(nucleus: ["a"], onset: ["k"], stress: .unstressed)
        var forms = try [
            PhonologicalForm(id: "an", syllables: [an]), .init(id: "pa", syllables: [pa]),
            .init(id: "anpa", syllables: [an, pa]), .init(id: "ka", syllables: [ka]),
            .init(id: "exception", syllables: [ka], phoneExceptions: [0: .init(phonemeID: "k", phone: Phone("p"))])
        ]
        forms += try ["i", "p", "v", "conflict", "unmapped"].map { id in
            try PhonologicalForm(id: id, syllables: [Syllable(nucleus: [id], stress: .unstressed)])
        }
        return try Language(id: "synthetic", name: "Synthetic", phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: phonology)
    }
}
