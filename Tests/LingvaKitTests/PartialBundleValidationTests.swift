import LingvaKit
import XCTest

final class PartialBundleValidationTests: XCTestCase {
    func testAllSmallDisjointAssignmentsAndOccurrenceOrders() throws {
        let options: [Bundle] = [["x": "on"], ["y": "on"], ["z": "on"], ["x": "on", "y": "on"]]
        let families = (1...15).map { mask in
            options.enumerated().filter { mask & (1 << $0.offset) != 0 }.map(\.element)
        }
        let orders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
        let readings = try orders.map { try reading(order: $0) }
        let entries = orders.map { entry(order: $0) }
        var accepted = 0
        var rejected = 0

        try (0..<3_375).forEach { index in
            let rows = [families[index % 15], families[index / 15 % 15], families[index / 225]]
            let assignments = disjointAssignments(rows)
            let grammar = try makeGrammar(rows)
            if assignments.isEmpty { rejected += 1 } else { accepted += 1 }
            try orders.indices.forEach { permutation in
                let order = orders[permutation]
                let context = "case \(index), occurrence order \(order)"
                if assignments.isEmpty {
                    XCTAssertThrowsError(try WordStructure(grammar: grammar, entries: [entries[permutation]]), context) {
                        XCTAssertEqual($0 as? Grammar.ValidationError, .init(
                            path: ["entries", "0", "forms", "0", "features"], reason: Self.incompatible
                        ), context)
                    }
                } else {
                    XCTAssertNoThrow(try WordStructure(grammar: grammar, entries: [entries[permutation]]), context)
                }
                let viable = Set(assignments.map { $0[order[0]] })
                XCTAssertThrowsError(try grammar.validate(readings[permutation]), context) {
                    XCTAssertEqual($0 as? Grammar.ValidationError,
                                   expectedError(for: viable, firstOccurrence: order[0]), context)
                }
            }
        }
        XCTAssertEqual(accepted, 1_976)
        XCTAssertEqual(rejected, 1_399)
    }

    func testDeepIterativeCompletionInOneComponent() throws {
        let rows: [[Bundle]] = (0..<8_192).map { [["key-\($0)": "on"], ["key-\($0 + 1)": "on"]] }
        let grammar = try makeGrammar(rows)
        XCTAssertNoThrow(try WordStructure(grammar: grammar, entries: [entry(order: Array(rows.indices))]))
    }

    func testDisconnectedInterleavedChoicesDoNotHideImpossibility() throws {
        let independent: [[Bundle]] = (0..<18).map { [["u\($0)": "on"], ["v\($0)": "on"]] }
        let bottleneck: [Bundle] = [["a": "on"], ["b": "on"]]
        let rows = [[["a": "on"], ["d": "on"]]] + independent + [bottleneck, bottleneck] + independent
        let grammar = try makeGrammar(rows)
        let order = Array(rows.indices)
        XCTAssertNoThrow(try WordStructure(grammar: grammar, entries: [entry(order: order)]))
        XCTAssertThrowsError(try grammar.validate(reading(order: order))) {
            XCTAssertEqual($0 as? Grammar.ValidationError, .init(
                path: ["words", "0", "features", "d", "value"],
                reason: "incomplete bundle for `0`. Supply and link a value for `d`"
            ))
        }
    }

    func testEquivalentRemainingAlternativesUnderDifferentPrefixes() throws {
        let n = 15
        let first: [Bundle] = [["a": "on"], ["d": "on"]]
        let independent: [[Bundle]] = (0..<n).map { [["u\($0)": "on"], ["v\($0)": "on"]] }
        let bottleneck: [Bundle] = [["a": "on"], ["b": "on"], ["c": "on"]]
        let tails: [[Bundle]] = (0..<n).map { [["u\($0)": "on", "v\($0)": "on"], ["t\($0)": "on"], ["a": "on"]] }
        let joint = Dictionary(uniqueKeysWithValues: independent.flatMap { $0.flatMap { $0 } })
        let cases = [
            [first] + independent + Array(repeating: bottleneck, count: 3) + tails,
            [first] + independent + Array(repeating: bottleneck + [joint], count: 3)
        ]
        try cases.forEach { rows in
            let grammar = try makeGrammar(rows)
            let order = Array(rows.indices)
            try [order, [0] + order.dropFirst().reversed()].forEach { permutation in
                XCTAssertNoThrow(try WordStructure(grammar: grammar, entries: [entry(order: permutation)]))
                XCTAssertThrowsError(try grammar.validate(reading(order: permutation))) {
                    XCTAssertEqual($0 as? Grammar.ValidationError, .init(
                        path: ["words", "0", "features", "d", "value"],
                        reason: "incomplete bundle for `0`. Supply and link a value for `d`"
                    ))
                }
            }
        }
    }

    func testIndependentChoicesKeepOnlyTheViableFirstAlternative() throws {
        let bottleneck: [Bundle] = [["a": "on"], ["b": "on"], ["c": "on"]]
        try [0, 5, 10, 15].forEach { count in
            let independent: [[Bundle]] = (0..<count).map { [["u\($0)": "on"], ["v\($0)": "on"]] }
            try [[["a": "on"], ["d": "on"]], [["d": "on"]]].forEach { first in
                let rows = [first] + independent + Array(repeating: bottleneck, count: 3)
                let grammar = try makeGrammar(rows)
                let order = Array(rows.indices)
                XCTAssertNoThrow(try WordStructure(grammar: grammar, entries: [entry(order: order)]))
                XCTAssertNoThrow(try WordStructure(grammar: grammar, entries: [entry(order: Array(order.reversed()))]))
                XCTAssertThrowsError(try grammar.validate(reading(order: order))) {
                    XCTAssertEqual($0 as? Grammar.ValidationError, .init(
                        path: ["words", "0", "features", "d", "value"],
                        reason: "incomplete bundle for `0`. Supply and link a value for `d`"
                    ))
                }
            }
        }
    }

    func testSharedAvailabilityPreservesOriginalAlternativesAndRealizationPath() throws {
        let rows = [
            [["a": "on"], ["b": "on"]], [["a": "on", "b": "on"], ["x": "on"]], [["x": "on"], ["y": "on"]]
        ]
        let grammar = try makeGrammar(rows)
        XCTAssertThrowsError(try grammar.validate(reading(order: [0, 1, 2]))) {
            XCTAssertEqual($0 as? Grammar.ValidationError, .init(
                path: ["words", "0", "features"], reason: "incomplete bundle for `0`. Supply and link `a` or `b`"
            ))
        }

        let mandatory = try makeGrammar([[["a": "on"]], rows[1], rows[2]])
        XCTAssertThrowsError(try mandatory.validate(reading(order: [0, 1, 2], features: ["a": .init(value: .specified("on"))]))) {
            XCTAssertEqual($0 as? Grammar.ValidationError, .init(
                path: ["words", "0", "features", "a", "realization"],
                reason: "incomplete bundle for `0`. Supply and link a value for `a`"
            ))
        }
        let annotated = try reading(order: [0, 1, 2], features: [
            "a": .init(value: .specified("on"), realization: .morpheme("0")),
            "x": .init(value: .specified("on"), realization: .morpheme("1")),
            "y": .init(value: .specified("on"), realization: .morpheme("2"))
        ])
        XCTAssertNoThrow(try mandatory.validate(annotated))
    }
}

private extension PartialBundleValidationTests {
    typealias Bundle = [String: String]
    typealias Reading = PreparedGrammaticalReading

    static let incompatible = "licensed bundles are incompatible across morpheme occurrences `0`, `1`, `2`"

    func disjointAssignments(_ rows: [[Bundle]]) -> [[Set<String>]] {
        // Enumerate the Cartesian product directly, then reject repeated categories.
        rows[0].flatMap { first in
            rows[1].flatMap { second in
                rows[2].compactMap { third in
                    let keys = Array(first.keys) + second.keys + third.keys
                    return Set(keys).count == keys.count ? [Set(first.keys), Set(second.keys), Set(third.keys)] : nil
                }
            }
        }
    }

    func entry(order: [Int]) -> WordEntry {
        let form = WordForm(id: "form", morphemes: order.map { .init(id: String($0), morphemeID: String($0)) })
        return .init(id: "entry", senses: [], forms: [form])
    }

    func expectedError(for viable: Set<Set<String>>, firstOccurrence: Int) -> Grammar.ValidationError {
        let path = ["words", "0", "features"]
        guard let first = viable.first else { return .init(path: path, reason: Self.incompatible) }
        let required = first.sorted().first { category in viable.allSatisfy { $0.contains(category) } }
        if let required {
            return .init(path: path + [required, "value"],
                         reason: "incomplete bundle for `\(firstOccurrence)`. Supply and link a value for `\(required)`")
        }
        let alternatives = viable.map { $0.sorted().map { "`\($0)`" }.joined(separator: ", ") }.sorted()
        return .init(path: path,
                     reason: "incomplete bundle for `\(firstOccurrence)`. Supply and link " + alternatives.joined(separator: " or "))
    }

    func makeGrammar(_ rows: [[Bundle]]) throws -> Grammar {
        let categories = rows.flatMap { $0 }.reduce(into: [String: Set<String>]()) { values, bundle in
            bundle.forEach { values[$0.key, default: []].insert($0.value) }
        }
        let morphemes = rows.enumerated().map { Grammar.Morpheme.withLicensedBundles(id: String($0.offset), licensedBundles: $0.element) }
        return try .init(languageID: "test", categories: categories, morphemes: morphemes)
    }

    func reading(order: [Int], features: [String: Reading.Feature] = [:]) throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "speech", forms: ["spoken"], boundaries: [])
        let word = Reading.Word.withFeatures(id: "word", features: features)
        let morphemes = order.map {
            Reading.MorphemeOccurrence(id: String($0), morphemeID: String($0), grammaticalWordID: word.id,
                                       spans: [.init(wordIndex: 0, segments: $0..<($0 + 1))])
        }
        return .init(id: "reading", languageID: "test", phrase: phrase, words: [word], morphemes: morphemes)
    }
}
