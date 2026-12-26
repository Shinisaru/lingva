import LingvaKit
import XCTest

final class ProcessDiagnosticTests: XCTestCase {
    func testEarlierChangeCanUnblockAnEligibleDonor() throws {
        let search = SegmentSearch(direction: .next, domain: .samePhonologicalWord, eligible: .id("i"),
                                   transparent: [], blockers: [.feature(.nasality(.oral))])
        let target = AllophonicRule.FeatureChange(conditions: [], stageID: "lengthen", trigger: search, operation: .set(.quantity(.long)))
        let earlier = AllophonicRule.FeatureChange(conditions: [], operation: .set(.nasality(.nasal)))
        let profiles = try ["a": SurfaceProfile(rules: [target]), "i": SurfaceProfile(rules: [earlier])]
        let word = try [Syllable(nucleus: ["a", "i"], stress: .unstressed)]
        let underlying = try Phonology(phonemes: inventory, surfaceProfiles: profiles, processStages: [.init(id: "lengthen", input: .underlying)])
        let derived = try Phonology(phonemes: inventory, surfaceProfiles: profiles, processStages: [.init(id: "lengthen", input: .previousStage)])

        XCTAssertEqual(underlying.authoringDiagnostics, [.unreachableFeatureChange(target: "a", rule: target, reason: donorReason)])
        XCTAssertTrue(derived.authoringDiagnostics.isEmpty)
        XCTAssertEqual(try derived.realize(phonologicalWord: word)[0].nucleus, [.realized(Phone("aː")), .realized(Phone("ĩ"))])
    }

    func testImpossibleNeighbourIdentitiesAreDiagnosedWithEitherInput() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let rule = AllophonicRule.FeatureChange(conditions: [.neighbour(next, matches: .id("a")), .neighbour(next, matches: .id("i"))],
                                               stageID: "target", operation: .set(.quantity(.long)))
        try [ProcessStage.Input.underlying, .previousStage].forEach { input in
            let phonology = try Phonology(phonemes: inventory, surfaceProfiles: ["a": SurfaceProfile(rules: [rule])],
                                          processStages: [.init(id: "target", input: input)])
            XCTAssertEqual(phonology.authoringDiagnostics, [.unreachableFeatureChange(target: "a", rule: rule, reason: neighbourReason)])
        }
    }

    func testPreviousStageChecksTheImmutablePartOfClassMembership() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let nasalConsonants = PhonemeClass(id: "nasal consonants", predicates: [.isConsonant, .nasality(.nasal)])
        let nasalVowels = PhonemeClass(id: "nasal vowels", predicates: [.isVowel, .nasality(.nasal)])
        func rule(_ phonemeClass: PhonemeClass) -> AllophonicRule.FeatureChange {
            .init(conditions: [.neighbour(next, matches: .id("i")), .neighbour(next, matches: .memberOf(phonemeClass.id))],
                  stageID: "lengthen", operation: .set(.quantity(.long)))
        }
        let impossible = rule(nasalConsonants)
        let reachable = rule(nasalVowels)
        let earlier = AllophonicRule.FeatureChange(conditions: [], stageID: "nasalize", operation: .set(.nasality(.nasal)))
        let phonology = try Phonology(phonemeClasses: [nasalConsonants.id: nasalConsonants, nasalVowels.id: nasalVowels], phonemes: inventory,
                                      surfaceProfiles: ["a": SurfaceProfile(rules: [impossible, reachable]), "i": SurfaceProfile(rules: [earlier])],
                                      processStages: [.init(id: "nasalize", input: .underlying), .init(id: "lengthen", input: .previousStage)])
        XCTAssertEqual(phonology.authoringDiagnostics, [.unreachableFeatureChange(target: "a", rule: impossible, reason: neighbourReason)])
        let word = try [Syllable(nucleus: ["a", "i"], stress: .unstressed)]
        XCTAssertEqual(try phonology.realize(phonologicalWord: word)[0].nucleus, [.realized(Phone("aː")), .realized(Phone("ĩ"))])
    }

    func testSearchDiagnosticsIdentifyBlockedDonorsAndOutwardWordEdges() throws {
        func change(_ direction: AllophonicRule.Neighbour.Direction, eligible: Phoneme.Match, blockers: Set<Phoneme.Match> = [],
                    conditions: Set<AllophonicRule.Condition> = []) -> AllophonicRule.FeatureChange {
            let search = SegmentSearch(direction: direction, domain: .samePhonologicalWord, eligible: eligible, transparent: [], blockers: blockers)
            return .init(conditions: conditions, stageID: "scan", trigger: search, operation: .set(.quantity(.long)))
        }

        let nasal = AllophonicRule.FeatureChange(conditions: [], operation: .set(.nasality(.nasal)))
        let cases: [(AllophonicRule.FeatureChange, String?)] = [
            (change(.next, eligible: .id("i"), blockers: [.id("i")]), donorReason),
            (change(.next, eligible: .feature(.isVowel), blockers: [.id("a"), .id("i")]), donorReason),
            (change(.previous, eligible: .feature(.nasality(.nasal)), blockers: [.feature(.nasality(.nasal))]), donorReason),
            (change(.next, eligible: .id("i"), conditions: [.atWordEdge(.end)]), "a word-final segment cannot search later in the word"),
            (change(.previous, eligible: .id("i"), conditions: [.atWordEdge(.start)]), "a word-initial segment cannot search earlier in the word"),
            (change(.next, eligible: .feature(.isVowel), blockers: [.id("a")], conditions: [.atWordEdge(.start)]), nil),
            (change(.previous, eligible: .id("i"), conditions: [.atWordEdge(.end)]), nil)
        ]
        try cases.forEach { rule, reason in
            let phonology = try Phonology(phonemes: inventory, surfaceProfiles: ["a": SurfaceProfile(rules: [rule]), "i": SurfaceProfile(rules: [nasal])],
                                          processStages: [.init(id: "scan", input: .previousStage)])
            XCTAssertEqual(phonology.authoringDiagnostics, reason.map { [.unreachableFeatureChange(target: "a", rule: rule, reason: $0)] } ?? [])
        }
    }
}

private extension ProcessDiagnosticTests {
    var donorReason: String { "no inventory phoneme can be selected as an unblocked trigger" }

    var inventory: [Phoneme.ID: Phoneme] {
        let heights: [String: Vowel.Height] = ["a": .open, "i": .close]
        return Dictionary(uniqueKeysWithValues: heights.map { id, height in
            let vowel = Vowel(initialQuality: .init(height: height, backness: .front, rounding: .unrounded, tongueRoot: .unmarked))
            return (id, Phoneme(id: id, kind: .vowel(vowel), phonation: .modal, nasality: .oral, quantity: .short))
        })
    }

    var neighbourReason: String { "no inventory phoneme satisfies all tests on the next neighbour" }
}
