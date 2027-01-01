import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T03ContactReferenceTests: XCTestCase {
    func testAuthoredHistoricalAndDistantStagesResolveWithoutLocality() throws {
        let map = WorldMapExamples.avenAndSola
        let input = try fixtureRows(map)
        let mapStages = stages(map)
        let eligible = eligibleOwners(map)
        let splits = map.splits.map(\.id)
        XCTAssertFalse(map.localityIDs.contains("aven-ash"))
        let distantPair: Set<String> = ["luma-ridge-ford", "sola-inlet"]
        let blockPairs = map.blocks.flatMap { block in
            zip(block, block.dropFirst()).map { Set([$0, $1]) }
        }
        XCTAssertFalse(blockPairs.contains(distantPair))
        XCTAssertFalse(map.neighbourOverrides.contains { Set([$0.first, $0.second]) == distantPair })
        let ridge = row("distant", donor: "inlet-stage", recipient: "ridge-ford-stage", anchors: input[1].anchors)
        let ash = row("past", donor: "ash-historical", recipient: "early-luma")
        let resolved = try XCTUnwrap(rows(Refs(
            eligibleVarietyIDs: eligible + ["aven-ash"], stages: mapStages + [.init(id: "ash-historical", varietyID: "aven-ash")],
            splitIDs: splits, contacts: .supplied([ridge, ash])
        )))
        XCTAssertEqual(resolved.map(\.recipient.varietyID), ["luma-ridge-ford", "luma"])
        XCTAssertEqual(resolved.map(\.donor.varietyID), ["sola-inlet", "aven-ash"])
        XCTAssertEqual(resolved[0].opportunity.anchors, input[1].anchors)
        XCTAssertTrue(resolved[1].splitIDs.isEmpty)
        let bareOwner = row("bare", donor: "aven-ash", recipient: "early-luma")
        try checkError(
            eligible: eligible + ["aven-ash"], stages: mapStages, splits: splits, contacts: [bareOwner],
            code: "unknownContactStageID", owner: "bare", path: ["contacts", "0", "donorStageID"]
        )
    }

    func testAvenAndSolaKeepsExactStageOwnersAndAuthoredDirection() throws {
        let map = WorldMapExamples.avenAndSola
        let input = try fixtureRows(map)
        let forward = try XCTUnwrap(rows(Refs(
            eligibleVarietyIDs: eligibleOwners(map), stages: stages(map), splitIDs: map.splits.map(\.id), contacts: .supplied(input)
        )))
        let reverse = try XCTUnwrap(rows(Refs(
            eligibleVarietyIDs: Array(eligibleOwners(map).reversed()), stages: Array(stages(map).reversed()),
            splitIDs: Array(map.splits.map(\.id).reversed()), contacts: .supplied(Array(input.reversed()))
        )))
        XCTAssertEqual(forward.map(\.opportunity.id), [
            "before-luma-and-sola-splits", "inlet-to-meadow-ford", "meadow-ford-to-inlet"
        ])
        XCTAssertEqual(reverse.map(\.opportunity.id), Array(input.map(\.id).reversed()))
        XCTAssertEqual(forward.map(\.donor.varietyID), ["sola", "sola-inlet", "luma-meadow-ford"])
        XCTAssertEqual(forward.map(\.recipient.varietyID), ["luma", "luma-meadow-ford", "sola-inlet"])
        XCTAssertEqual(forward.map(\.opportunity.strength), ["weak", "strong", "weak"])
        XCTAssertEqual(forward.map(\.opportunity.domains), [["vocabulary"], ["sounds", "vocabulary"], ["wordFormation"]])
        zip(forward, reverse.reversed()).forEach { first, second in
            XCTAssertEqual(first.donor, second.donor)
            XCTAssertEqual(first.recipient, second.recipient)
            XCTAssertEqual(first.donor.id, first.opportunity.donorStageID)
            XCTAssertEqual(first.recipient.id, first.opportunity.recipientStageID)
            XCTAssertEqual(first.opportunity.anchors, second.opportunity.anchors)
            XCTAssertEqual(first.splitIDs, first.opportunity.anchors.map(\.splitID))
            XCTAssertEqual(first.splitIDs, second.splitIDs)
        }
    }

    func testBrokenReferencesReportOriginalFieldsAndOwner() throws {
        let valid = row("valid")
        let cases: [(Refs.Opportunity, String, [String])] = [
            (row(" \t"), "invalidContactReferenceID", ["id"]),
            (valid, "duplicateContactID", ["id"]),
            (row("row", donor: ""), "invalidContactReferenceID", ["donorStageID"]),
            (row("row", donor: "a"), "unknownContactStageID", ["donorStageID"]),
            (row("row", recipient: " "), "invalidContactReferenceID", ["recipientStageID"]),
            (row("row", recipient: "split"), "unknownContactStageID", ["recipientStageID"]),
            (row("row", recipient: "donor"), "sameContactStage", ["recipientStageID"]),
            (row("row", anchors: [.init(order: .after, splitID: "split"), .init(order: .before, splitID: "")]),
             "invalidContactReferenceID", ["anchors", "1", "splitID"]),
            (row("row", anchors: [.init(order: .after, splitID: "split"), .init(order: .before, splitID: "recipient")]),
             "unknownContactSplitID", ["anchors", "1", "splitID"])
        ]
        try cases.forEach { bad, code, field in
            try checkError(contacts: [valid, bad], code: code, owner: bad.id, path: ["contacts", "1"] + field)
        }
    }

    func testCatalogueDeclarationsValidateEvenWhenContactsAreUnprovided() throws {
        try checkError(eligible: ["a", " "], code: "invalidContactReferenceID", owner: " ", path: ["eligibleVarietyIDs", "1"])
        try checkError(eligible: ["é", "e\u{301}"], code: "duplicateContactCatalogueID", owner: "é", path: ["eligibleVarietyIDs", "1"])
        try checkError(splits: ["split", ""], code: "invalidContactReferenceID", owner: "", path: ["splitIDs", "1"])
        try checkError(splits: ["split", "split"], code: "duplicateContactCatalogueID", owner: "split", path: ["splitIDs", "1"])
        let first = Refs.Stage(id: "stage", varietyID: "a")
        try checkError(
            stages: [first, .init(id: "stage", varietyID: "b")], code: "duplicateContactStageID",
            owner: "stage", path: ["stages", "1", "id"]
        )
        try checkError(
            stages: [first, .init(id: "", varietyID: "a")], code: "invalidContactReferenceID", owner: "", path: ["stages", "1", "id"]
        )
        try checkError(
            stages: [first, .init(id: "next", varietyID: "")], code: "invalidContactReferenceID", owner: "next", path: ["stages", "1", "varietyID"]
        )
        try checkError(
            stages: [first, .init(id: "next", varietyID: "split")], code: "unknownContactVarietyID", owner: "next",
            path: ["stages", "1", "varietyID"]
        )
    }

    func testGermanContactPresenceIsIndependentOfNeighbours() throws {
        let map = WorldMapExamples.german
        XCTAssertEqual(map.blocks.reduce(0) { $0 + max($1.count - 1, 0) } + map.neighbourOverrides.count, 4)
        XCTAssertEqual(map.contacts, .supplied([]))
        let supplied = try Refs(eligibleVarietyIDs: map.localityIDs, stages: [], splitIDs: [], contacts: .supplied(fixtureRows(map)))
        let unprovided = try Refs(eligibleVarietyIDs: map.localityIDs, stages: [], splitIDs: [], contacts: .unprovided)
        XCTAssertEqual(rows(supplied)?.count, 0)
        XCTAssertNil(rows(unprovided))
    }

    func testLargeSparseCataloguesResolveInSuppliedOrder() throws {
        let size = 40_000
        let ids = (0..<size).map { "v\($0)" }
        let stages = ids.enumerated().map { Refs.Stage(id: "s\($0.offset)", varietyID: $0.element) }
        let selected = Array(stride(from: size - 2, through: 0, by: -317))
        let contacts = selected.map { offset in
            row("c\(offset)", donor: "s\(offset + 1)", recipient: "s\(offset)", anchors: [.init(order: .after, splitID: "x\(offset)")])
        }
        let result = try XCTUnwrap(rows(Refs(
            eligibleVarietyIDs: ids, stages: Array(stages.reversed()),
            splitIDs: ids.indices.map { "x\($0)" }, contacts: .supplied(contacts)
        )))
        XCTAssertEqual(result.map(\.donor.varietyID), selected.map { ids[$0 + 1] })
        XCTAssertEqual(result.map(\.recipient.varietyID), selected.map { ids[$0] })
        XCTAssertEqual(result.map(\.opportunity.id), contacts.map(\.id))
        XCTAssertEqual(result.map(\.splitIDs), selected.map { ["x\($0)"] })
    }

    func testNamespacesAndSpellingArePreservedWithoutInterpretingPayloadOrTiming() throws {
        let declared = "é"
        let authored = "e\u{301}"
        let stages: [Refs.Stage] = [.init(id: declared, varietyID: authored), .init(id: "next", varietyID: declared)]
        let before = Refs.Anchor(order: .before, splitID: authored)
        let after = Refs.Anchor(order: .after, splitID: declared)
        let contact = Refs.Opportunity(
            anchors: [before, after, before], domains: ["", "same", "same"], donorStageID: authored,
            id: declared, recipientStageID: "next", strength: "  "
        )
        let result = try XCTUnwrap(rows(Refs(
            eligibleVarietyIDs: [declared], stages: stages, splitIDs: [declared], contacts: .supplied([contact])
        ))?.first)
        XCTAssertEqual(result.donor.varietyID, result.recipient.varietyID)
        XCTAssertNotEqual(result.donor.id, result.recipient.id)
        XCTAssertEqual(Array(result.donor.id.utf8), Array(declared.utf8))
        XCTAssertEqual(Array(result.donor.varietyID.utf8), Array(authored.utf8))
        XCTAssertEqual(Array(result.opportunity.donorStageID.utf8), Array(authored.utf8))
        XCTAssertEqual(result.opportunity.anchors, [before, after, before])
        XCTAssertEqual(Array(result.opportunity.anchors[0].splitID.utf8), Array(authored.utf8))
        XCTAssertEqual(result.splitIDs.map { Array($0.utf8) }, Array(repeating: Array(declared.utf8), count: 3))
        XCTAssertEqual(result.opportunity.strength, "  ")
        XCTAssertEqual(result.opportunity.domains, ["", "same", "same"])
        try checkError(
            eligible: [declared], stages: stages, splits: [declared],
            contacts: [row("canonical-self", donor: declared, recipient: authored)], code: "sameContactStage",
            owner: "canonical-self", path: ["contacts", "0", "recipientStageID"]
        )
    }
}

private extension T03ContactReferenceTests {
    struct MissingFixtureContacts: Error {}

    typealias Refs = ContactReferences<String, String>

    func checkError(
        eligible: [String] = ["a", "b"], stages: [Refs.Stage] = [.init(id: "donor", varietyID: "a"), .init(id: "recipient", varietyID: "b")],
        splits: [String] = ["split"], contacts: [Refs.Opportunity]? = nil, code: String, owner: String, path: [String],
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        XCTAssertThrowsError(
            try Refs(eligibleVarietyIDs: eligible, stages: stages, splitIDs: splits, contacts: contacts.map(Refs.Supplied.supplied) ?? .unprovided),
            file: file, line: line
        ) {
            let error = $0 as? GenerationError
            XCTAssertEqual(error?.code, code, file: file, line: line)
            XCTAssertEqual(error?.operation, "resolveContactReferences", file: file, line: line)
            XCTAssertEqual(error?.ownerID, owner, file: file, line: line)
            XCTAssertEqual(error?.path, path, file: file, line: line)
        }
    }

    func eligibleOwners(_ map: WorldMapExamples.Map) -> [String] {
        Array(Set(map.stages.map(\.varietyID))).sorted()
    }

    func fixtureRows(_ map: WorldMapExamples.Map) throws -> [Refs.Opportunity] {
        switch map.contacts {
        case .unprovided:
            throw MissingFixtureContacts()
        case .supplied(let contacts):
            return contacts.map { contact in
                Refs.Opportunity(
                    anchors: contact.anchors.map { .init(order: $0.order == .before ? .before : .after, splitID: $0.splitID) },
                    domains: contact.domains.map { String(describing: $0) }, donorStageID: contact.donorStageID,
                    id: contact.id, recipientStageID: contact.recipientStageID, strength: String(describing: contact.strength)
                )
            }
        }
    }

    func row(
        _ id: String, donor: String = "donor", recipient: String = "recipient", anchors: [Refs.Anchor] = []
    ) -> Refs.Opportunity {
        .init(anchors: anchors, domains: [], donorStageID: donor, id: id, recipientStageID: recipient, strength: "supplied")
    }

    func rows(_ value: Refs) -> [Refs.ResolvedOpportunity]? {
        switch value.evidence {
        case .unprovided: nil
        case .supplied(let rows): rows
        }
    }

    func stages(_ fixture: WorldMapExamples.Map) -> [Refs.Stage] {
        fixture.stages.map { .init(id: $0.id, varietyID: $0.varietyID) }
    }
}
