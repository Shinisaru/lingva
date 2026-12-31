/// Read-only evidence for retiring a fixed list of Step 1 lineage IDs.
struct LineageRetirementReads: Equatable, Sendable {
    struct Entry: Equatable, Sendable {
        let isAccepted: Bool
        let lineageID: LineageID
        let protections: [Protection]
        let references: [Reference]
        /// Nil means there is no Step 2 tree. A root-only tree is present.
        let tree: Tree?
    }

    struct Node: Equatable, Sendable {
        let childIDs: [String]
        let evidence: BranchRoles.Evidence
        let parentID: String?
    }

    /// An explicitly supplied value. An omitted record is distinct from false.
    struct Protection: Equatable, Sendable {
        let isProtected: Bool
        let taxonID: String
    }

    /// A caller-supplied reference key and the taxon it affects. The caller
    /// supplies the owning lineage even for a reference to a missing taxon.
    /// The opaque key is compared by its UTF-8 bytes.
    struct Reference: Hashable, Sendable {
        let lineageID: LineageID
        let referenceID: String
        let taxonID: String
    }

    /// Supply the complete accepted ID set, Step 2 role view and protection and
    /// reference records for the state being checked. Omissions in these inputs
    /// become absences in the read. Reference keys must include any version or
    /// other distinction the caller needs to compare.
    struct Snapshot: Sendable {
        fileprivate let accepted: [String: LineageID]
        fileprivate let protections: [LineageID: [Protection]]
        fileprivate let references: [LineageID: [Reference]]
        fileprivate let roles: BranchRoles

        init(
            lineageIDs: [LineageID], roles: BranchRoles, protections: [Protection], references: [Reference]
        ) throws {
            let accepted = try Self.indexLineages(lineageIDs, in: roles.forest)
            self.accepted = accepted
            self.protections = try Self.indexProtections(protections, accepted: accepted, forest: roles.forest)
            self.references = try Self.indexReferences(references, accepted: accepted, forest: roles.forest)
            self.roles = roles
        }
    }

    struct Tree: Equatable, Sendable {
        let kind: LineageKind
        /// The root and all descendants in authored preorder.
        let nodes: [Node]
    }

    /// Entries follow the order of the requested IDs.
    let entries: [Entry]

    init(lineageIDs: [LineageID], snapshot: Snapshot) throws {
        if lineageIDs.isEmpty {
            throw Self.error("emptyRetirementSelection", path: ["lineageIDs"],
                             reason: "There is no lineage to inspect.", action: "Supply at least one lineage ID.")
        }
        var seen = Set<LineageID>()
        entries = try lineageIDs.enumerated().map { index, id in
            if !seen.insert(id).inserted {
                throw Self.error("duplicateRetirementSelection", owner: id.rawValue, path: ["lineageIDs", String(index)],
                                 reason: "This lineage was already requested.", action: "Request each ID only once.")
            }
            return Self.read(id, in: snapshot)
        }
    }

    private init(entries: [Entry]) {
        self.entries = entries
    }

    /// Recheck the same IDs, including those absent from either snapshot.
    /// This compares endpoints. Intervening edits that were undone need an event
    /// or version record. Step 1 metadata beyond accepted identity, generation
    /// settings and any omitted references need separate reads when used.
    func rechecked(in snapshot: Snapshot) -> Self {
        Self(entries: entries.map { Self.read($0.lineageID, in: snapshot) })
    }
}

extension LineageRetirementReads.Reference {
    static func == (left: Self, right: Self) -> Bool {
        left.lineageID == right.lineageID && left.taxonID == right.taxonID
            && left.referenceID.utf8.elementsEqual(right.referenceID.utf8)
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(lineageID)
        hasher.combine(taxonID)
        hasher.combine(referenceID.utf8.count)
        referenceID.utf8.forEach { hasher.combine($0) }
    }
}

private extension LineageRetirementReads {
    static func error(
        _ code: String, owner: String? = nil, path: [String], reason: String, action: String
    ) -> GenerationError {
        GenerationError(code, operation: "readLineageRetirement", ownerID: owner, path: path,
                        reason: reason, action: action)
    }

    static func read(_ id: LineageID, in snapshot: Snapshot) -> Entry {
        let key = id.rawValue
        let tree = snapshot.roles.rootKind(of: key).map { kind in
            let forest = snapshot.roles.forest
            // A checked root kind implies forest membership and complete role coverage.
            let nodes = ([key] + forest.descendants(of: key)!).map { node in
                Node(childIDs: forest.children(of: node)!, evidence: snapshot.roles.evidence(for: node)!,
                     parentID: forest.parent(of: node))
            }
            return Tree(kind: kind, nodes: nodes)
        }
        return Entry(isAccepted: snapshot.accepted[key] != nil, lineageID: id,
                     protections: snapshot.protections[id] ?? [], references: snapshot.references[id] ?? [], tree: tree)
    }
}

private extension LineageRetirementReads.Snapshot {
    static func indexLineages(_ ids: [LineageID], in forest: OrderedBranchForest) throws -> [String: LineageID] {
        let accepted = try ids.enumerated().reduce(into: [String: LineageID](minimumCapacity: ids.count)) { result, item in
            let key = item.element.rawValue
            let path = ["lineageIDs", String(item.offset)]
            if result.updateValue(item.element, forKey: key) != nil {
                throw LineageRetirementReads.error(
                    "duplicateAcceptedLineage", owner: key, path: path,
                    reason: "This accepted lineage was already supplied.", action: "Supply each accepted ID once."
                )
            }
            if forest.parent(of: key) != nil {
                throw LineageRetirementReads.error(
                    "acceptedLineageIsBranch", owner: key, path: path,
                    reason: "The accepted lineage ID is used by a nonroot forest node.",
                    action: "Use the accepted lineage ID only for its Step 2 root."
                )
            }
        }
        try forest.roots.enumerated().forEach { index, key in
            if accepted[key] == nil {
                throw LineageRetirementReads.error(
                    "unacceptedRetirementRoot", owner: key, path: ["roots", String(index)],
                    reason: "The Step 2 root has no accepted Step 1 lineage.",
                    action: "Supply its accepted lineage or correct the Step 2 forest."
                )
            }
        }
        return accepted
    }

    static func indexProtections(
        _ records: [LineageRetirementReads.Protection], accepted: [String: LineageID], forest: OrderedBranchForest
    ) throws -> [LineageID: [LineageRetirementReads.Protection]] {
        var seen = Set<String>()
        let grouped: [LineageID: [LineageRetirementReads.Protection]] = try records.enumerated().reduce(into: [:]) { result, item in
            let record = item.element
            let taxon = record.taxonID
            let path = ["protections", String(item.offset), "taxonID"]
            let lineage = owner(of: taxon, accepted: accepted, forest: forest)
            guard let lineage else {
                throw LineageRetirementReads.error(
                    "unknownRetirementProtectionTaxon", owner: taxon, path: path,
                    reason: "Protection refers to a taxon absent from Step 1 and Step 2.",
                    action: "Supply an existing lineage or branch ID for protection."
                )
            }
            if !seen.insert(taxon).inserted {
                throw LineageRetirementReads.error(
                    "duplicateRetirementProtection", owner: taxon, path: path,
                    reason: "This taxon already has a protection value.", action: "Supply one value per taxon."
                )
            }
            result[lineage, default: []].append(record)
        }
        return grouped.mapValues { $0.sorted { $0.taxonID < $1.taxonID } }
    }

    static func indexReferences(
        _ records: [LineageRetirementReads.Reference], accepted: [String: LineageID], forest: OrderedBranchForest
    ) throws -> [LineageID: [LineageRetirementReads.Reference]] {
        var unresolvedOwners = [String: LineageID]()
        var seen = Set<LineageRetirementReads.Reference>()
        let grouped: [LineageID: [LineageRetirementReads.Reference]] = try records.enumerated().reduce(into: [:]) { result, item in
            let record = item.element
            let taxon = record.taxonID
            let path = ["references", String(item.offset)]
            if taxon.isEmpty || record.referenceID.isEmpty {
                throw LineageRetirementReads.error(
                    "emptyRetirementReferenceField", owner: record.lineageID.rawValue,
                    path: path + [taxon.isEmpty ? "taxonID" : "referenceID"],
                    reason: "The reference needs a taxon and an opaque key.", action: "Supply both identifiers."
                )
            }
            let knownOwner = owner(of: taxon, accepted: accepted, forest: forest)
            if let expected = knownOwner ?? unresolvedOwners[taxon], expected != record.lineageID {
                throw LineageRetirementReads.error(
                    "retirementReferenceOwnerMismatch", owner: taxon, path: path + ["lineageID"],
                    reason: "The endpoint belongs to lineage \(expected.rawValue).",
                    action: "Use the lineage that owns this endpoint consistently."
                )
            }
            if knownOwner == nil { unresolvedOwners[taxon] = record.lineageID }
            if !seen.insert(record).inserted {
                throw LineageRetirementReads.error(
                    "duplicateRetirementReference", owner: taxon, path: path + ["referenceID"],
                    reason: "This reference key is already recorded for the taxon.", action: "Supply each endpoint once per key."
                )
            }
            result[record.lineageID, default: []].append(record)
        }
        return grouped.mapValues { values in
            values.sorted { left, right in
                if left.taxonID != right.taxonID { return left.taxonID < right.taxonID }
                return left.referenceID.utf8.lexicographicallyPrecedes(right.referenceID.utf8)
            }
        }
    }

    static func owner(of taxon: String, accepted: [String: LineageID], forest: OrderedBranchForest) -> LineageID? {
        accepted[taxon] ?? forest.root(of: taxon).flatMap { accepted[$0] }
    }
}
