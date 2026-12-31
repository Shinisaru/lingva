import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T03WorldMapExampleTests: XCTestCase {
    func testBrokenMapReferencesFailAtTheAuthoredInput() throws {
        let input = World.avenAndSola
        let forest = try descent(input.nodes)
        XCTAssertThrowsError(try project(input, forest: forest, population: input.population.filter { $0.id != "luma-meadow-ford" })) {
            let error = $0 as? GenerationError
            XCTAssertEqual(error?.code, "missingLocalityPopulation")
            XCTAssertEqual(error?.ownerID, "luma-meadow-ford")
            XCTAssertEqual(error?.path, ["eligibleIDs", "0"])
        }
        let missing = Tree.Edge("luma-meadow-bend", "ridge-ford")
        XCTAssertThrowsError(try project(input, forest: forest, neighbours: input.neighbourOverrides + [missing])) {
            let error = $0 as? GenerationError
            XCTAssertEqual(error?.path, ["placement", "inclusions", "3", "second"])
        }
    }

    func testContactReferencesRejectUnknownAndWrongStageOrSplit() throws {
        let input = World.avenAndSola
        let forest = try descent(input.nodes)
        let contacts = try XCTUnwrap(self.contacts(in: input, forest: forest))
        let later = contacts[1]
        let variations: [(String, [World.Anchor], [String])] = [
            ("meadow-ford", later.anchors, ["recipientStageID"]),
            ("ridge-ford-stage", later.anchors, ["anchors", "1"]),
            ("meadow-ford-stage", [World.Anchor(order: .after, splitID: "missing")], ["anchors", "0"]),
            ("meadow-ford-stage", [World.Anchor(order: .before, splitID: "meadow-split")], ["anchors", "0"])
        ]
        try variations.forEach { recipient, anchors, path in
            let broken = World.Contact(
                later.id, donor: later.donorStageID, recipient: recipient, strength: later.strength,
                domains: later.domains, anchors: anchors
            )
            XCTAssertThrowsError(try self.contacts(in: input, forest: forest, supplied: .supplied([contacts[0], broken]))) {
                XCTAssertEqual($0 as? BrokenReference, BrokenReference(path: ["contacts", "1"] + path))
            }
        }
    }

    func testExpandedMapKeepsLocalityIdentityAndBothKindsOfOwnership() throws {
        let input = World.avenAndSola
        let forest = try descent(input.nodes)
        let map = try project(input, forest: forest)
        let reordered = try project(
            input, forest: descent(Array(input.nodes.reversed())), population: Array(input.population.reversed())
        )
        XCTAssertEqual(map.blocks, input.blocks)
        XCTAssertEqual(map.localities.map(\.id), input.localityIDs)
        XCTAssertEqual(map.localities, reordered.localities)
        XCTAssertEqual(map.pairs, reordered.pairs)
        XCTAssertEqual(Set(input.nodes.filter { $0.name == "Ford" }.map(\.id)), ["luma-meadow-ford", "luma-ridge-ford"])

        try map.localities.forEach { row in
            let expected = try XCTUnwrap(Tree.expectedMembership[row.id])
            XCTAssertEqual(row.id, row.population.shares.id)
            XCTAssertEqual(row.descentRootID, expected.ancestors.last)
            XCTAssertEqual(row.descentParentID, expected.parentID)
            XCTAssertEqual(forest.ancestors(of: row.id), expected.ancestors)
            XCTAssertEqual(Set(row.neighbours.keys), Tree.expectedNeighbours[row.id, default: []])
            XCTAssertEqual(row.population.shares.shareOfParent, Tree.shares[row.id].map(fraction))
            let share = Tree.expectedSharesOfPopulationRoot[row.id] ?? .init(1, 1)
            XCTAssertEqual(row.population.shares.shareOfRoot, fraction(share))
            let populationRoot = row.id.hasPrefix("luma-") ? "luma" : row.descentRootID == "sola" ? "sola" : "tari"
            XCTAssertEqual(row.population.shares.populationRootID, populationRoot)
        }
        let rows = byID(map)
        XCTAssertEqual(rows["luma-meadow-ford"]?.neighbours["sola-inlet"], [.explicitlyIncluded])
        XCTAssertEqual(rows["sola-inlet"]?.neighbours["luma-meadow-ford"], [.explicitlyIncluded])
        XCTAssertEqual(rows["luma-ridge-ford"]?.neighbours["luma-meadow-bend"], [.consecutive, .explicitlyIncluded])
        XCTAssertEqual(rows["luma-lake-quay"]?.placement, .unplaced)
        XCTAssertEqual(rows["sola-shore"]?.placement, .placed(blockIndex: 3, localityIndex: 0))
        XCTAssertEqual(rows["sola-shore"]?.neighbours, [:])
    }

    func testGermanBlockCrossesAncestryWithAnExplicitEmptyContactSet() throws {
        let input = World.german
        let forest = try descent(input.nodes)
        let map = try project(input, forest: forest)
        let rows = byID(map)
        XCTAssertEqual(map.blocks, [["low", "central", "upper"], ["frisian"], ["low-franconian"]])
        XCTAssertEqual(map.localities.map(\.id), ["low", "central", "upper", "frisian", "low-franconian"])
        XCTAssertEqual(rows["low"]?.descentParentID, "north-sea")
        XCTAssertEqual(rows["central"]?.descentParentID, "high")
        XCTAssertEqual(rows["upper"]?.descentParentID, "high")
        XCTAssertTrue(map.localities.allSatisfy { $0.descentRootID == "west-germanic" })
        XCTAssertFalse(forest.contains("german"))
        XCTAssertEqual(map.localities.map { $0.population.shares.populationRootID },
                       ["german", "german", "german", "frisian", "low-franconian"])
        XCTAssertEqual(map.localities.map { $0.population.shares.shareOfRoot },
                       [.init(3, 10), .init(2, 5), .init(3, 10), .init(1, 1), .init(1, 1)])
        XCTAssertEqual(map.pairs, [
            .init(first: "central", reasons: [.consecutive], second: "low"),
            .init(first: "central", reasons: [.consecutive], second: "upper"),
            .init(first: "frisian", reasons: [.explicitlyIncluded], second: "low"),
            .init(first: "central", reasons: [.explicitlyIncluded], second: "low-franconian")
        ])
        XCTAssertEqual(try contacts(in: input, forest: forest), [])
        XCTAssertNil(try contacts(in: input, forest: forest, supplied: .unprovided))
        XCTAssertEqual(try project(input, forest: forest).pairs, map.pairs)
    }

    func testHistoricalOpportunitiesKeepStageOwnershipDirectionAndSplitOrder() throws {
        let input = World.avenAndSola
        let forest = try descent(input.nodes)
        let opportunities = try XCTUnwrap(contacts(in: input, forest: forest))
        XCTAssertEqual(opportunities.map(\.id), ["before-luma-and-sola-splits", "inlet-to-meadow-ford", "meadow-ford-to-inlet"])
        let owners = Dictionary(uniqueKeysWithValues: input.stages.map { ($0.id, $0.varietyID) })
        XCTAssertEqual(opportunities.map { owners[$0.donorStageID] }, ["sola", "sola-inlet", "luma-meadow-ford"])
        XCTAssertEqual(opportunities.map { owners[$0.recipientStageID] }, ["luma", "luma-meadow-ford", "sola-inlet"])
        XCTAssertEqual(owners["ridge-ford-stage"], "luma-ridge-ford")
        XCTAssertEqual(opportunities.map(\.strength), [.weak, .strong, .weak])
        XCTAssertEqual(opportunities.map(\.domains), [[.vocabulary], [.sounds, .vocabulary], [.wordFormation]])
        XCTAssertEqual(opportunities[0].anchors, [
            .init(order: .before, splitID: "sola-split"), .init(order: .before, splitID: "luma-split")
        ])
        let after = [
            World.Anchor(order: .after, splitID: "luma-split"), .init(order: .after, splitID: "meadow-split"),
            .init(order: .after, splitID: "sola-split")
        ]
        XCTAssertEqual(opportunities[1].anchors, after)
        XCTAssertEqual(opportunities[2].anchors, after)
        XCTAssertEqual(forest.root(of: "sola-inlet"), "sola")
        XCTAssertEqual(forest.root(of: "luma-meadow-ford"), "aven")
    }

    func testStepTwoIsolateAndHistoricalStatusRemainSeparateFromLocality() throws {
        let input = World.avenAndSola
        let stepTwo = input.nodes.filter { $0.kind != .dialect && $0.kind != .dialectGroup }
        let forest = try descent(stepTwo)
        let evidence = stepTwo.map { node -> BranchRoles.Evidence in
            let role: BranchRoles.Role
            let status: BranchRoles.HistoricalStatus
            switch node.kind {
            case .family:
                (role, status) = (.familyAnchor, .unresolved)
            case .language, .isolate:
                (role, status) = (.languagePlacement, .extant)
            case .extinctBranch:
                (role, status) = (.branch, .extinct)
            default:
                (role, status) = (.branch, .unresolved)
            }
            return .init(id: node.id, label: node.name, role: role,
                         completeness: node.kind == .unfinishedBranch ? .unfinished : .complete, historicalStatus: status)
        }
        let roles = try BranchRoles(forest: forest, rootKinds: [.init(id: "aven", kind: .family), .init(id: "sola", kind: .isolate)],
                                    evidence: evidence)
        XCTAssertEqual(roles.rootKind(of: "sola"), .isolate)
        XCTAssertEqual(Set(roles.placements.map(\.id)), ["luma", "tari", "sola"])
        XCTAssertEqual(roles.unfinished.map(\.id), ["aven-pending"])
        XCTAssertEqual(roles.evidence(for: "aven-pending")?.historicalStatus, .unresolved)
        XCTAssertEqual(roles.evidence(for: "aven-ash")?.historicalStatus, .extinct)
        XCTAssertEqual(roles.evidence(for: "aven-ash")?.completeness, .complete)
        XCTAssertEqual(forest.ancestors(of: "aven-ash"), Tree.expectedExtinctMembership.ancestors)
        let expanded = try descent(input.nodes)
        XCTAssertEqual(expanded.children(of: "sola"), ["sola-inlet", "sola-shore"])
        let map = try project(input, forest: expanded)
        let unmapped = Set(["aven-pending", "aven-ash", "sola"])
        XCTAssertTrue(unmapped.isDisjoint(with: Set(map.localities.map(\.id))))
        XCTAssertTrue(Set(["aven-pending", "aven-ash"]).isDisjoint(with: Set(input.population.map(\.id))))
    }
}

private extension T03WorldMapExampleTests {
    struct BrokenReference: Equatable, Error {
        let path: [String]
    }

    struct UnexpectedDraw: Error {}

    typealias Tree = ExpandedTreeExamples
    typealias World = WorldMapExamples

    func byID(_ map: LocalityMap) -> [String: LocalityMap.Locality] {
        Dictionary(uniqueKeysWithValues: map.localities.map { ($0.id, $0) })
    }

    // Check only the references and relative anchors authored in these fixtures.
    func contacts(in input: World.Map, forest: OrderedBranchForest, supplied: World.Contacts? = nil) throws -> [World.Contact]? {
        var stages: [String: String] = [:]
        try input.stages.enumerated().forEach { index, stage in
            if !forest.contains(stage.varietyID) {
                throw BrokenReference(path: ["stages", String(index), "varietyID"])
            }
            if stages.updateValue(stage.varietyID, forKey: stage.id) != nil {
                throw BrokenReference(path: ["stages", String(index), "id"])
            }
        }
        var splits: [String: String] = [:]
        try input.splits.enumerated().forEach { index, split in
            let expected = forest.children(of: split.parentID)
            if let expected, split.childIDs.count >= 2, expected.count == split.childIDs.count, Set(expected) == Set(split.childIDs) {
                if splits.updateValue(split.parentID, forKey: split.id) != nil {
                    throw BrokenReference(path: ["splits", String(index), "id"])
                }
            } else {
                throw BrokenReference(path: ["splits", String(index), "childIDs"])
            }
        }

        switch supplied ?? input.contacts {
        case .unprovided:
            return nil
        case .supplied(let rows):
            var seen = Set<String>()
            try rows.enumerated().forEach { index, row in
                let path = ["contacts", String(index)]
                if !seen.insert(row.id).inserted {
                    throw BrokenReference(path: path + ["id"])
                }
                guard let donor = stages[row.donorStageID] else {
                    throw BrokenReference(path: path + ["donorStageID"])
                }
                guard let recipient = stages[row.recipientStageID], row.recipientStageID != row.donorStageID else {
                    throw BrokenReference(path: path + ["recipientStageID"])
                }
                try row.anchors.enumerated().forEach { offset, anchor in
                    let anchorPath = path + ["anchors", String(offset)]
                    guard let split = splits[anchor.splitID] else { throw BrokenReference(path: anchorPath) }
                    switch anchor.order {
                    case .before:
                        if donor != split && recipient != split { throw BrokenReference(path: anchorPath) }
                    case .after:
                        if !forest.isAncestor(split, of: donor), !forest.isAncestor(split, of: recipient) {
                            throw BrokenReference(path: anchorPath)
                        }
                    }
                }
            }
            return rows
        }
    }

    func descent(_ nodes: [Tree.Node]) throws -> OrderedBranchForest {
        let membership = try BranchMembership(nodes: nodes.map { .init(id: $0.id, parentID: $0.parentID) })
        return try OrderedBranchForest(nodes: nodes.map { node in
            .init(id: node.id, parentID: node.parentID, rootID: membership.ancestors(of: node.id)?.last ?? node.id,
                  childIDs: nodes.filter { $0.parentID == node.id }.map(\.id))
        })
    }

    func fraction(_ share: Tree.Fraction) -> SpeakerShares.Fraction {
        .init(share.numerator, share.denominator)
    }

    func project(
        _ input: World.Map, forest: OrderedBranchForest,
        population: [World.Population]? = nil, neighbours: [Tree.Edge]? = nil
    ) throws -> LocalityMap {
        let population = (population ?? input.population).map { row -> PopulationTrial.Node in
            switch row.placement {
            case .root:
                .init(id: row.id, placement: .root)
            case .child(let parent, let share):
                .init(id: row.id, placement: .child(parentID: parent, request: .fixed(fraction(share))))
            }
        }
        return try LocalityMap(
            descent: forest, population: population, eligibleIDs: input.localityIDs,
            blocks: input.blocks, ordering: .exact, inclusions: (neighbours ?? input.neighbourOverrides).map { ($0.first, $0.second) },
            populationDraw: { _ in throw UnexpectedDraw() }
        )
    }
}
