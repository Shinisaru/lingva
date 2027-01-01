/// Resolves references in supplied contact evidence against caller-supplied catalogues.
struct ContactReferences<Strength: Sendable, Domain: Sendable>: Sendable {
    struct Anchor: Equatable, Sendable {
        let order: RelativeOrder
        let splitID: String
    }

    enum Evidence: Sendable {
        case supplied([ResolvedOpportunity])
        case unprovided
    }

    struct Opportunity: Sendable {
        let anchors: [Anchor]
        let domains: [Domain]
        let donorStageID: String
        let id: String
        let recipientStageID: String
        let strength: Strength
    }

    enum RelativeOrder: Equatable, Sendable {
        case after, before
    }

    struct ResolvedOpportunity: Sendable {
        let donor: Stage
        let opportunity: Opportunity
        let recipient: Stage
        /// Declared split IDs in the order of the authored anchors.
        let splitIDs: [String]
    }

    struct Stage: Equatable, Sendable {
        let id: String
        let varietyID: String
    }

    enum Supplied: Sendable {
        case supplied([Opportunity])
        case unprovided
    }

    let evidence: Evidence

    init(eligibleVarietyIDs: [String], stages: [Stage], splitIDs: [String], contacts: Supplied) throws {
        let varieties = try Self.indexIDs(eligibleVarietyIDs, field: "eligibleVarietyIDs")
        let splits = try Self.indexIDs(splitIDs, field: "splitIDs")
        let declaredStages = try Self.indexStages(stages, varieties: varieties)
        switch contacts {
        case .unprovided:
            evidence = .unprovided
        case .supplied(let rows):
            var seen = Set<String>()
            evidence = try .supplied(rows.enumerated().map { index, row in
                let path = ["contacts", String(index)]
                try Self.checkID(row.id, owner: row.id, path: path + ["id"])
                if !seen.insert(row.id).inserted {
                    throw Self.error("duplicateContactID", owner: row.id, path: path + ["id"], reason: "This opportunity already has a declaration.")
                }
                return try Self.resolve(row, stages: declaredStages, splits: splits, at: path)
            })
        }
    }
}

private extension ContactReferences {
    static func checkID(_ id: String, owner: String, path: [String]) throws {
        if id.allSatisfy(\.isWhitespace) {
            throw error("invalidContactReferenceID", owner: owner, path: path, reason: "Supply a nonblank ID.")
        }
    }

    static func error(_ code: String, owner: String, path: [String], reason: String) -> GenerationError {
        GenerationError(
            code, operation: "resolveContactReferences", ownerID: owner, path: path, reason: reason,
            action: "Correct the indicated declaration or reference."
        )
    }

    static func indexIDs(_ ids: [String], field: String) throws -> [String: String] {
        try ids.enumerated().reduce(into: [:]) { index, row in
            let path = [field, String(row.offset)]
            try checkID(row.element, owner: row.element, path: path)
            if index.updateValue(row.element, forKey: row.element) != nil {
                throw error("duplicateContactCatalogueID", owner: row.element, path: path, reason: "This ID already appears in the supplied catalogue.")
            }
        }
    }

    static func indexStages(_ stages: [Stage], varieties: [String: String]) throws -> [String: Stage] {
        try stages.enumerated().reduce(into: [:]) { index, row in
            let stage = row.element
            let path = ["stages", String(row.offset)]
            try checkID(stage.id, owner: stage.id, path: path + ["id"])
            if index[stage.id] != nil {
                throw error("duplicateContactStageID", owner: stage.id, path: path + ["id"], reason: "This stage already has a declaration.")
            }
            try checkID(stage.varietyID, owner: stage.id, path: path + ["varietyID"])
            if varieties[stage.varietyID] == nil {
                throw error(
                    "unknownContactVarietyID", owner: stage.id, path: path + ["varietyID"],
                    reason: "The variety ID is absent from the supplied eligible catalogue."
                )
            }
            index[stage.id] = stage
        }
    }

    static func resolve(
        _ row: Opportunity, stages: [String: Stage], splits: [String: String], at path: [String]
    ) throws -> ResolvedOpportunity {
        let donor = try resolveStage(row.donorStageID, owner: row.id, stages: stages, path: path + ["donorStageID"])
        let recipientPath = path + ["recipientStageID"]
        let recipient = try resolveStage(row.recipientStageID, owner: row.id, stages: stages, path: recipientPath)
        if donor.id == recipient.id {
            throw error("sameContactStage", owner: row.id, path: recipientPath, reason: "A directed opportunity needs two distinct stages.")
        }
        let splitIDs = try row.anchors.enumerated().map { index, anchor in
            let splitPath = path + ["anchors", String(index), "splitID"]
            try checkID(anchor.splitID, owner: row.id, path: splitPath)
            guard let declared = splits[anchor.splitID] else {
                throw error("unknownContactSplitID", owner: row.id, path: splitPath, reason: "The split ID is absent from the supplied catalogue.")
            }
            return declared
        }
        return ResolvedOpportunity(donor: donor, opportunity: row, recipient: recipient, splitIDs: splitIDs)
    }

    static func resolveStage(_ id: String, owner: String, stages: [String: Stage], path: [String]) throws -> Stage {
        try checkID(id, owner: owner, path: path)
        guard let stage = stages[id] else {
            throw error("unknownContactStageID", owner: owner, path: path, reason: "The stage ID is absent from the supplied stage declarations.")
        }
        return stage
    }
}
