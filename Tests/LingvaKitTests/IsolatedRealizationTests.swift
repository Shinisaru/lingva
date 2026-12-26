import LingvaKit
import XCTest

final class IsolatedRealizationTests: XCTestCase {
    private static let candidates: [AllophonicRule] = {
        let previous = AllophonicRule.Neighbour(direction: .previous, domain: .samePhonologicalWord)
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        return [
            .init(conditions: [], output: Phone("a")),
            .init(conditions: [.atWordEdge(.start)], output: Phone("e")),
            .init(conditions: [.neighbour(previous, matches: .id("a"))], output: Phone("e")),
            .init(conditions: [.atWordEdge(.end)], output: Phone("i")),
            .init(conditions: [.neighbour(next, matches: .id("a"))], output: Phone("i")),
            .init(conditions: [.inStressedSyllable], output: Phone("u"))
        ]
    }()

    func testDeclaredSyllableEdgesAgreeWithConcreteWordCompletions() throws {
        let a = try Syllable(nucleus: ["a"], stress: .unstressed)
        let ka = try Syllable(nucleus: ["a"], onset: ["k"], stress: .unstressed)
        let ak = try Syllable(coda: ["k"], nucleus: ["a"], stress: .unstressed)
        let kak = try Syllable(coda: ["k"], nucleus: ["a"], onset: ["k"], stress: .unstressed)
        let inventory = ["a": PhonemeFixture.vowel(id: "a"), "k": PhonemeFixture.consonant(id: "k")]

        func check(
            _ direction: AllophonicRule.Neighbour.Direction, codas: Set<[Phoneme.Match]>,
            licensedSyllables: [Syllable], expected: PhoneRealization,
            file: StaticString = #filePath, line: UInt = #line
        ) throws {
            let neighbour = AllophonicRule.Neighbour(direction: direction, domain: .samePhonologicalWord)
            let rule = AllophonicRule(conditions: [.neighbour(neighbour, matches: .id("k"))], output: Phone("ə"))
            let phonology = try Phonology(
                elsewherePhones: ["a": Phone("a")], phonemeRules: ["a": [rule]], phonemes: inventory,
                syllablePatterns: [.onset: [[], [.id("k")]], .nucleus: [[.id("a")]], .coda: codas]
            )
            let margins = [[]] + licensedSyllables.map { [$0] }
            let complete = try margins.flatMap { prefix in
                try margins.map { suffix in
                    let word = prefix + [a] + suffix
                    try phonology.validate(phonologicalWord: word)
                    return try phonology.realize(phonologicalWord: word)[prefix.count].nucleus[0]
                }
            }
            XCTAssertEqual(expectedOutcome(across: complete), expected, file: file, line: line)
            XCTAssertEqual(try phonology.realize(a).nucleus, [expected], file: file, line: line)
        }

        try check(.previous, codas: [[]], licensedSyllables: [a, ka], expected: .realized(Phone("a")))
        try check(.next, codas: [[]], licensedSyllables: [a, ka], expected: .undetermined)
        try check(.previous, codas: [[], [.id("k")]], licensedSyllables: [a, ka, ak, kak], expected: .undetermined)
        // A final /k/ in the second coda alternative requires a uvular in the first slot.
        try check(.previous, codas: [[], [.feature(.consonant(.primaryPlace(.uvular))), .id("k")]],
                  licensedSyllables: [a, ka], expected: .realized(Phone("a")))
    }

    func testEveryRuleSubsetAgreesWithAllConcreteCompletions() throws {
        let subsets = Self.candidates.reduce([Set<AllophonicRule>()]) { subsets, candidate in
            subsets + subsets.map { $0.union([candidate]) }
        }
        let isolated = try Syllable(nucleus: ["a"], stress: .unannotated)
        let targetSyllables = try [Syllable.Stress.unstressed, .primary, .secondary].map {
            try Syllable(nucleus: ["a"], stress: $0)
        }

        try [["a"], ["a", "o"]].forEach { inventoryIDs in
            let inventory = Dictionary(uniqueKeysWithValues: inventoryIDs.map { ($0, PhonemeFixture.vowel(id: $0)) })
            let margins: [[Syllable]] = [[]] + (try inventoryIDs.map { [try Syllable(nucleus: [$0], stress: .unstressed)] })
            try subsets.dropFirst().forEach { rules in
                try [nil, Phone("o")].forEach { elsewhere in
                    let set = try AllophonicRuleSet(elsewhere: elsewhere, rules: rules)
                    let phonology = try Phonology(allophonicRules: ["a": set], phonemes: inventory)
                    let complete = try margins.flatMap { prefix in
                        try margins.flatMap { suffix in
                            try targetSyllables.map { target in
                                let word = prefix + [target] + suffix
                                return try phonology.realize(phonologicalWord: word)[prefix.count].nucleus[0]
                            }
                        }
                    }
                    XCTAssertEqual(try phonology.realize(isolated).nucleus, [expectedOutcome(across: complete)])
                }
            }
        }
    }

    func testMissingContextPreservesAllGuaranteedPhones() throws {
        let unknown = try Syllable(nucleus: ["a"], stress: .unannotated)
        let inventory = ["a": PhonemeFixture.vowel(id: "a")]
        try [Self.candidates, Array(Self.candidates.reversed())].forEach { orderedRules in
            let set = try AllophonicRuleSet(rules: Set(orderedRules))
            let phonology = try Phonology(allophonicRules: ["a": set], phonemes: inventory)
            XCTAssertEqual(try phonology.realize(unknown).nucleus, [.ambiguous([Phone("a"), Phone("e"), Phone("i")])])
        }
    }

    func testSuppliedWordUsesItsObservedNeighbourEvenWhenTheParseFailsValidation() throws {
        let previous = AllophonicRule.Neighbour(direction: .previous, domain: .samePhonologicalWord)
        let rule = AllophonicRule(conditions: [.neighbour(previous, matches: .id("k"))], output: Phone("ə"))
        let phonology = try Phonology(
            elsewherePhones: ["a": Phone("a")], phonemeRules: ["a": [rule]],
            phonemes: ["a": PhonemeFixture.vowel(id: "a"), "k": PhonemeFixture.consonant(id: "k")],
            syllablePatterns: [.onset: [[], [.id("k")]], .nucleus: [[.id("a")]], .coda: [[]]]
        )
        let word = try [
            Syllable(coda: ["k"], nucleus: ["a"], stress: .unstressed),
            Syllable(nucleus: ["a"], stress: .unstressed)
        ]
        XCTAssertThrowsError(try phonology.validate(phonologicalWord: word))
        XCTAssertEqual(try phonology.realize(phonologicalWord: word)[1].nucleus, [.realized(Phone("ə"))])
    }

    private func expectedOutcome(across complete: [PhoneRealization]) -> PhoneRealization {
        if let first = complete.first, complete.allSatisfy({ $0 == first }) { return first }
        let phoneSets: [Set<Phone>] = complete.map { outcome in
            switch outcome {
            case let .ambiguous(phones): return Set(phones)
            case let .realized(phone): return [phone]
            case .unmapped: return []
            case .undetermined:
                XCTFail("A complete word with annotated stress has a determined outcome.")
                return []
            case .variants:
                XCTFail("These fixed-phone fixtures have no declaration licensing alternatives.")
                return []
            }
        }
        let common = phoneSets.dropFirst().reduce(phoneSets.first ?? []) { $0.intersection($1) }
        return common.count > 1 ? .ambiguous(common.sorted { $0.id < $1.id }) : .undetermined
    }
}
