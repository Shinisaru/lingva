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
            }
        }
        let common = phoneSets.dropFirst().reduce(phoneSets.first ?? []) { $0.intersection($1) }
        return common.count > 1 ? .ambiguous(common.sorted { $0.id < $1.id }) : .undetermined
    }
}
