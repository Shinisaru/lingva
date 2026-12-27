import LingvaKit
import XCTest

final class PhraseReadingAgreementTests: XCTestCase {
    func testOmittedTierReadingsCheckLossOfADefaultAcrossMoreThanOneDonor() throws {
        let left = try form("left", nucleus: "a", coda: ["k"])
        let right = try form("right", nucleus: "a", onset: ["p"])
        let rules = [
            scoped(level: "IP", target: "p", preceding: "t", output: "x"),
            scoped(level: "IP", target: "p", preceding: "d", output: "y"),
            scoped(level: "A", target: "p", preceding: "k", output: "z"),
            scoped(level: "B", target: "p", preceding: "g", output: "z"),
            scoped(level: "C", target: "p", preceding: "k", output: "p")
        ]
        let language = try variety([left, right], profile: PhrasePhonology(scopedSegmentRules: rules),
                                   conflicts: ["k": ["d", "g", "k", "t"]])
        let intermediate = try bothAPIs(language, [left, right], tiers: [
            .init(id: "C", breaks: [1]), .init(id: "A", breaks: []), .init(id: "B", breaks: []), .init(id: "IP", breaks: [])
        ])
        let partial = try bothAPIs(language, [left, right], tiers: [.init(id: "IP", breaks: [])])
        XCTAssertEqual(intermediate[1][0].onset, [.ambiguous(["x", "y", "z"].map(Phone.init))])
        XCTAssertEqual(partial[1][0].onset, [.ambiguous(["x", "y"].map(Phone.init))])
    }

    func testOmittedTierPreservesLicensedVariantsOnlyWhenReadingsAgree() throws {
        let left = try form("left", nucleus: "a", coda: ["k"])
        let right = try form("right", nucleus: "a", onset: ["p"])
        let rules: [PhrasePhonology.ScopedSegmentRule] = [
            scoped(level: "AP", target: "a", preceding: "g", output: "b"),
            scoped(level: "AP", target: "b", preceding: "k", output: "a")
        ]
        let profile = try PhrasePhonology(scopedSegmentRules: rules)
        let language = try variety([left, right], profile: profile, variants: ["k": ["g", "k"], "p": ["a", "b"]])
        try [joined, split, []].forEach { tiers in
            let result = try bothAPIs(language, [left, right], tiers: tiers)
            XCTAssertEqual(result[1][0].onset, [.variants([Phone("a"), Phone("b")])])
        }

        let oneDonor = try variety([left, right], profile: profile, variants: ["p": ["a", "b"]],
                                   rules: ["k": [.init(conditions: [], output: Phone("g"))]])
        let applied = try bothAPIs(oneDonor, [left, right], tiers: joined)
        let blocked = try bothAPIs(oneDonor, [left, right], tiers: split)
        let partial = try bothAPIs(oneDonor, [left, right])
        XCTAssertEqual(applied[1][0].onset, [.realized(Phone("b"))])
        XCTAssertEqual(blocked[1][0].onset, [.variants([Phone("a"), Phone("b")])])
        XCTAssertEqual(partial[1][0].onset, [.undetermined])
    }

    func testOmittedTierRetainsConflictSharedAcrossCompleteReadings() throws {
        let left = try form("left", nucleus: "a", coda: ["k"])
        let right = try form("right", nucleus: "a", onset: ["p"])
        let rules = [
            scoped(level: "IP", target: "p", preceding: "k", output: "x"),
            scoped(level: "IP", target: "p", preceding: "g", output: "y"),
            scoped(level: "AP", target: "p", preceding: "k", output: "z")
        ]
        let profile = try PhrasePhonology(scopedSegmentRules: rules)
        let language = try variety([left, right], profile: profile, conflicts: ["k": ["g", "k"]])
        let cases: [([PhonologicalPhrase.ProsodicTier], [Phone])] = [
            (joined, [Phone("x"), Phone("y"), Phone("z")]),
            (split, [Phone("x"), Phone("y")]),
            ([.init(id: "IP", breaks: [])], [Phone("x"), Phone("y")])
        ]
        try cases.forEach { tiers, expected in
            let result = try bothAPIs(language, [left, right], tiers: tiers)
            XCTAssertEqual(result[1][0].onset, [.ambiguous(expected)])
        }
    }

    func testOpenCodaComparesFollowingOnsetAndNucleusBeforeMerging() throws {
        let targetSyllable = try Syllable(coda: ["p"], nucleus: ["a"], stress: .unstressed)
        let target = try PhonologicalForm(id: "target", syllables: [targetSyllable])
        let onset = try form("onset", nucleus: "a", onset: ["n"])
        let nucleus = try form("nucleus", nucleus: "n")
        let voicing = try PhrasePhonology.VoicingAssimilation(
            pairs: [.init(voiced: Phone("b"), voiceless: Phone("p"))],
            voicedDonors: [Phone("n")], voicelessDonors: []
        )
        let exact = PhrasePhonology.SegmentRule(target: Phone("b"), following: Phone("n"), output: Phone("p"))
        let language = try variety([target, onset, nucleus], profile: PhrasePhonology(segmentRules: [exact], voicingAssimilation: voicing),
                                   variants: ["p": ["b", "p"]])
        let withOnset = try bothAPIs(language, [target, onset])
        let withNucleus = try bothAPIs(language, [target, nucleus])
        let closed = try bothAPIs(language, [target])
        let open = try bothAPIs(language, [target], openRight: true)
        XCTAssertEqual(withOnset[0][0].coda, [.variants([Phone("b"), Phone("p")])])
        XCTAssertEqual(withNucleus[0][0].coda, [.realized(Phone("p"))])
        XCTAssertEqual(closed[0][0].coda, [.variants([Phone("b"), Phone("p")])])
        XCTAssertEqual(open[0][0].coda, [.undetermined])
        XCTAssertEqual(try language.realize(formID: target.id)[0].coda, [.undetermined])
        XCTAssertEqual(try language.phonology.realize(targetSyllable).coda, [.undetermined])
    }

    func testOpposingWritesAreCombinedBeforeComparingStressCompletions() throws {
        let left = try form("left", nucleus: "a", coda: ["k"])
        let middle = try form("middle", nucleus: "p")
        let donor = try form("donor", nucleus: "q", stress: .unannotated)
        let primary = try form("primary", nucleus: "q", stress: .primary)
        let unstressed = try form("unstressed", nucleus: "q", stress: .unstressed)
        let regressive: [PhrasePhonology.SegmentRule] = [
            .init(target: Phone("p"), following: Phone("d"), output: Phone("b")),
            .init(target: Phone("p"), following: Phone("t"), output: Phone("c"))
        ]
        let progressive = [
            scoped(level: "IP", target: "p", preceding: "k", output: "x"),
            scoped(level: "IP", target: "p", preceding: "g", output: "y")
        ]
        let donorRules: Set<AllophonicRule> = [
            .init(conditions: [.stress(.primary)], output: Phone("d")),
            .init(conditions: [.stress(.unstressed)], output: Phone("t")),
            .init(conditions: [.stress(.secondary)], output: Phone("t"))
        ]
        let profile = try PhrasePhonology(segmentRules: regressive, scopedSegmentRules: progressive)
        let language = try variety([left, middle, donor, primary, unstressed], profile: profile,
                                   conflicts: ["k": ["g", "k"]], rules: ["q": donorRules])
        let cases = [(donor, ["x", "y"]), (primary, ["b", "x", "y"]), (unstressed, ["c", "x", "y"])]
        try cases.forEach { following, expected in
            let output = try bothAPIs(language, [left, middle, following], tiers: [.init(id: "IP", breaks: [])])
            XCTAssertEqual(output[1][0].nucleus, [.ambiguous(expected.map(Phone.init))])
        }
    }

    func testUnspecifiedVoiceKeepsExactEvidenceInADonorConflict() throws {
        let target = try form("target", nucleus: "a", coda: ["p"])
        let donor = try form("donor", nucleus: "a", onset: ["n"])
        let pair: [PhrasePhonology.VoicingAssimilation.Pair] = [
            .init(voiced: Phone("b"), voiceless: Phone("p")), .init(voiced: Phone("z"), voiceless: Phone("s"))
        ]
        let exact = PhrasePhonology.SegmentRule(target: Phone("p"), following: Phone("u"), output: Phone("p"))
        let cases: [(Set<Phone>, Set<Phone>, Set<Phone>, [String])] = [
            ([Phone("n"), Phone("u")], [], [], ["b", "p", "z"]),
            ([Phone("n")], [Phone("u")], [], ["b", "p", "s", "z"]),
            ([Phone("n")], [], [Phone("u")], ["b", "p", "z"])
        ]
        try cases.forEach { voiced, voiceless, unspecified, expected in
            let voicing = try PhrasePhonology.VoicingAssimilation(pairs: pair, voicedDonors: voiced, voicelessDonors: voiceless,
                                                                  unspecifiedDonors: unspecified)
            let language = try variety([target, donor], profile: PhrasePhonology(segmentRules: [exact], voicingAssimilation: voicing),
                                       conflicts: ["p": ["p", "s"], "n": ["n", "u"]])
            let result = try bothAPIs(language, [target, donor])
            XCTAssertEqual(result[0][0].coda, [.ambiguous(expected.map(Phone.init))])
        }
    }

    func testUnspecifiedVoiceUsesAllLicensedDonorsWithinEachReading() throws {
        let target = try form("target", nucleus: "a", coda: ["p"])
        let donor = try form("donor", nucleus: "a", onset: ["n"])
        let pair = [PhrasePhonology.VoicingAssimilation.Pair(voiced: Phone("b"), voiceless: Phone("p"))]
        let cases: [(Set<Phone>, Set<Phone>, Set<Phone>)] = [
            ([Phone("n"), Phone("u")], [Phone("t")], []),
            ([Phone("n")], [Phone("t"), Phone("u")], []),
            ([Phone("n")], [Phone("t")], [Phone("u")])
        ]
        try cases.forEach { voiced, voiceless, unspecified in
            let voicing = try PhrasePhonology.VoicingAssimilation(pairs: pair, voicedDonors: voiced, voicelessDonors: voiceless,
                                                                  unspecifiedDonors: unspecified)
            let profile = try PhrasePhonology(voicingAssimilation: voicing)
            let stable = try variety([target, donor], profile: profile, variants: ["n": ["n", "t", "u"]])
            let phones = try bothAPIs(stable, [target, donor])
            XCTAssertEqual(phones[0][0].coda, [.variants([Phone("b"), Phone("p")])])

            if !unspecified.isEmpty {
                let variable = try variety([target, donor], profile: profile, variants: ["n": ["n", "u"]])
                let partial = try bothAPIs(variable, [target, donor])
                XCTAssertEqual(partial[0][0].coda, [.undetermined])
            }
        }
    }
}

private extension PhraseReadingAgreementTests {
    var joined: [PhonologicalPhrase.ProsodicTier] { [.init(id: "AP", breaks: []), .init(id: "IP", breaks: [])] }
    var split: [PhonologicalPhrase.ProsodicTier] { [.init(id: "AP", breaks: [1]), .init(id: "IP", breaks: [])] }

    func bothAPIs(
        _ language: Language, _ forms: [PhonologicalForm], tiers: [PhonologicalPhrase.ProsodicTier] = [], openRight: Bool = false
    ) throws -> [[SyllableRealization]] {
        let reading = try PhonologicalPhrase(id: "test", forms: forms.map(\.id), boundaries: Array(repeating: .word, count: forms.count - 1),
                                            phrasing: tiers)
        let output = try language.realize(phrase: reading, openRight: openRight)
        XCTAssertEqual(try language.trace(phrase: reading, openRight: openRight).syllables, output)
        return output
    }

    func form(
        _ id: String, nucleus: String, onset: [String] = [], coda: [String] = [], stress: Syllable.Stress = .unstressed
    ) throws -> PhonologicalForm {
        try .init(id: id, syllables: [Syllable(coda: coda, nucleus: [nucleus], onset: onset, stress: stress)])
    }

    func scoped(level: String, target: String, preceding: String, output: String) -> PhrasePhonology.ScopedSegmentRule {
        .init(level: level, target: Phone(target), preceding: Phone(preceding), output: Phone(output))
    }

    func variety(
        _ forms: [PhonologicalForm], profile: PhrasePhonology, variants: [String: Set<String>] = [:],
        conflicts: [String: Set<String>] = [:], rules: [String: Set<AllophonicRule>] = [:]
    ) throws -> Language {
        let syllables = forms.flatMap(\.syllables)
        let nuclei = Set(syllables.flatMap(\.nucleus))
        let inventory = nuclei.union(syllables.flatMap { $0.onset + $0.coda })
        let phonemes = Dictionary(uniqueKeysWithValues: inventory.map { id in
            (id, nuclei.contains(id) ? PhonemeFixture.vowel(id: id) : PhonemeFixture.consonant(id: id))
        })
        let fixed = Dictionary(uniqueKeysWithValues: inventory.filter { variants[$0] == nil }.map { id in
            let outputs = conflicts[id, default: [id]]
            return (id, rules[id] ?? Set(outputs.map { AllophonicRule(conditions: [], output: Phone($0)) }))
        })
        let licensed = try variants.mapValues { outputs in
            Set([try AllophonicVariation(conditions: [], outputs: Set(outputs.map(Phone.init)))])
        }
        let phonology = try Phonology(phonemeRules: fixed, phonemes: phonemes, variationRules: licensed, phrasePhonology: profile)
        return try Language(id: "agreement", name: "Agreement readings", phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: phonology)
    }
}
