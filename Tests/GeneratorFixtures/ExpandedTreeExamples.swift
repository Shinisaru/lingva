/// Hand-authored input and expectations for the expanded taxonomy and speaker-share tests.
public enum ExpandedTreeExamples {
    public struct Edge: Equatable, Sendable {
        public let first: String
        public let second: String

        public init(_ first: String, _ second: String) {
            self.first = first
            self.second = second
        }
    }

    public struct Fraction: Equatable, Sendable {
        public let denominator: Int
        public let numerator: Int

        public init(_ numerator: Int, _ denominator: Int) {
            self.denominator = denominator
            self.numerator = numerator
        }
    }

    public enum Kind: Equatable, Sendable {
        case branch, dialect, dialectGroup, extinctBranch, family, isolate, language, unfinishedBranch
    }

    public struct Membership: Equatable, Sendable {
        /// Ordered from immediate parent to root.
        public let ancestors: [String]
        public let parentID: String?

        public init(parentID: String? = nil, ancestors: [String] = []) {
            self.ancestors = ancestors
            self.parentID = parentID
        }
    }

    public struct Node: Equatable, Sendable {
        public let id: String
        public let kind: Kind
        public let name: String
        public let parentID: String?

        public init(_ id: String, _ name: String, _ kind: Kind, parentID: String? = nil) {
            self.id = id
            self.kind = kind
            self.name = name
            self.parentID = parentID
        }
    }

    public struct Override: Equatable, Sendable {
        public let fixed: [String: Fraction]
        public let freeWeights: [String: Int]
        public let parentID: String

        public init(parentID: String, fixed: [String: Fraction], freeWeights: [String: Int]) {
            self.fixed = fixed
            self.freeWeights = freeWeights
            self.parentID = parentID
        }
    }

    public static let expectedDescendants: [String: Set<String>] = [
        "aven": [
            "aven-east", "aven-pending", "aven-west", "luma", "luma-lake", "luma-lake-quay", "luma-meadow",
            "luma-meadow-bend", "luma-meadow-ford", "luma-meadow-plain", "luma-ridge", "luma-ridge-ford",
            "luma-ridge-pass", "tari"
        ],
        "aven-east": ["tari"],
        "aven-pending": [],
        "aven-west": [
            "luma", "luma-lake", "luma-lake-quay", "luma-meadow", "luma-meadow-bend", "luma-meadow-ford",
            "luma-meadow-plain", "luma-ridge", "luma-ridge-ford", "luma-ridge-pass"
        ],
        "sola": ["sola-inlet", "sola-shore"]
    ]
    public static let expectedExtinctMembership = Membership(parentID: "aven-east", ancestors: ["aven-east", "aven"])
    public static let expectedMeadowOverrideShares: [String: Fraction] = [
        "luma-meadow-bend": .init(2, 5), "luma-meadow-ford": .init(2, 5), "luma-meadow-plain": .init(1, 5)
    ]
    public static let expectedMeadowOverrideSharesOfLuma: [String: Fraction] = [
        "luma-meadow-bend": .init(11, 50), "luma-meadow-ford": .init(11, 50), "luma-meadow-plain": .init(11, 100)
    ]
    public static let expectedMembership: [String: Membership] = [
        "aven": .init(),
        "aven-east": .init(parentID: "aven", ancestors: ["aven"]),
        "aven-pending": .init(parentID: "aven", ancestors: ["aven"]),
        "aven-west": .init(parentID: "aven", ancestors: ["aven"]),
        "luma": .init(parentID: "aven-west", ancestors: ["aven-west", "aven"]),
        "luma-lake": .init(parentID: "luma", ancestors: ["luma", "aven-west", "aven"]),
        "luma-lake-quay": .init(parentID: "luma-lake", ancestors: ["luma-lake", "luma", "aven-west", "aven"]),
        "luma-meadow": .init(parentID: "luma", ancestors: ["luma", "aven-west", "aven"]),
        "luma-meadow-bend": .init(parentID: "luma-meadow", ancestors: ["luma-meadow", "luma", "aven-west", "aven"]),
        "luma-meadow-ford": .init(parentID: "luma-meadow", ancestors: ["luma-meadow", "luma", "aven-west", "aven"]),
        "luma-meadow-plain": .init(parentID: "luma-meadow", ancestors: ["luma-meadow", "luma", "aven-west", "aven"]),
        "luma-ridge": .init(parentID: "luma", ancestors: ["luma", "aven-west", "aven"]),
        "luma-ridge-ford": .init(parentID: "luma-ridge", ancestors: ["luma-ridge", "luma", "aven-west", "aven"]),
        "luma-ridge-pass": .init(parentID: "luma-ridge", ancestors: ["luma-ridge", "luma", "aven-west", "aven"]),
        "sola": .init(),
        "sola-inlet": .init(parentID: "sola", ancestors: ["sola"]),
        "sola-shore": .init(parentID: "sola", ancestors: ["sola"]),
        "tari": .init(parentID: "aven-east", ancestors: ["aven-east", "aven"])
    ]
    public static let expectedNeighbours: [String: Set<String>] = [
        "luma-meadow-bend": ["luma-ridge-ford"],
        "luma-meadow-ford": ["sola-inlet"],
        "luma-ridge-ford": ["luma-meadow-bend"],
        "luma-ridge-pass": ["tari"],
        "sola-inlet": ["luma-meadow-ford"],
        "tari": ["luma-ridge-pass"]
    ]
    /// Share of Luma for its subdivisions, or of Sola for its two dialects.
    public static let expectedSharesOfPopulationRoot: [String: Fraction] = [
        "luma-lake": .init(3, 20), "luma-lake-quay": .init(3, 20), "luma-meadow": .init(11, 20),
        "luma-meadow-bend": .init(11, 60), "luma-meadow-ford": .init(11, 60), "luma-meadow-plain": .init(11, 60),
        "luma-ridge": .init(3, 10), "luma-ridge-ford": .init(9, 50), "luma-ridge-pass": .init(3, 25),
        "sola-inlet": .init(1, 2), "sola-shore": .init(1, 2)
    ]
    public static let geographicPatterns = [
        "luma-lake": "compact", "luma-meadow": "continuous", "luma-ridge": "mountainous", "sola": "archipelago"
    ]
    public static let meadowOverride = Override(
        parentID: "luma-meadow", fixed: ["luma-meadow-ford": .init(2, 5)],
        freeWeights: ["luma-meadow-plain": 1, "luma-meadow-bend": 2]
    )
    public static let neighbours: [Edge] = [
        .init("luma-meadow-bend", "luma-ridge-ford"),
        .init("luma-meadow-ford", "sola-inlet"),
        .init("luma-ridge-pass", "tari")
    ]
    public static let nodes: [Node] = [
        .init("aven", "Aven", .family),
        .init("aven-west", "Reed branch", .branch, parentID: "aven"),
        .init("luma", "Luma", .language, parentID: "aven-west"),
        .init("luma-meadow", "Meadow", .dialectGroup, parentID: "luma"),
        .init("luma-meadow-ford", "Ford", .dialect, parentID: "luma-meadow"),
        .init("luma-meadow-plain", "Plain", .dialect, parentID: "luma-meadow"),
        .init("luma-meadow-bend", "Bend", .dialect, parentID: "luma-meadow"),
        .init("luma-ridge", "Ridge", .dialectGroup, parentID: "luma"),
        .init("luma-ridge-ford", "Ford", .dialect, parentID: "luma-ridge"),
        .init("luma-ridge-pass", "Pass", .dialect, parentID: "luma-ridge"),
        .init("luma-lake", "Lake", .dialectGroup, parentID: "luma"),
        .init("luma-lake-quay", "Quay", .dialect, parentID: "luma-lake"),
        .init("aven-east", "Stone branch", .branch, parentID: "aven"),
        .init("tari", "Tari", .language, parentID: "aven-east"),
        .init("aven-pending", "Marsh spur", .unfinishedBranch, parentID: "aven"),
        .init("sola", "Sola", .isolate),
        .init("sola-inlet", "Inlet", .dialect, parentID: "sola"),
        .init("sola-shore", "Shore", .dialect, parentID: "sola")
    ]
    public static let optionalExtinctBranch = Node("aven-ash", "Ash branch", .extinctBranch, parentID: "aven-east")
    /// Shares of immediate parents. Ancestor and family edges carry no allocation.
    public static let shares: [String: Fraction] = [
        "luma-lake": .init(3, 20), "luma-lake-quay": .init(1, 1), "luma-meadow": .init(11, 20),
        "luma-meadow-bend": .init(1, 3), "luma-meadow-ford": .init(1, 3), "luma-meadow-plain": .init(1, 3),
        "luma-ridge": .init(3, 10), "luma-ridge-ford": .init(3, 5), "luma-ridge-pass": .init(2, 5),
        "sola-inlet": .init(1, 2), "sola-shore": .init(1, 2)
    ]
}
