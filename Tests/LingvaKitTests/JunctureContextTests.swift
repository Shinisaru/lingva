@testable import LingvaKit
import XCTest

final class JunctureContextTests: XCTestCase {
    func testDiagnosticsWithoutEffectiveTargetsPreserveEmptyClassWarnings() throws {
        let empty = PhonemeClass(id: "consonants", predicates: [.isConsonant])
        let rule = ClassAllophonicRule(conditions: [], output: .fixed(Phone("t")))
        let ban = ForbiddenJuncture(kind: .codaOnset, left: .id("s"), right: .id("t"))
        let withoutRules = try Phonology(phonemes: inventory, forbiddenJunctures: [ban])
        let withEmptyClass = try Phonology(classRules: [empty.id: [rule]], phonemeClasses: [empty.id: empty],
                                            phonemes: inventory, forbiddenJunctures: [ban])
        XCTAssertEqual(withoutRules.authoringDiagnostics, [])
        XCTAssertEqual(withEmptyClass.authoringDiagnostics, [.emptyTargetClass(id: empty.id)])
    }

    func testFragmentMarginsRetainAllInventoryMembersWithTheSamePlacement() throws {
        let members = ["t", "k", "p", "s"].map { PhonemeFixture.consonant(id: $0) } + [PhonemeFixture.vowel(id: "a")]
        let phonology = try Phonology(
            phonemes: Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0) }),
            syllablePatterns: [.onset: [[], [.feature(.isConsonant)]], .nucleus: [[.id("a")]], .coda: [[.id("s")]]],
            forbiddenJunctures: [.init(kind: .codaOnset, left: .id("s"), right: .id("p"))]
        )
        let fragment = try Syllable(coda: ["s"], nucleus: ["a"], stress: .unstressed)
        let margins = phonology.licensedMargins(for: fragment)
        let following = Set(margins.flatMap { $0.next.phonemes.map(\.id) })
        XCTAssertEqual(following, ["a", "t", "k", "s"])
        XCTAssertTrue(margins.contains { $0.next.wordEdge })
    }

    func testConflictAndReachabilityRequireTheSameLicensedOccurrence() throws {
        let previous = AllophonicRule.Condition.neighbour(.init(direction: .previous, domain: .sameSyllable), matches: .id("a"))
        let next = AllophonicRule.Condition.neighbour(.init(direction: .next, domain: .samePhonologicalWord), matches: .id("t"))
        let afterA = AllophonicRule(conditions: [previous], output: Phone("z"))
        let beforeT = AllophonicRule(conditions: [next], output: Phone("ʃ"))
        let both = try AllophonicVariation(conditions: [previous, next], outputs: [Phone("x"), Phone("h")])
        let restriction = ForbiddenJuncture(kind: .codaOnset, left: .id("s"), right: .id("t"))

        func diagnostics(_ bans: [ForbiddenJuncture]) throws -> [Phonology.Diagnostic] {
            try Phonology(phonemeRules: ["s": [afterA, beforeT]], phonemes: inventory,
                          syllablePatterns: [.onset: [[.id("s")], [.id("t")]], .nucleus: [[.id("a")], [.id("t")]], .coda: [[.id("s")], [.id("n")]]],
                          variationRules: ["s": [both]], forbiddenJunctures: bans).authoringDiagnostics
        }
        // In coda position /s/ can follow /a/. In onset position it can precede /t/.
        XCTAssertEqual(try diagnostics([restriction]), [
            .unreachableVariation(target: "s", rule: both, reason: "no licensed occurrence of the target satisfies all conditions")
        ])
        XCTAssertTrue(try diagnostics([]).contains { diagnostic in
            switch diagnostic {
            case .conflictingOutputs: true
            default: false
            }
        })
    }

    func testForbiddenContactRemovesOnlyTheIneligibleExternalNeighbour() throws {
        let beforeT = AllophonicRule(conditions: [.neighbour(.init(direction: .next, domain: .samePhonologicalWord), matches: .id("t"))],
                                     output: Phone("ʃ"))
        let fragment = try Syllable(coda: ["s"], nucleus: ["a"], stress: .unstressed)
        let patterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [.onset: [[], [.id("t")]], .nucleus: [[.id("a")]], .coda: [[], [.id("s")]]]
        func phonology(_ scope: ForbiddenJuncture.Scope) throws -> Phonology {
            try Phonology(elsewherePhones: ["s": Phone("s")], phonemeRules: ["s": [beforeT]], phonemes: inventory, syllablePatterns: patterns,
                          forbiddenJunctures: [.init(kind: .codaOnset, left: .id("s"), right: .id("t"), scope: scope)])
        }
        XCTAssertEqual(try phonology(.anywhere).realize(fragment).coda, [.realized(Phone("s"))])
        XCTAssertEqual(try phonology(.wordInitial).realize(fragment).coda, [.undetermined])
    }

    func testWordInitialBanChangesPossibleFragmentEdgesAndElsewhereCoverage() throws {
        let initial = AllophonicRule(conditions: [.atWordEdge(.start)], output: Phone("e"))
        let afterT = AllophonicRule(conditions: [.neighbour(.init(direction: .previous, domain: .samePhonologicalWord), matches: .id("t"))],
                                    output: Phone("ɑ"))
        let restriction = ForbiddenJuncture(kind: .nucleusCoda, left: .id("a"), right: .id("t"), scope: .wordInitial)
        func phonology(nuclei: Set<[Phoneme.Match]>) throws -> Phonology {
            try Phonology(elsewherePhones: ["a": Phone("a")], phonemeRules: ["a": [initial, afterT]], phonemes: inventory,
                          syllablePatterns: [.onset: [[]], .nucleus: nuclei, .coda: [[.id("t")]]], forbiddenJunctures: [restriction])
        }
        let fragment = try Syllable(coda: ["t"], nucleus: ["a"], stress: .unstressed)
        let constrained = try phonology(nuclei: [[.id("a")], [.id("i")]])
        XCTAssertEqual(try constrained.realize(fragment).nucleus, [.realized(Phone("ɑ"))])
        XCTAssertEqual(constrained.authoringDiagnostics, [
            .unreachableRule(target: "a", rule: initial, reason: "no licensed occurrence of the target satisfies all conditions"),
            .unreachableElsewhere(target: "a")
        ])
        // Without /it/ there is no licensed initial syllable anywhere in the profile.
        let emptyLanguage = try phonology(nuclei: [[.id("a")]])
        XCTAssertEqual(emptyLanguage.authoringDiagnostics, [.unlicensedTarget(target: "a")])
        XCTAssertThrowsError(try emptyLanguage.realize(fragment)) {
            XCTAssertEqual($0 as? Syllable.ValidationError, .noLicensedWordPosition)
        }
    }

    func testFeatureRulesCanUseAChangedNeighbourInAJointlyLicensedContext() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let nasalize = AllophonicRule.FeatureChange(conditions: [], operation: .set(.nasality(.nasal)))
        let lengthen = AllophonicRule.FeatureChange(conditions: [.neighbour(next, matches: .feature(.nasality(.nasal)))],
                                                   stageID: "lengthen", operation: .set(.quantity(.long)))
        let profiles = try ["i": SurfaceProfile(rules: [nasalize]), "a": SurfaceProfile(rules: [lengthen])]
        let patterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [.onset: [[]], .nucleus: [[.id("a")]], .coda: [[.id("i")], [.id("s")]]]
        func diagnostics(ban: String) throws -> [Phonology.Diagnostic] {
            try Phonology(phonemes: inventory, syllablePatterns: patterns, surfaceProfiles: profiles,
                          processStages: [.init(id: "lengthen", input: .previousStage)],
                          forbiddenJunctures: [.init(kind: .nucleusCoda, left: .id("a"), right: .id(ban))]).authoringDiagnostics
        }
        XCTAssertEqual(try diagnostics(ban: "s"), [])
        XCTAssertTrue(try diagnostics(ban: "i").contains(.unreachableFeatureChange(target: "a", rule: lengthen, reason: unavailableContext)))
    }

    func testSearchCrossesOnlyTransparentLicensedTransitionsAndCopiesNeedADonor() throws {
        let search = SegmentSearch(direction: .next, domain: .samePhonologicalWord, eligible: .id("t"), transparent: [.id("s")], blockers: [])
        let scan = AllophonicRule.FeatureChange(conditions: [], trigger: search, operation: .set(.quantity(.long)))
        let copy = AllophonicRule.FeatureChange(conditions: [], operation: .copy(.quantity, from: .init(direction: .next, domain: .sameSyllable)))
        let profiles = try ["a": SurfaceProfile(rules: [scan]), "s": SurfaceProfile(rules: [copy])]
        let patterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [.onset: [[], [.id("t")]], .nucleus: [[.id("a")]], .coda: [[.id("s")]]]
        func diagnostics(_ scope: ForbiddenJuncture.Scope) throws -> [Phonology.Diagnostic] {
            try Phonology(phonemes: inventory, syllablePatterns: patterns, surfaceProfiles: profiles,
                          forbiddenJunctures: [.init(kind: .codaOnset, left: .id("s"), right: .id("t"), scope: scope)]).authoringDiagnostics
        }
        let missingDonor = Phonology.Diagnostic.unreachableFeatureChange(target: "s", rule: copy, reason: unavailableContext)
        XCTAssertEqual(try diagnostics(.anywhere), [.unreachableFeatureChange(target: "a", rule: scan, reason: unavailableContext), missingDonor])
        XCTAssertEqual(try diagnostics(.wordFinal), [missingDonor])
    }

    func testSequenceDiagnosticsLocateTheFirstImpossiblePrefix() throws {
        let cl = PhonemeClass(id: "short", predicates: [.quantity(.short)])
        let cluster = try SequenceRule(id: "cluster", pattern: [.id("s"), .id("t"), .memberOf(cl.id)], output: [])
        let patterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [.onset: [[], [.id("t")]], .nucleus: [[.id("a")]], .coda: [[.id("s")]]]
        func diagnostics(scope: ForbiddenJuncture.Scope) throws -> [Phonology.Diagnostic] {
            try Phonology(phonemeClasses: [cl.id: cl], phonemes: inventory, syllablePatterns: patterns, sequenceRules: [cluster],
                          forbiddenJunctures: [.init(kind: .codaOnset, left: .id("s"), right: .id("t"), scope: scope)]).authoringDiagnostics
        }
        XCTAssertEqual(try diagnostics(scope: .anywhere), [.unreachableSequenceSlot(ruleID: cluster.id, index: 1)])
        XCTAssertEqual(try diagnostics(scope: .wordInitial), [])
    }

    func testSequenceDiagnosticsRespectTheStartAndEndAnchorsIndependently() throws {
        let start = try SequenceRule(id: "at-start", pattern: [.id("i"), .id("n")], atStart: true, output: [])
        let end = try SequenceRule(id: "at-end", pattern: start.pattern, atEnd: true, output: [])
        let anywhere = try SequenceRule(id: "anywhere", pattern: start.pattern, output: [])
        let patterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [
            .onset: [[], [.id("t")]], .nucleus: [[.id("i")]], .coda: [[], [.id("n")]]
        ]
        let beforeAnotherSyllable = try Phonology(phonemes: inventory, syllablePatterns: patterns, sequenceRules: [start, end, anywhere],
            forbiddenJunctures: [.init(kind: .nucleusCoda, left: .id("i"), right: .id("n"), scope: .wordFinal)])
        XCTAssertEqual(beforeAnotherSyllable.authoringDiagnostics, [.unreachableSequenceSlot(ruleID: end.id, index: 1)])

        let onset = try SequenceRule(id: "onset-at-start", pattern: [.id("s"), .id("a")], atStart: true, output: [])
        let onsetAnywhere = try SequenceRule(id: "onset-anywhere", pattern: onset.pattern, output: [])
        let afterAnotherSyllable = try Phonology(phonemes: inventory,
            syllablePatterns: [.onset: [[], [.id("s")]], .nucleus: [[.id("a")]], .coda: [[]]],
            sequenceRules: [onset, onsetAnywhere],
            forbiddenJunctures: [.init(kind: .onsetNucleus, left: .id("s"), right: .id("a"), scope: .wordInitial)])
        XCTAssertEqual(afterAnotherSyllable.authoringDiagnostics, [.unreachableSequenceSlot(ruleID: onset.id, index: 0)])
    }

    func testBothSequenceAnchorsMustMatchOnTheSamePath() throws {
        let nuclei = PhonemeClass(id: "nuclei", predicates: [.isVowel])
        let pattern: [Phoneme.Match] = [.memberOf(nuclei.id), .id("n")]
        let start = try SequenceRule(id: "start", pattern: pattern, atStart: true, output: [])
        let end = try SequenceRule(id: "end", pattern: pattern, atEnd: true, output: [])
        let both = try SequenceRule(id: "both", pattern: pattern, atStart: true, atEnd: true, output: [])
        let initial = ForbiddenJuncture(kind: .nucleusCoda, left: .id("i"), right: .id("n"), scope: .wordInitial)
        let final = ForbiddenJuncture(kind: .nucleusCoda, left: .id("a"), right: .id("n"), scope: .wordFinal)
        func profile(_ bans: [ForbiddenJuncture]) throws -> Phonology {
            try Phonology(phonemeClasses: [nuclei.id: nuclei], phonemes: inventory,
                          syllablePatterns: [.onset: [[]], .nucleus: [[.id("a")], [.id("i")]], .coda: [[.id("n")]]],
                          sequenceRules: [start, end, both], forbiddenJunctures: bans)
        }
        XCTAssertEqual(try profile([initial, final]).authoringDiagnostics, [.unreachableSequenceSlot(ruleID: both.id, index: 1)])
        XCTAssertEqual(try profile([initial]).authoringDiagnostics, [])
    }

    func testSyllableDomainSearchCannotSkipAForbiddenOnsetNucleusPair() throws {
        let search = SegmentSearch(direction: .next, domain: .sameSyllable, eligible: .id("i"), transparent: [], blockers: [])
        let scan = AllophonicRule.FeatureChange(conditions: [.inConstituent(.onset)], trigger: search, operation: .set(.quantity(.long)))
        let phonology = try Phonology(phonemes: inventory, syllablePatterns: [.onset: [[], [.id("a")]], .nucleus: [[.id("a")], [.id("i")]], .coda: [[]]],
                                      surfaceProfiles: ["a": SurfaceProfile(rules: [scan])],
                                      forbiddenJunctures: [.init(kind: .onsetNucleus, left: .id("a"), right: .id("i"))])
        XCTAssertEqual(phonology.authoringDiagnostics, [.unreachableFeatureChange(target: "a", rule: scan, reason: unavailableContext)])
    }

    private var inventory: [Phoneme.ID: Phoneme] {
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        return Dictionary(uniqueKeysWithValues: ["a", "i", "s", "t", "n"].map { id in
            (id, Phoneme(id: id, kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral, quantity: .short))
        })
    }

    private var unavailableContext: String { "no licensed occurrence supplies the required context" }
}
