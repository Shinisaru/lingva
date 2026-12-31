import GeneratorFixtures
import XCTest

final class G05ExpandedTreeTests: XCTestCase {
    func testAncestryAndNeighboursAgainstAuthoredExpectationsAfterReordering() throws {
        try [Example.nodes, Array(Example.nodes.reversed())].forEach { orders in
            let nodes = try index(orders)
            let membership = try memberships(nodes)
            XCTAssertEqual(membership, Example.expectedMembership)
            XCTAssertEqual(descendants(for: Set(Example.expectedDescendants.keys), in: membership), Example.expectedDescendants)

            let reversedEdges = Example.neighbours.reversed().map { Example.Edge($0.second, $0.first) }
            let neighbours = try adjacency(orders == Example.nodes ? Example.neighbours : reversedEdges, in: nodes)
            XCTAssertEqual(neighbours, Example.expectedNeighbours)
            XCTAssertTrue(neighbours["luma-meadow-ford", default: []].contains("sola-inlet"))
            XCTAssertTrue(Set(membership["luma-meadow-ford"]?.ancestors ?? [])
                .isDisjoint(with: membership["sola-inlet"]?.ancestors ?? []))
            XCTAssertEqual(Set(membership["luma-ridge-pass"]?.ancestors ?? [])
                .intersection(membership["tari"]?.ancestors ?? []), ["aven"])

            XCTAssertEqual(Set(orders.filter { $0.name == "Ford" }.map(\.id)), ["luma-meadow-ford", "luma-ridge-ford"])
            XCTAssertEqual(membership["luma-meadow-ford"]?.parentID, "luma-meadow")
            XCTAssertEqual(membership["luma-ridge-ford"]?.parentID, "luma-ridge")
            XCTAssertEqual(nodes["sola"]?.kind, .isolate)
            XCTAssertEqual(nodes["aven-pending"]?.kind, .unfinishedBranch)
            XCTAssertEqual(Set(Example.geographicPatterns.keys), ["luma-meadow", "luma-ridge", "luma-lake", "sola"])
            XCTAssertTrue(Example.geographicPatterns.keys.allSatisfy { nodes[$0] != nil })
        }
    }

    func testDamagedSharesAndOverridesRejectMissingOrInvalidAllocations() throws {
        let nodes = try index(Example.nodes)
        var shares = Example.shares
        shares.removeValue(forKey: "luma-meadow-plain")
        XCTAssertThrowsError(try populationShares(shares, in: nodes)) {
            XCTAssertEqual($0 as? Damage, .incompleteShares("luma-meadow"))
        }
        shares = Example.shares
        shares["luma-ridge-ford"] = .init(7, 10)
        XCTAssertThrowsError(try populationShares(shares, in: nodes)) {
            XCTAssertEqual($0 as? Damage, .wrongTotal("luma-ridge"))
        }
        shares["luma-ridge-ford"] = .init(3, 0)
        XCTAssertThrowsError(try populationShares(shares, in: nodes)) {
            XCTAssertEqual($0 as? Damage, .invalidShare("luma-ridge-ford"))
        }

        let override = Example.meadowOverride
        let overlapping = Example.Override(
            parentID: override.parentID, fixed: override.fixed,
            freeWeights: override.freeWeights.merging(["luma-meadow-ford": 1]) { _, added in added }
        )
        XCTAssertThrowsError(try allocation(overlapping, in: nodes)) {
            XCTAssertEqual($0 as? Damage, .invalidOverride(override.parentID))
        }
        let overcommitted = Example.Override(
            parentID: override.parentID, fixed: ["luma-meadow-ford": .init(4, 5), "luma-meadow-bend": .init(2, 5)],
            freeWeights: ["luma-meadow-plain": 1]
        )
        XCTAssertThrowsError(try allocation(overcommitted, in: nodes)) {
            XCTAssertEqual($0 as? Damage, .invalidOverride(override.parentID))
        }
    }

    func testDamagedTreeAndNeighbourControls() throws {
        let nodes = try index(Example.nodes)
        let duplicate = try XCTUnwrap(nodes["luma-ridge-ford"])
        XCTAssertThrowsError(try index(Example.nodes + [duplicate])) {
            XCTAssertEqual($0 as? Damage, .duplicateID(duplicate.id))
        }
        let root = try XCTUnwrap(nodes["aven"])
        var changed = nodes
        changed[root.id] = .init(root.id, root.name, root.kind, parentID: "luma")
        XCTAssertThrowsError(try ancestry(of: root.id, in: changed)) {
            XCTAssertEqual($0 as? Damage, .cycle(root.id))
        }
        changed = nodes
        changed.removeValue(forKey: "aven-west")
        XCTAssertThrowsError(try ancestry(of: "luma", in: changed)) {
            XCTAssertEqual($0 as? Damage, .missingParent("luma", "aven-west"))
        }
        let removedNeighbour = Example.nodes.filter { $0.id != "sola-inlet" }
        XCTAssertThrowsError(try adjacency(Example.neighbours, in: index(removedNeighbour))) {
            XCTAssertEqual($0 as? Damage, .missingNeighbour("sola-inlet"))
        }
        XCTAssertThrowsError(try adjacency([.init("tari", "tari")], in: nodes)) {
            XCTAssertEqual($0 as? Damage, .selfNeighbour("tari"))
        }
    }

    func testExactSharesAndMixedOverrideAgainstAuthoredExpectationsAfterReordering() throws {
        try [Example.nodes, Array(Example.nodes.reversed())].forEach { orders in
            let nodes = try index(orders)
            let totals = try populationShares(Example.shares, in: nodes)
            assertFractions(totals, equal: Example.expectedSharesOfPopulationRoot)
            XCTAssertEqual(Example.shares["luma-meadow-ford"], .init(1, 3))
            XCTAssertEqual(Example.shares["luma-lake-quay"], .init(1, 1))
            XCTAssertTrue(try XCTUnwrap(totals["luma-ridge-ford"]).sameValue(as: .init(18, 100)))

            let local = try allocation(Example.meadowOverride, in: nodes)
            assertFractions(local, equal: Example.expectedMeadowOverrideShares)
            let revised = Example.shares.merging(local) { _, override in override }
            let after = try populationShares(revised, in: nodes)
            assertFractions(
                after, equal: Example.expectedSharesOfPopulationRoot.merging(Example.expectedMeadowOverrideSharesOfLuma) { _, override in override }
            )
            ["luma-ridge-ford", "luma-lake-quay", "sola-inlet"].forEach { id in
                XCTAssertEqual(after[id], totals[id])
            }
        }
    }

    func testOptionalExtinctBranchAddsOnlyItsAuthoredMembership() throws {
        let extinct = Example.optionalExtinctBranch
        XCTAssertFalse(Example.nodes.contains { $0.kind == .extinctBranch })
        XCTAssertEqual(extinct.kind, .extinctBranch)
        XCTAssertNil(Example.shares[extinct.id])
        let nodes = try index([extinct] + Array(Example.nodes.reversed()))
        let expanded = try memberships(nodes)
        XCTAssertEqual(expanded, Example.expectedMembership.merging([extinct.id: Example.expectedExtinctMembership]) { original, _ in original })
        let actual = descendants(for: Set(Example.expectedDescendants.keys), in: expanded)
        var expected = Example.expectedDescendants
        expected["aven"]?.insert(extinct.id)
        expected["aven-east"]?.insert(extinct.id)
        XCTAssertEqual(actual, expected)
        XCTAssertEqual(try adjacency(Example.neighbours, in: nodes), Example.expectedNeighbours)
        assertFractions(try populationShares(Example.shares, in: nodes), equal: Example.expectedSharesOfPopulationRoot)
    }
}

private extension G05ExpandedTreeTests {
    enum Damage: Error, Equatable {
        case cycle(String)
        case duplicateID(String)
        case incompleteShares(String)
        case invalidOverride(String)
        case invalidShare(String)
        case missingNeighbour(String)
        case missingParent(String, String)
        case selfNeighbour(String)
        case wrongTotal(String)
    }

    typealias Example = ExpandedTreeExamples
    typealias Fraction = Example.Fraction

    func adjacency(_ edges: [Example.Edge], in nodes: [String: Example.Node]) throws -> [String: Set<String>] {
        try edges.reduce(into: [:]) { byID, edge in
            if nodes[edge.first] == nil { throw Damage.missingNeighbour(edge.first) }
            if nodes[edge.second] == nil { throw Damage.missingNeighbour(edge.second) }
            if edge.first == edge.second { throw Damage.selfNeighbour(edge.first) }
            byID[edge.first, default: []].insert(edge.second)
            byID[edge.second, default: []].insert(edge.first)
        }
    }

    func allocation(_ override: Example.Override, in nodes: [String: Example.Node]) throws -> [String: Fraction] {
        let children = Set(nodes.values.filter { $0.parentID == override.parentID }.map(\.id))
        let fixed = Set(override.fixed.keys)
        let free = Set(override.freeWeights.keys)
        if children != fixed.union(free) || !fixed.isDisjoint(with: free) ||
            !override.fixed.values.allSatisfy(\.isShare) || override.freeWeights.isEmpty || override.freeWeights.values.contains(where: { $0 <= 0 }) {
            throw Damage.invalidOverride(override.parentID)
        }
        let totalFixed = override.fixed.values.reduce(Fraction(0, 1)) { $0.adding($1) }
        let remaining = Fraction(totalFixed.denominator - totalFixed.numerator, totalFixed.denominator)
        if remaining.numerator < 0 { throw Damage.invalidOverride(override.parentID) }
        let totalWeight = override.freeWeights.values.reduce(0, +)
        let allocated = override.freeWeights.mapValues { remaining.multiplied(by: .init($0, totalWeight)) }
        return override.fixed.merging(allocated) { original, _ in original }
    }

    func ancestry(of id: String, in nodes: [String: Example.Node]) throws -> [String] {
        var seen = Set([id])
        var child = id
        var ancestors: [String] = []
        while let parent = nodes[child]?.parentID {
            if nodes[parent] == nil { throw Damage.missingParent(child, parent) }
            if !seen.insert(parent).inserted { throw Damage.cycle(parent) }
            ancestors.append(parent)
            child = parent
        }
        return ancestors
    }

    func assertFractions(
        _ actual: [String: Fraction], equal expected: [String: Fraction], file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertEqual(Set(actual.keys), Set(expected.keys), file: file, line: line)
        expected.forEach { id, fraction in
            XCTAssertTrue(actual[id]?.sameValue(as: fraction) == true, id, file: file, line: line)
        }
    }

    func descendants(for ids: Set<String>, in membership: [String: Example.Membership]) -> [String: Set<String>] {
        ids.reduce(into: [:]) { result, id in
            result[id] = Set(membership.filter { $0.value.ancestors.contains(id) }.keys)
        }
    }

    func index(_ nodes: [Example.Node]) throws -> [String: Example.Node] {
        try nodes.reduce(into: [:]) { table, node in
            if table.updateValue(node, forKey: node.id) != nil { throw Damage.duplicateID(node.id) }
        }
    }

    func memberships(_ nodes: [String: Example.Node]) throws -> [String: Example.Membership] {
        try nodes.mapValues { .init(parentID: $0.parentID, ancestors: try ancestry(of: $0.id, in: nodes)) }
    }

    func populationShares(_ shares: [String: Fraction], in nodes: [String: Example.Node]) throws -> [String: Fraction] {
        let groups = try shares.reduce(into: [String: [String]]()) { result, pair in
            guard pair.value.isShare, let parent = nodes[pair.key]?.parentID else { throw Damage.invalidShare(pair.key) }
            result[parent, default: []].append(pair.key)
        }
        try groups.forEach { parent, childIDs in
            let siblings = Set(nodes.values.filter { $0.parentID == parent }.map(\.id))
            if siblings != Set(childIDs) { throw Damage.incompleteShares(parent) }
            let total = childIDs.compactMap { shares[$0] }.reduce(Fraction(0, 1)) { $0.adding($1) }
            if !total.sameValue(as: .init(1, 1)) { throw Damage.wrongTotal(parent) }
        }
        return try shares.reduce(into: [:]) { result, pair in
            let ancestors = try ancestry(of: pair.key, in: nodes).prefix { shares[$0] != nil }
            result[pair.key] = ancestors.compactMap { shares[$0] }.reduce(pair.value) { $0.multiplied(by: $1) }
        }
    }
}

private extension ExpandedTreeExamples.Fraction {
    var isShare: Bool { denominator > 0 && numerator >= 0 && numerator <= denominator }

    func adding(_ other: Self) -> Self {
        .init(numerator * other.denominator + other.numerator * denominator, denominator * other.denominator)
    }

    func multiplied(by other: Self) -> Self {
        .init(numerator * other.numerator, denominator * other.denominator)
    }

    func sameValue(as other: Self) -> Bool {
        numerator * other.denominator == other.numerator * denominator
    }
}
