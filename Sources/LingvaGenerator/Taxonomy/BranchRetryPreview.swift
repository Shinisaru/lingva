/// An automatic retry preview for a stable taxon ID in one current forest.
struct BranchRetryPreview: Equatable, Sendable {
    /// An unbound subtree attached directly to a prior node in the selected scope.
    struct Attachment: Equatable, Sendable {
        let descendantIDs: [String]
        let id: String
        let parentID: String
    }

    /// Attachment roots and their descendants follow the forest's depth-first order.
    let attachments: [Attachment]
    let differences: [BranchComparison.Difference]
    let lineageKind: LineageKind
    let rootID: String
    let scope: BranchComparison.Path
    let selectedID: String
    let trial: ScopedBranchTrial

    static func make(
        selectedID: String, in forest: BranchMembership, bindings: [BranchRouteBindings.Binding],
        lineageKinds: [String: LineageKind], previousShapes: [String: BranchTrial.Shape],
        splitRate: BranchTrial.SplitRate = .oneQuarter, draw: (BranchTrial.Request) throws -> UInt64
    ) throws -> Self {
        let index = try BranchRouteBindings(membership: forest, bindings: bindings)
        let selected = try resolve(selectedID, in: forest, bindings: index)
        let rootID = selected.rootID
        guard let kind = lineageKinds[rootID] else {
            throw error("missingRetryLineageKind", owner: rootID, path: ["lineageKinds", rootID],
                        reason: "The selected root has no supplied lineage kind.")
        }
        let previous = try previousShape(previousShapes[rootID], for: kind, rootID: rootID)
        // Comparing the prior with itself checks every binding under this root before any draw.
        _ = try BranchComparison.compare(
            previous: previous, proposed: previous, rootID: rootID, scope: selected.path, bindings: index
        )
        let trial = try ScopedBranchTrial.run(in: previous, at: selected.path, splitRate: splitRate, draw: draw)
        let differences = try BranchComparison.compare(
            previous: previous, proposed: trial.shape, rootID: rootID, scope: selected.path, bindings: index
        )
        return Self(
            attachments: attachments(under: selectedID, differences: differences, in: forest, bindings: index),
            differences: differences, lineageKind: kind, rootID: rootID, scope: selected.path, selectedID: selectedID, trial: trial
        )
    }

    var activeRequests: [BranchTrial.Request] { trial.activeRequests }
}

private extension BranchRetryPreview {
    static func attachments(
        under selectedID: String, differences: [BranchComparison.Difference],
        in forest: BranchMembership, bindings: BranchRouteBindings
    ) -> [Attachment] {
        // Observe attachment edges for all prior in-scope nodes. The structural report lets the caller
        // decide later which edges need attention, including those on an unchanged sampled role.
        var parents = Set(differences.compactMap(\.previousID))
        parents.insert(selectedID)
        return (forest.descendants(of: selectedID) ?? []).compactMap { id in
            guard let parent = forest.parent(of: id), parents.contains(parent), bindings.status(of: id) == .unbound else {
                return nil
            }
            return Attachment(descendantIDs: forest.descendants(of: id) ?? [], id: id, parentID: parent)
        }
    }

    static func error(
        _ code: String, category: GenerationError.Category = .input, owner: String, path: [String], reason: String
    ) -> GenerationError {
        GenerationError(
            code, category: category, operation: "previewBranchRetry", ownerID: owner, path: path,
            reason: reason, action: "Use a current lineage root or bound branch and its matching automatic snapshot."
        )
    }

    static func previousShape(_ supplied: BranchTrial.Shape?, for kind: LineageKind, rootID: String) throws -> BranchTrial.Shape {
        switch (kind, supplied) {
        case (.isolate, nil), (.isolate, .some(.terminal)): return .terminal
        case (.family, nil):
            throw error("unplannedRetryFamily", category: .prerequisite, owner: rootID, path: ["previousShapes", rootID],
                        reason: "The family has no prior automatic plan to retry.")
        case (.family, .some(.terminal)), (.isolate, .some(.split)):
            throw error("retryShapeKindMismatch", owner: rootID, path: ["previousShapes", rootID],
                        reason: "The previous shape's root role disagrees with the supplied lineage kind.")
        case (.family, .some(let shape)): return shape
        }
    }

    static func resolve(
        _ selectedID: String, in forest: BranchMembership, bindings: BranchRouteBindings
    ) throws -> BranchRouteBindings.Route {
        switch bindings.status(of: selectedID) {
        case .bound(let route): return route
        case .unbound:
            if forest.parent(of: selectedID) != nil {
                throw error("unboundRetryTaxon", owner: selectedID, path: ["selectedID"],
                            reason: "The selected nonroot taxon has no live automatic binding.")
            }
            return .init(path: [], rootID: selectedID)
        case .unknown:
            throw error("unknownRetryTaxon", owner: selectedID, path: ["selectedID"],
                        reason: "The selected taxon is absent from the current forest.")
        }
    }
}
