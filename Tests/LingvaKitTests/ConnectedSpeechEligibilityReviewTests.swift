import LingvaKit
import XCTest

final class ConnectedSpeechEligibilityReviewTests: XCTestCase {
    func testExactCodaGuardUsesStressOutcomesBeforeTheirSharedConflict() throws {
        let missing = try form("missing", coda: ["t"])
        let primary = try form("primary", coda: ["t"], stress: .primary)
        let secondary = try form("secondary", coda: ["t"], stress: .secondary)
        let unstressed = try form("unstressed", coda: ["t"], stress: .unstressed)
        let vowel = try form("vowel")
        let stress: [AllophonicRule.StressLevel] = [.primary, .secondary, .unstressed]
        let fixed = Set(stress.flatMap { level -> [AllophonicRule] in
            ["p", "t"].map { .init(conditions: [.stress(level)], output: Phone($0)) }
        }).union([.init(conditions: [.stress(.primary)], output: Phone("s"))])
        let rule = try ConnectedSpeechRule(id: "move", edit: .moveCoda(Phone("s")), following: .only([vowel.id]))
        let language = try language([missing, primary, secondary, unstressed, vowel], fixed: ["t": fixed], rule: rule)
        let conflict = ConnectedSpeechError.ambiguous(boundary: 1, ruleID: rule.id)

        try [missing, primary].forEach { word in
            let phrase = try reading([word, vowel])
            XCTAssertThrowsError(try language.realize(phrase: phrase)) { XCTAssertEqual($0 as? ConnectedSpeechError, conflict) }
            XCTAssertThrowsError(try language.trace(phrase: phrase)) { XCTAssertEqual($0 as? ConnectedSpeechError, conflict) }
        }
        try [secondary, unstressed].forEach { word in
            let result = try bothAPIs(language, reading([word, vowel]))
            XCTAssertNil(result.connectedSpeechAlignment)
            XCTAssertEqual(result.syllables[0][0].coda, [.ambiguous([Phone("p"), Phone("t")])])
        }
        let singleton = try bothAPIs(language, reading([missing]))
        XCTAssertEqual(singleton.syllables[0][0].coda, [.ambiguous([Phone("p"), Phone("t")])])
    }

    func testPhoneUncertaintyDoesNotMakeAnImpossibleOrInvariantStructureUncertain() throws {
        let target = try form("target", coda: ["t"])
        let primary = try form("primary", coda: ["t"], stress: .primary)
        let vowel = try form("vowel")
        let alternatives: Set<AllophonicRule> = [
            .init(conditions: [.stress(.primary)], output: Phone("t")),
            .init(conditions: [.stress(.secondary)], output: Phone("d")),
            .init(conditions: [.stress(.unstressed)], output: Phone("d"))
        ]
        let absent = try ConnectedSpeechRule(id: "impossible", edit: .moveCoda(Phone("g")), following: .only([vowel.id]))
        let unrestricted = try ConnectedSpeechRule(id: "move", edit: .moveCoda(nil), following: .only([vowel.id]))
        let exact = try ConnectedSpeechRule(id: "exact", edit: .moveCoda(Phone("t")), following: .only([vowel.id]))
        let noMove = try language([target, vowel], fixed: ["t": alternatives], rule: absent)
        let move = try language([target, vowel], fixed: ["t": alternatives], rule: unrestricted)
        let positive = try language([target, primary, vowel], fixed: ["t": alternatives], rule: exact)
        let missing = try language([target, vowel], fixed: [:], rule: exact)

        let unchanged = try bothAPIs(noMove, reading([target, vowel]))
        XCTAssertNil(unchanged.connectedSpeechAlignment)
        XCTAssertEqual(unchanged.syllables[0][0].coda, [.undetermined])

        let moved = try bothAPIs(move, reading([target, vowel]))
        XCTAssertEqual(moved.connectedSpeechAlignment?.applications.map(\.ruleID), [unrestricted.id])
        XCTAssertEqual(moved.syllables[0][0].coda, [])
        XCTAssertEqual(moved.syllables[1][0].onset, [.undetermined])
        XCTAssertEqual(moved.connectedSpeechAlignment?.origins[1].first, .wordOutput(.init(word: 0, segment: 1)))

        let movedExact = try bothAPIs(positive, reading([primary, vowel]))
        XCTAssertEqual(movedExact.syllables[1][0].onset, [.realized(Phone("t"))])
        let phrase = try reading([target, vowel])
        XCTAssertThrowsError(try positive.trace(phrase: phrase)) {
            XCTAssertEqual($0 as? ConnectedSpeechError, .ambiguous(boundary: 1, ruleID: exact.id))
        }
        XCTAssertThrowsError(try missing.trace(phrase: phrase)) {
            XCTAssertEqual($0 as? ConnectedSpeechError, .unresolved(boundary: 1, ruleID: exact.id))
        }
    }

    func testScopedPhraseAlternativesOnlyAffectAnActuallyMatchingExactGuard() throws {
        let left = try form("left", coda: ["t"])
        let middle = try form("middle")
        let right = try form("right")
        let forms = [left, middle, right]
        let fixed: [Phoneme.ID: Set<AllophonicRule>] = ["t": [.init(conditions: [], output: Phone("t"))]]
        let scoped: [PhrasePhonology.ScopedSegmentRule] = [
            .init(level: "group", target: Phone("a"), preceding: Phone("t"), output: Phone("e"))
        ]
        let negative = try ConnectedSpeechRule(id: "negative", edit: .elideNucleus(Phone("i")), preceding: .only([middle.id]))
        let positive = try ConnectedSpeechRule(id: "positive", edit: .elideNucleus(Phone("e")), preceding: .only([middle.id]))
        let blocked = try language(forms, fixed: fixed, rule: negative, scoped: scoped)
        let allowed = try language(forms, fixed: fixed, rule: positive, scoped: scoped)

        let omitted = try reading(forms)
        let unchanged = try bothAPIs(blocked, omitted)
        XCTAssertEqual(unchanged.syllables[1][0].nucleus, [.undetermined])
        XCTAssertNil(unchanged.connectedSpeechAlignment)
        XCTAssertThrowsError(try allowed.realize(phrase: omitted)) {
            XCTAssertEqual($0 as? ConnectedSpeechError, .ambiguous(boundary: 2, ruleID: positive.id))
        }
        XCTAssertThrowsError(try allowed.trace(phrase: omitted)) {
            XCTAssertEqual($0 as? ConnectedSpeechError, .ambiguous(boundary: 2, ruleID: positive.id))
        }

        let breaks: [Set<Int>] = [[], [1], [2], [1, 2]]
        try breaks.forEach { breaks in
            let phrase = try reading(forms, tiers: [.init(id: "group", breaks: breaks)])
            let control = try bothAPIs(blocked, phrase)
            XCTAssertNil(control.connectedSpeechAlignment)
            let result = try bothAPIs(allowed, phrase)
            XCTAssertEqual(result.syllables[1].isEmpty, !breaks.contains(1))
            XCTAssertEqual(result.connectedSpeechAlignment?.applications.first?.ruleID, breaks.contains(1) ? nil : positive.id)
        }
    }

    func testRegressiveAndProgressiveWritesKeepNonsharedExactTargetsVisible() throws {
        let left = try form("left", coda: ["t"])
        let middle = try form("middle")
        let right = try form("right", nucleus: ["q"])
        let forms = [left, middle, right]
        let fixed: [Phoneme.ID: Set<AllophonicRule>] = [
            "t": [.init(conditions: [], output: Phone("t"))],
            "q": [
                .init(conditions: [.stress(.primary)], output: Phone("d")),
                .init(conditions: [.stress(.secondary)], output: Phone("t")),
                .init(conditions: [.stress(.unstressed)], output: Phone("t"))
            ]
        ]
        let scoped: [PhrasePhonology.ScopedSegmentRule] = [
            .init(level: "group", target: Phone("a"), preceding: Phone("t"), output: Phone("x"))
        ]
        let regressive: [PhrasePhonology.SegmentRule] = [
            .init(target: Phone("a"), following: Phone("d"), output: Phone("b")),
            .init(target: Phone("a"), following: Phone("t"), output: Phone("c"))
        ]
        let tier = PhonologicalPhrase.ProsodicTier(id: "group", breaks: [])
        let impossible = try ConnectedSpeechRule(id: "impossible", edit: .elideNucleus(Phone("g")), preceding: .only([middle.id]))
        let possible = try ConnectedSpeechRule(id: "possible", edit: .elideNucleus(Phone("b")), preceding: .only([middle.id]))
        let safe = try language(forms, fixed: fixed, rule: impossible, regressive: regressive, scoped: scoped)
        let varying = try language(forms, fixed: fixed, rule: possible, regressive: regressive, scoped: scoped)
        let phrase = try reading(forms, tiers: [tier])
        let unchanged = try bothAPIs(safe, phrase)
        XCTAssertNotNil(unchanged.syllables[1].first)
        XCTAssertNil(unchanged.connectedSpeechAlignment)
        XCTAssertThrowsError(try varying.trace(phrase: phrase)) {
            XCTAssertEqual($0 as? ConnectedSpeechError, .ambiguous(boundary: 2, ruleID: possible.id))
        }
    }
}

private extension ConnectedSpeechEligibilityReviewTests {
    func bothAPIs(_ language: Language, _ phrase: PhonologicalPhrase) throws -> PhraseRealizationTrace {
        let result = try language.trace(phrase: phrase)
        XCTAssertEqual(try language.realize(phrase: phrase), result.syllables)
        return result
    }

    func form(
        _ id: String, nucleus: [Phoneme.ID] = ["a"], coda: [Phoneme.ID] = [], stress: Syllable.Stress = .unannotated
    ) throws -> PhonologicalForm {
        try .init(id: id, syllables: [.init(coda: coda, nucleus: nucleus, stress: stress)])
    }

    func language(
        _ forms: [PhonologicalForm], fixed: [Phoneme.ID: Set<AllophonicRule>], rule: ConnectedSpeechRule,
        regressive: [PhrasePhonology.SegmentRule] = [], scoped: [PhrasePhonology.ScopedSegmentRule] = []
    ) throws -> Language {
        let profile = try PhrasePhonology(segmentRules: regressive, scopedSegmentRules: scoped, connectedSpeechRules: [rule])
        var rules = fixed
        rules["a"] = [.init(conditions: [], output: Phone("a"))]
        let phonology = try Phonology(
            phonemeRules: rules,
            phonemes: ["a": PhonemeFixture.vowel(id: "a"), "t": PhonemeFixture.consonant(id: "t"), "q": PhonemeFixture.vowel(id: "q")],
            phrasePhonology: profile
        )
        return try Language(id: "review", name: "Connected speech eligibility", phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map {
            ($0.id, $0)
        }), phonology: phonology)
    }

    func reading(_ forms: [PhonologicalForm], tiers: [PhonologicalPhrase.ProsodicTier] = []) throws -> PhonologicalPhrase {
        try .init(id: "review", forms: forms.map(\.id), boundaries: Array(repeating: .word, count: forms.count - 1), phrasing: tiers)
    }
}
