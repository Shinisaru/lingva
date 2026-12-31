@main
struct Trial {
    private static let geographies: [DialectTrial.Geography] = [.compact, .continuous, .mountainous, .archipelago, .dispersed]
    private static let populations: [DialectTrial.Population] = [.small, .medium, .large]

    static func main() throws {
        let bindings: [SubdivisionDrawStream.Scope] = [
            .init(authoredSlots: [], coordinate: 1, id: "fixed", variant: 0),
            .init(authoredSlots: [], coordinate: 2, id: "automatic", variant: 0),
            .init(authoredSlots: [], coordinate: 3, id: "overlap-small", variant: 0),
            .init(authoredSlots: [], coordinate: 4, id: "overlap-large", variant: 0)
        ]
        print("seed\tcase\tpopulation\tgeography\tunits\tterminals\tslots\trequests")
        try (UInt64(0)...4095).forEach { seed in
            let stream = try SubdivisionDrawStream(seed: seed, scopes: bindings)
            try populations.forEach { population in
                try geographies.forEach { geography in
                    try emit(seed, "fixed", population, geography, stream)
                }
            }
            try emit(seed, "automatic", nil, nil, stream)
            try emit(seed, "overlap-small", .small, .mountainous, stream)
            try emit(seed, "overlap-large", .large, .compact, stream)
        }
    }

    private static func choice(_ value: SubdivisionProfileTrial.Choice) -> String {
        switch value {
        case .populationClass: "population"
        case .geography: "geography"
        case .subdivision(.extraUnit(let index)): "opportunity\(index)"
        case .subdivision(.splitUnit(let value)): "split-\(slot(value))"
        }
    }

    private static func emit(
        _ seed: UInt64, _ id: String, _ population: DialectTrial.Population?, _ geography: DialectTrial.Geography?,
        _ stream: SubdivisionDrawStream
    ) throws {
        let scope = SubdivisionProfileTrial.Scope(
            id: id, population: population, geography: geography, layout: .automatic, capacity: 6
        )
        var draws: [(SubdivisionProfileTrial.RankRequest, UInt64)] = []
        let result = try SubdivisionProfileTrial.plan([scope]) { request in
            let rank = try stream.draw(request)
            draws.append((request, rank))
            return rank
        }
        guard let row = result.first, result.count == 1, row.scopeID == id, row.requests == draws.map(\.0),
              row.requests.allSatisfy({ $0.scopeID == id }) else {
            throw InconsistentTrialRequests()
        }
        let slots = row.plan.units.map { "\(slot($0.slot))=\($0.terminalCount)" }.joined(separator: ",")
        let requests = draws.map { "\(choice($0.0.choice)):\($0.0.bound):\($0.1)" }.joined(separator: ",")
        print([
            String(seed), id, row.population.rawValue, row.geography.rawValue, String(row.plan.units.count),
            String(row.plan.terminalVarietyCount), slots, requests
        ].joined(separator: "\t"))
    }

    private static func slot(_ value: DialectSubdivision.Slot) -> String {
        switch value {
        case .initial: "initial"
        case .extra(let index): "extra\(index)"
        case .authored(let id): "authored-\(id)"
        }
    }
}

private struct InconsistentTrialRequests: Error {}
