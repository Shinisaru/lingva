/// Realizes trial weights and allocates exact speaker shares in a supplied population forest.
struct PopulationTrial {
    struct Allocation: Equatable {
        let shares: PopulationShares.Allocation
        /// The realized weight, or nil for a population root or fixed share.
        let weight: Int?
    }

    struct Node {
        let id: String
        let placement: Placement
    }

    enum Placement {
        case child(parentID: String, request: Request)
        case root
    }

    struct RankRequest: Equatable, Sendable {
        let bound: UInt64
        let id: String
    }

    enum Request {
        case automatic
        case fixed(SpeakerShares.Fraction)
        case languageClass(DialectTrial.Population)
        case weighted(Int)
    }

    private static let rankBound: UInt64 = 4

    /// Consults the rank provider once per automatic input, in authored order, after preflight.
    static func allocate(_ nodes: [Node], draw: (RankRequest) throws -> UInt64) throws -> [Allocation] {
        let provisional = nodes.map { node -> PopulationShares.Node in
            switch node.placement {
            case .root:
                return .init(id: node.id, placement: .root)
            case .child(let parent, let request):
                return .init(id: node.id, placement: .child(parentID: parent, request: request.provisional))
            }
        }
        let automatic = nodes.enumerated().compactMap { index, node -> (index: Int, parentID: String)? in
            switch node.placement {
            case .child(let parent, .automatic): (index, parent)
            default: nil
            }
        }
        var resolved = provisional
        if !automatic.isEmpty {
            try preflight(nodes)
            try automatic.forEach { index, parent in
                let node = nodes[index]
                let rank = try draw(.init(bound: rankBound, id: node.id))
                if rank >= rankBound {
                    throw GenerationError(
                        "drawOutOfBounds", category: .failure, operation: "allocatePopulationTrial",
                        ownerID: node.id, path: ["nodes", String(index), "weight"],
                        reason: "The injected draw returned \(rank) outside 0..<\(rankBound).",
                        action: "Correct the bounded draw provider and retry."
                    )
                }
                resolved[index] = .init(id: node.id, placement: .child(parentID: parent, request: .weighted(Int(rank) + 1)))
            }
        }

        return try zip(PopulationShares.allocate(resolved), resolved).map { shares, node in
            switch node.placement {
            case .child(_, .weighted(let weight)): Allocation(shares: shares, weight: weight)
            default: Allocation(shares: shares, weight: nil)
            }
        }
    }
}

private extension PopulationTrial {
    struct Child {
        let index: Int
        let request: Request
        let sibling: SpeakerShares.Sibling
    }

    struct Pending {
        let index: Int
        let rootShare: SpeakerShares.Fraction?
    }

    static func authoredError(_ error: GenerationError, id: String, index: Int, field: [String]) -> GenerationError {
        GenerationError(
            error.code, category: error.category, operation: error.operation, ownerID: id,
            path: ["nodes", String(index)] + field, reason: error.reason, action: error.action
        )
    }

    static func preflight(_ nodes: [Node]) throws {
        _ = try BranchMembership(nodes: nodes.map { .init(id: $0.id, parentID: $0.placement.parentID) })

        var childrenByParent: [String: [Child]] = [:]
        var pending: [Pending] = []
        nodes.enumerated().forEach { index, node in
            switch node.placement {
            case .root:
                pending.append(Pending(index: index, rootShare: .init(1, 1)))
            case .child(let parent, let request):
                let sibling = SpeakerShares.Sibling(id: node.id, request: request.provisional)
                childrenByParent[parent, default: []].append(Child(index: index, request: request, sibling: sibling))
            }
        }

        pending.reverse()
        while let parent = pending.popLast() {
            if let children = childrenByParent[nodes[parent.index].id] {
                let checked = try preflightChildren(children, under: parent, parentID: nodes[parent.index].id)
                pending.append(contentsOf: checked.reversed())
            }
        }
    }

    static func preflightChildren(_ children: [Child], under parent: Pending, parentID: String) throws -> [Pending] {
        let freeCount = children.count { child in
            switch child.request {
            case .fixed: false
            default: true
            }
        }
        let variableWeights = freeCount > 1 && children.contains { child in
            switch child.request {
            case .automatic: true
            default: false
            }
        }

        let local: [SpeakerShares.Allocation]?
        do {
            local = try SpeakerShares.allocate(children.map(\.sibling))
        } catch let error as GenerationError {
            if variableWeights && error.code == "speakerShareLimit" {
                // Placeholder weights may exceed precision even when the real draws produce exact shares.
                local = nil
            } else if let offset = error.path.dropFirst().first.flatMap(Int.init), children.indices.contains(offset) {
                let child = children[offset]
                throw authoredError(error, id: child.sibling.id, index: child.index, field: Array(error.path.dropFirst(2)))
            } else {
                throw authoredError(error, id: parentID, index: parent.index, field: [])
            }
        }

        return try children.enumerated().map { offset, child in
            let share: SpeakerShares.Fraction?
            let field: String
            switch child.sibling.request {
            case .fixed(let fixed): (share, field) = (fixed, "share")
            case .weighted: (share, field) = (variableWeights ? nil : local?[offset].share, "weight")
            }
            // Only multiply a path whose components are already independent of the draws.
            guard let parentShare = parent.rootShare, let share else {
                return Pending(index: child.index, rootShare: nil)
            }
            do {
                return Pending(index: child.index, rootShare: try SpeakerShares.product(parentShare, share))
            } catch let error as GenerationError {
                throw authoredError(error, id: child.sibling.id, index: child.index, field: [field])
            }
        }
    }
}

private extension PopulationTrial.Placement {
    var parentID: String? {
        switch self {
        case .child(let parentID, _): parentID
        case .root: nil
        }
    }
}

private extension PopulationTrial.Request {
    var provisional: SpeakerShares.Request {
        switch self {
        case .automatic: .weighted(1)
        case .fixed(let share): .fixed(share)
        case .languageClass(.small): .weighted(1)
        case .languageClass(.medium): .weighted(3)
        case .languageClass(.large): .weighted(9)
        case .weighted(let weight): .weighted(weight)
        }
    }
}
