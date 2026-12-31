/// A read-only view of supplied Step 2 placement evidence.
struct BranchRoles: Sendable {
    struct Evidence: Equatable, Sendable {
        let completeness: PlacementCompleteness
        let historicalStatus: HistoricalStatus
        let id: String
        let label: String
        let role: Role

        init(id: String, label: String, role: Role, completeness: PlacementCompleteness, historicalStatus: HistoricalStatus) {
            self.completeness = completeness
            self.historicalStatus = historicalStatus
            self.id = id
            self.label = label
            self.role = role
        }
    }

    /// The authored history of the node's speakers, independent of placement.
    enum HistoricalStatus: Equatable, Sendable {
        case extant
        case extinct
        case unresolved
    }

    /// The state of Step 2 placement, independent of language description or history.
    enum PlacementCompleteness: Equatable, Sendable {
        case complete
        case unfinished
        case unresolved
    }

    enum Role: Equatable, Sendable {
        case branch
        case familyAnchor
        /// A terminal language placement in the Step 2 forest.
        case languagePlacement
    }

    struct RootKind: Equatable, Sendable {
        let id: String
        let kind: LineageKind

        init(id: String, kind: LineageKind) {
            self.id = id
            self.kind = kind
        }
    }

    let forest: OrderedBranchForest
    /// All evidence in forest preorder.
    let ordered: [Evidence]
    /// Explicit language placements, including unfinished or extinct placements.
    let placements: [Evidence]
    /// Evidence explicitly marked unfinished, including unfinished placements.
    let unfinished: [Evidence]
    private let evidenceByID: [String: Evidence]
    private let rootKindsByID: [String: LineageKind]

    init(forest: OrderedBranchForest, rootKinds: [RootKind], evidence: [Evidence]) throws {
        let kinds = try Self.indexRootKinds(rootKinds, in: forest)
        let records = try Self.indexEvidence(evidence, in: forest)
        try Self.validateRoles(evidence, in: forest, kinds: kinds)

        let ordered = forest.depthFirst.compactMap { records[$0] }
        self.forest = forest
        self.ordered = ordered
        placements = ordered.filter { $0.role == .languagePlacement }
        unfinished = ordered.filter { $0.completeness == .unfinished }
        evidenceByID = records
        rootKindsByID = kinds
    }

    func evidence(for id: String) -> Evidence? {
        evidenceByID[id]
    }

    /// The supplied Step 1 kind of a root, or nil for any other ID.
    func rootKind(of id: String) -> LineageKind? {
        rootKindsByID[id]
    }
}

private extension BranchRoles {
    static func error(_ code: String, id: String, path: [String], reason: String, action: String) -> GenerationError {
        GenerationError(
            code, operation: "validateBranchRoles", ownerID: id, path: path, reason: reason, action: action
        )
    }

    static func indexEvidence(_ evidence: [Evidence], in forest: OrderedBranchForest) throws -> [String: Evidence] {
        let indexed = try evidence.enumerated().reduce(into: [String: Evidence](minimumCapacity: forest.depthFirst.count)) {
            indexed, item in
            let (index, record) = item
            let path = ["evidence", String(index), "id"]
            if !forest.contains(record.id) {
                throw error(
                    "unknownBranchRole", id: record.id, path: path,
                    reason: "There is no node with this ID in the supplied forest.",
                    action: "Use an existing node ID."
                )
            }
            if indexed.updateValue(record, forKey: record.id) != nil {
                throw error(
                    "duplicateBranchRole", id: record.id, path: path,
                    reason: "There is already a placement evidence record for this node.",
                    action: "Supply one evidence record per node."
                )
            }
        }
        if let missing = forest.depthFirst.first(where: { indexed[$0] == nil }) {
            throw error(
                "missingBranchRole", id: missing, path: ["evidence"],
                reason: "The supplied forest contains a node without placement evidence.",
                action: "Add the missing node's evidence record."
            )
        }
        return indexed
    }

    static func indexRootKinds(_ rootKinds: [RootKind], in forest: OrderedBranchForest) throws -> [String: LineageKind] {
        let indexed = try rootKinds.enumerated().reduce(into: [String: LineageKind](minimumCapacity: forest.roots.count)) {
            indexed, item in
            let (index, record) = item
            let path = ["rootKinds", String(index), "id"]
            if !forest.contains(record.id) {
                throw error(
                    "unknownRoleRoot", id: record.id, path: path,
                    reason: "There is no node with this ID in the supplied forest.",
                    action: "Use an existing root ID."
                )
            }
            if forest.parent(of: record.id) != nil {
                throw error(
                    "roleKindForNonRoot", id: record.id, path: path,
                    reason: "This node belongs below a Step 1 lineage root.",
                    action: "Supply Step 1 kinds on forest roots."
                )
            }
            if indexed.updateValue(record.kind, forKey: record.id) != nil {
                throw error(
                    "duplicateRoleRootKind", id: record.id, path: path,
                    reason: "There is already a Step 1 kind for this forest root.",
                    action: "Supply one Step 1 kind per root."
                )
            }
        }
        if let missing = forest.roots.first(where: { indexed[$0] == nil }) {
            throw error(
                "missingRoleRootKind", id: missing, path: ["rootKinds"],
                reason: "The supplied forest contains a root without a Step 1 kind.",
                action: "Supply the missing root's Step 1 kind."
            )
        }
        return indexed
    }

    static func validateRoles(_ evidence: [Evidence], in forest: OrderedBranchForest, kinds: [String: LineageKind]) throws {
        try evidence.enumerated().forEach { index, record in
            let path = ["evidence", String(index), "role"]
            if let kind = kinds[record.id] {
                let expected: Role = kind == .family ? .familyAnchor : .languagePlacement
                if record.role != expected {
                    throw error(
                        "branchRoleRootKindMismatch", id: record.id, path: path,
                        reason: "A family root anchors a family. An isolate root is a language placement.",
                        action: "Supply a role consistent with the root's Step 1 kind."
                    )
                }
            } else if record.role == .familyAnchor {
                throw error(
                    "nonRootFamilyAnchor", id: record.id, path: path,
                    reason: "A family anchor must be a Step 1 root.",
                    action: "Supply a role appropriate to a nonroot node."
                )
            }
            if record.role == .languagePlacement, forest.children(of: record.id)?.isEmpty == false {
                throw error(
                    "languagePlacementHasChildren", id: record.id, path: path,
                    reason: "A Step 2 language placement is terminal in this forest.",
                    action: "Resolve the supplied role and its Step 2 branch links."
                )
            }
        }
    }
}
