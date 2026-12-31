/// Exact speaker shares for a supplied population forest.
struct PopulationShares {
    struct Allocation: Equatable {
        let id: String
        let populationRootID: String
        /// A population root has no parent share and owns one whole population.
        let shareOfParent: SpeakerShares.Fraction?
        let shareOfRoot: SpeakerShares.Fraction
    }

    struct Node {
        let id: String
        let placement: Placement
    }

    enum Placement {
        case child(parentID: String, request: SpeakerShares.Request)
        case root
    }

    static func allocate(_ nodes: [Node]) throws -> [Allocation] {
        // Validate the supplied population links with the generic forest rules.
        _ = try BranchMembership(nodes: nodes.map { .init(id: $0.id, parentID: $0.placement.parentID) })

        var childrenByParent: [String: [Child]] = [:]
        var pending: [IndexedAllocation] = []
        nodes.enumerated().forEach { index, node in
            switch node.placement {
            case .root:
                let root = Allocation(id: node.id, populationRootID: node.id, shareOfParent: nil, shareOfRoot: .init(1, 1))
                pending.append(IndexedAllocation(allocation: root, index: index))
            case .child(let parentID, let request):
                let child = Child(index: index, sibling: .init(id: node.id, request: request))
                childrenByParent[parentID, default: []].append(child)
            }
        }

        pending.reverse()
        var results = [Allocation?](repeating: nil, count: nodes.count)
        while let parent = pending.popLast() {
            results[parent.index] = parent.allocation
            if let group = childrenByParent[parent.allocation.id] {
                let children = try allocateChildren(group, under: parent)
                pending.append(contentsOf: children.reversed())
            }
        }
        return try results.enumerated().map { index, result in
            guard let result else {
                throw GenerationError(
                    "missingPopulationAllocation", category: .failure, operation: "allocatePopulationShares",
                    ownerID: nodes[index].id, path: ["nodes", String(index)],
                    reason: "A validated population node did not receive a share.",
                    action: "Report the supplied forest so the allocation can be corrected."
                )
            }
            return result
        }
    }
}

private extension PopulationShares {
    struct Child {
        let index: Int
        let sibling: SpeakerShares.Sibling
    }

    struct IndexedAllocation {
        let allocation: Allocation
        let index: Int
    }

    static func allocateChildren(_ group: [Child], under parent: IndexedAllocation) throws -> [IndexedAllocation] {
        let local: [SpeakerShares.Allocation]
        do {
            local = try SpeakerShares.allocate(group.map(\.sibling))
        } catch let error as GenerationError {
            if error.path.first == "siblings", let offset = error.path.dropFirst().first.flatMap(Int.init),
               group.indices.contains(offset) {
                let child = group[offset]
                throw authoredError(error, id: child.sibling.id, index: child.index, field: Array(error.path.dropFirst(2)))
            }
            // A group-wide error, such as incomplete fixed shares, belongs to its parent.
            throw authoredError(error, id: parent.allocation.id, index: parent.index, field: [])
        }

        return try zip(group, local).map { child, share in
            let rootShare: SpeakerShares.Fraction
            do {
                rootShare = try SpeakerShares.product(parent.allocation.shareOfRoot, share.share)
            } catch let error as GenerationError {
                throw authoredError(error, id: child.sibling.id, index: child.index, field: [child.shareField])
            }
            let allocation = Allocation(
                id: share.id, populationRootID: parent.allocation.populationRootID,
                shareOfParent: share.share, shareOfRoot: rootShare
            )
            return IndexedAllocation(allocation: allocation, index: child.index)
        }
    }

    static func authoredError(_ error: GenerationError, id: String, index: Int, field: [String]) -> GenerationError {
        GenerationError(
            error.code, category: error.category, operation: error.operation, ownerID: id,
            path: ["nodes", String(index)] + field, reason: error.reason, action: error.action
        )
    }
}

private extension PopulationShares.Child {
    var shareField: String {
        switch sibling.request {
        case .fixed: "share"
        case .weighted: "weight"
        }
    }
}

private extension PopulationShares.Placement {
    var parentID: String? {
        switch self {
        case .child(let id, _): id
        case .root: nil
        }
    }
}
