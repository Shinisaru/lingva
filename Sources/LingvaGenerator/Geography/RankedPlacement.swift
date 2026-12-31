/// Orders caller-supplied locality blocks and explains the resulting immediate geographic pairs.
struct RankedPlacement: Sendable {
    enum Ordering {
        case exact
        case ranked((String) throws -> UInt64)
    }

    struct PairExplanation: Equatable, Sendable {
        let first: String
        let reasons: Set<Reason>
        let second: String
    }

    enum Reason: Hashable, Sendable {
        case consecutive
        case explicitlyIncluded
    }

    let pairs: [PairExplanation]
    let placement: LocalityPlacement

    /// Validates all authored input first. Ranking requests each placed ID once in authored order.
    init(
        eligibleIDs: Set<String>, blocks: [[String]], ordering: Ordering,
        inclusions: [LocalityPlacement.Pair] = [], exclusions: [LocalityPlacement.Pair] = []
    ) throws {
        let authored = try LocalityPlacement(
            eligibleIDs: eligibleIDs, blocks: blocks, inclusions: inclusions, exclusions: exclusions
        )
        let resolved: LocalityPlacement
        switch ordering {
        case .exact:
            resolved = authored
        case .ranked(let rank):
            let ordered: [[String]] = try blocks.map { ids in
                let ranked: [(id: String, rank: UInt64)] = try ids.map { id in (id, try rank(id)) }
                let sorted = ranked.sorted { first, second in
                    if first.rank == second.rank { return first.id < second.id }
                    return first.rank < second.rank
                }
                return sorted.map(\.id)
            }
            resolved = try LocalityPlacement(
                eligibleIDs: eligibleIDs, blocks: ordered, inclusions: inclusions, exclusions: exclusions
            )
        }

        let inclusionsByID = Set(inclusions.map { PairID($0) })
        pairs = resolved.pairs.map { pair in
            var reasons = Set<Reason>()
            if Self.areConsecutive(pair, in: resolved) {
                reasons.insert(.consecutive)
            }
            if inclusionsByID.contains(PairID(pair)) {
                reasons.insert(.explicitlyIncluded)
            }
            return PairExplanation(first: pair.first, reasons: reasons, second: pair.second)
        }
        placement = resolved
    }
}

private extension RankedPlacement {
    struct PairID: Hashable {
        let first: String
        let second: String

        init(_ pair: LocalityPlacement.Pair) {
            first = min(pair.first, pair.second)
            second = max(pair.first, pair.second)
        }
    }

    static func areConsecutive(_ pair: LocalityPlacement.Pair, in placement: LocalityPlacement) -> Bool {
        switch (placement.status(of: pair.first), placement.status(of: pair.second)) {
        case (.some(.placed(let firstBlock, let firstOffset)), .some(.placed(let secondBlock, let secondOffset))):
            return firstBlock == secondBlock && abs(firstOffset - secondOffset) == 1
        default:
            return false
        }
    }
}
