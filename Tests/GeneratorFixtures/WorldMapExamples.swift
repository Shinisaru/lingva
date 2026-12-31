/// Hand-authored inputs for map, contact and target-planning tests.
package enum WorldMapExamples {
    package struct Anchor: Equatable, Sendable {
        package let order: RelativeOrder
        package let splitID: String

        package init(order: RelativeOrder, splitID: String) {
            self.order = order
            self.splitID = splitID
        }
    }

    package struct Contact: Equatable, Sendable {
        package let anchors: [Anchor]
        package let domains: [Domain]
        package let donorStageID: String
        package let id: String
        package let recipientStageID: String
        package let strength: Strength

        package init(
            _ id: String, donor: String, recipient: String, strength: Strength, domains: [Domain], anchors: [Anchor]
        ) {
            self.anchors = anchors
            self.domains = domains
            self.donorStageID = donor
            self.id = id
            self.recipientStageID = recipient
            self.strength = strength
        }
    }

    package enum Contacts: Equatable, Sendable {
        case supplied([Contact])
        case unprovided
    }

    package enum Domain: Equatable, Sendable {
        case sounds, vocabulary, wordFormation
    }

    package struct Map: Equatable, Sendable {
        package let blocks: [[String]]
        package let contacts: Contacts
        package let localityIDs: [String]
        package let neighbourOverrides: [ExpandedTreeExamples.Edge]
        package let nodes: [ExpandedTreeExamples.Node]
        package let population: [Population]
        package let splits: [Split]
        package let stages: [Stage]
    }

    package struct Population: Equatable, Sendable {
        package let id: String
        package let placement: PopulationPlacement
    }

    package enum PopulationPlacement: Equatable, Sendable {
        case child(parentID: String, share: ExpandedTreeExamples.Fraction)
        case root
    }

    package enum RelativeOrder: Equatable, Sendable {
        case after, before
    }

    package struct Split: Equatable, Sendable {
        package let childIDs: [String]
        package let id: String
        package let parentID: String
    }

    package struct Stage: Equatable, Sendable {
        package let id: String
        package let varietyID: String
    }

    package enum Strength: Equatable, Sendable {
        case strong, weak
    }

    package static let avenAndSola = Map(
        blocks: [
            ["luma-meadow-bend", "luma-ridge-ford"], ["luma-ridge-pass", "tari"], ["sola-inlet"],
            ["sola-shore"], ["luma-meadow-ford"], ["luma-meadow-plain"]
        ],
        contacts: .supplied([
            .init("before-luma-and-sola-splits", donor: "early-sola", recipient: "early-luma",
                  strength: .weak, domains: [.vocabulary],
                  anchors: [.init(order: .before, splitID: "sola-split"), .init(order: .before, splitID: "luma-split")]),
            .init("inlet-to-meadow-ford", donor: "inlet-stage", recipient: "meadow-ford-stage",
                  strength: .strong, domains: [.sounds, .vocabulary], anchors: laterAnchors),
            .init("meadow-ford-to-inlet", donor: "meadow-ford-stage", recipient: "inlet-stage",
                  strength: .weak, domains: [.wordFormation], anchors: laterAnchors)
        ]),
        localityIDs: [
            "luma-meadow-ford", "luma-meadow-plain", "luma-meadow-bend", "luma-ridge-ford", "luma-ridge-pass",
            "luma-lake-quay", "tari", "sola-inlet", "sola-shore"
        ],
        neighbourOverrides: ExpandedTreeExamples.neighbours,
        nodes: ExpandedTreeExamples.nodes + [ExpandedTreeExamples.optionalExtinctBranch],
        population: expandedPopulation,
        splits: [
            .init(childIDs: ["luma-meadow", "luma-ridge", "luma-lake"], id: "luma-split", parentID: "luma"),
            .init(childIDs: ["luma-meadow-ford", "luma-meadow-plain", "luma-meadow-bend"],
                  id: "meadow-split", parentID: "luma-meadow"),
            .init(childIDs: ["sola-inlet", "sola-shore"], id: "sola-split", parentID: "sola")
        ],
        stages: [
            .init(id: "early-luma", varietyID: "luma"),
            .init(id: "early-sola", varietyID: "sola"),
            .init(id: "inlet-stage", varietyID: "sola-inlet"),
            .init(id: "meadow-ford-stage", varietyID: "luma-meadow-ford"),
            .init(id: "ridge-ford-stage", varietyID: "luma-ridge-ford")
        ]
    )

    package static let german = Map(
        blocks: [["low", "central", "upper"], ["frisian"], ["low-franconian"]],
        contacts: .supplied([]),
        localityIDs: ["low", "central", "upper", "frisian", "low-franconian"],
        neighbourOverrides: [.init("frisian", "low"), .init("central", "low-franconian")],
        nodes: [
            .init("west-germanic", "West Germanic", .family),
            .init("north-sea", "North Sea Germanic", .branch, parentID: "west-germanic"),
            .init("frisian", "Frisian", .language, parentID: "north-sea"),
            .init("low", "Low German", .language, parentID: "north-sea"),
            .init("low-franconian", "Low Franconian", .language, parentID: "west-germanic"),
            .init("high", "High German", .branch, parentID: "west-germanic"),
            .init("upper", "Upper German", .language, parentID: "high"),
            .init("central", "Central German", .language, parentID: "high")
        ],
        population: [
            .init(id: "german", placement: .root),
            .init(id: "low", placement: .child(parentID: "german", share: .init(3, 10))),
            .init(id: "central", placement: .child(parentID: "german", share: .init(2, 5))),
            .init(id: "upper", placement: .child(parentID: "german", share: .init(3, 10))),
            .init(id: "frisian", placement: .root),
            .init(id: "low-franconian", placement: .root)
        ],
        splits: [],
        stages: []
    )

    private static let expandedPopulation: [Population] = {
        let roots: [Population] = ["luma", "sola", "tari"].map { .init(id: $0, placement: .root) }
        return roots + ExpandedTreeExamples.nodes.compactMap { node in
            guard let share = ExpandedTreeExamples.shares[node.id], let parent = node.parentID else { return nil }
            return Population(id: node.id, placement: .child(parentID: parent, share: share))
        }
    }()

    private static let laterAnchors: [Anchor] = [
        .init(order: .after, splitID: "luma-split"), .init(order: .after, splitID: "meadow-split"),
        .init(order: .after, splitID: "sola-split")
    ]
}
