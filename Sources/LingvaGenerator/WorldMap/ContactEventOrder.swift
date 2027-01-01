/// Checks the structural order of supplied opportunities and splits.
struct ContactEventOrder<Strength: Sendable, Domain: Sendable>: Sendable {
    enum Constraint: Equatable, Sendable {
        case after(EventID, EventID)
        case before(EventID, EventID)
    }

    enum EventID: Equatable, Hashable, Sendable {
        case opportunity(String)
        case split(String)
    }

    typealias References = ContactReferences<Strength, Domain>

    let evidence: References.Evidence
    let inspectionOrder: [EventID]

    private let order: RelativeEventOrder

    /// Resolves all contact references first, then checks row-order anchors before additional orders.
    init(
        eligibleVarietyIDs: [String], stages: [References.Stage], splitIDs: [String],
        contacts: References.Supplied, orders: [Constraint] = []
    ) throws {
        let checked = try References(
            eligibleVarietyIDs: eligibleVarietyIDs, stages: stages, splitIDs: splitIDs, contacts: contacts
        )
        let rows: [References.ResolvedOpportunity]
        switch checked.evidence {
        case .unprovided: rows = []
        case .supplied(let supplied): rows = supplied
        }
        let events = splitIDs.map(EventID.split) + rows.map { .opportunity($0.opportunity.id) }
        let byKey = Dictionary(uniqueKeysWithValues: events.map { (Self.key($0), $0) })
        let constraints = Self.authoredAnchors(rows) + orders.enumerated().map {
            Authored(constraint: Self.translate($0.element), origin: .order($0.offset))
        }
        let order: RelativeEventOrder
        do {
            order = try RelativeEventOrder(eventIDs: events.map(Self.key), constraints: constraints.map(\.constraint))
        } catch let error as GenerationError {
            throw Self.remap(error, authored: constraints)
        }
        self.order = order
        evidence = checked.evidence
        // Every inspection key is one of the checked input event declarations.
        inspectionOrder = order.inspectionOrder.map { byKey[$0]! }
    }

    func relation(_ first: EventID, to second: EventID) -> RelativeEventOrder.Relation {
        order.relation(Self.key(first), to: Self.key(second))
    }
}

private extension ContactEventOrder {
    struct Authored {
        let constraint: RelativeEventOrder.Constraint
        let origin: Origin
    }

    enum Origin {
        case anchor(opportunityID: String, row: Int, anchor: Int)
        case order(Int)
    }

    static func authoredAnchors(_ rows: [References.ResolvedOpportunity]) -> [Authored] {
        rows.enumerated().flatMap { rowIndex, row in
            let id = row.opportunity.id
            let event = key(.opportunity(id))
            return zip(row.opportunity.anchors, row.splitIDs).enumerated().map { index, pair in
                let split = key(.split(pair.1))
                let constraint: RelativeEventOrder.Constraint = pair.0.order == .before ? .before(event, split) : .after(event, split)
                return Authored(constraint: constraint, origin: .anchor(opportunityID: id, row: rowIndex, anchor: index))
            }
        }
    }

    // Prefix each complete ID so the namespaces stay disjoint and witnesses identify both kinds.
    static func key(_ event: EventID) -> String {
        switch event {
        case .opportunity(let id): "opportunity:" + id
        case .split(let id): "split:" + id
        }
    }

    static func remap(_ error: GenerationError, authored: [Authored]) -> GenerationError {
        guard error.path.first == "orders", let text = error.path.dropFirst().first, let index = Int(text),
              authored.indices.contains(index) else { return error }
        let path: [String]
        let ownerID: String?
        switch authored[index].origin {
        case .anchor(let id, let row, let anchor):
            path = ["contacts", String(row), "anchors", String(anchor)]
            ownerID = id
        case .order(let original):
            path = ["orders", String(original)] + error.path.dropFirst(2)
            ownerID = error.ownerID.map { key in
                String(decoding: key.utf8.drop(while: { $0 != 0x3A }).dropFirst(), as: UTF8.self)
            }
        }
        return GenerationError(
            error.code, category: error.category, operation: "validateContactEventOrder", ownerID: ownerID,
            path: path, reason: error.reason, action: error.action
        )
    }

    static func translate(_ constraint: Constraint) -> RelativeEventOrder.Constraint {
        switch constraint {
        case .after(let event, let anchor): .after(key(event), key(anchor))
        case .before(let event, let anchor): .before(key(event), key(anchor))
        }
    }
}
