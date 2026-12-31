/// Birth coordinates for the lineage IDs accepted in a validated format 1 draft.
struct LineageHistory: Equatable, Sendable {
    struct Birth: Equatable, Sendable {
        let birthSlot: UInt64
        let occurrence: UInt64
        let sourceOrdinal: UInt64
    }

    /// Includes retired lineages, whose accepted coordinates remain reserved.
    let births: [LineageID: Birth]

    init(record: ProjectRecord) throws {
        if record.format != 1 {
            throw ProjectRecord.invalid(["format"], "Lineage history requires a format 1 draft.", code: "unsupportedFormat")
        }

        // Reviews are stored in preview order. A later preview can take effect first.
        let effects = record.reviews.enumerated().compactMap { index, review -> Effect? in
            guard let closure = review.closure, closure.status == .applied else { return nil }
            return Effect(closure: closure, index: index, review: review)
        }.sorted { $0.closure.revision < $1.closure.revision }

        var occurrences: [Slot: UInt64] = [:]
        var births: [LineageID: Birth] = [:]
        try effects.forEach { effect in
            guard let acceptingAll = effect.closure.acceptedAll else {
                throw ProjectRecord.invalid(
                    ["reviews", String(effect.index), "closure", "acceptedAll"],
                    "An applied review must record its acceptance mode."
                )
            }

            // Validated dependencies are the affected sources immediately before
            // this application. Use the same candidate as the actor for replacements
            // and partial acceptance, rather than counting proposal reservations.
            let before = effect.review.dependencies
            let after = try effect.review.current.candidate(
                in: before, acceptingAll: acceptingAll, projectID: record.projectID
            )
            try zip(before, after).forEach { dependency, source in
                let previousIDs = Set(dependency.snapshot.lineages.map(\.id))
                try source.lineages.forEach { lineage in
                    if !previousIDs.contains(lineage.id) {
                        let slot = Slot(birthSlot: lineage.slot, sourceOrdinal: source.creationOrdinal)
                        let occurrence = try ProjectCounters.increment(occurrences[slot, default: 0])
                        occurrences[slot] = occurrence
                        births[lineage.id] = Birth(
                            birthSlot: slot.birthSlot, occurrence: occurrence, sourceOrdinal: slot.sourceOrdinal
                        )
                    }
                }
            }
        }
        self.births = births
    }
}

private extension LineageHistory {
    struct Effect {
        let closure: ProjectReviewClosure
        let index: Int
        let review: ProjectReview
    }

    struct Slot: Hashable {
        let birthSlot: UInt64
        let sourceOrdinal: UInt64
    }
}
