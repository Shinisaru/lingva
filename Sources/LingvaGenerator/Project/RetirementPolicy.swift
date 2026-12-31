/// Check live previews and replayed history against the same retention priorities.
/// This needs only the supplied counts, source and warnings, even with unavailable replay pins.
struct RetirementPolicy {
    private let permitted: Set<LineageID>

    init(counts: RootCounts, findings: [Finding], source: SourceSnapshot) {
        let warnings = Dictionary(grouping: findings.filter { $0.code == "editedLineageRemoval" }, by: \.ownerID)
        var remaining: [LineageKind: Int]
        switch counts {
        case .automatic:
            remaining = [.family: Int.max, .isolate: Int.max]
        case .exact(let families, let isolates):
            remaining = [.family: families, .isolate: isolates]
        }
        source.lineages.filter(\.isProtected).forEach { remaining[$0.kind, default: 0] -= 1 }
        let editable = source.lineages.enumerated().filter { !$0.element.isProtected }
        permitted = Set(editable.sorted { $0.element.slot < $1.element.slot }.compactMap { index, lineage in
            if lineage.origin != .authored && !lineage.hasManualEdits { return lineage.id }
            if remaining[lineage.kind, default: 0] > 0 {
                remaining[lineage.kind, default: 0] -= 1
                return nil
            }
            guard let matches = warnings[lineage.id.rawValue], matches.count == 1,
                  matches[0].severity == .warning, matches[0].path == ["lineages", String(index)] else { return nil }
            return lineage.id
        })
    }

    /// Match the original proposal only. Later decisions can keep a proposed retirement.
    static func surplusWarning(in findings: [Finding], for changes: [ReviewedChange]) -> Int? {
        var removals = Set(changes.compactMap { change -> String? in
            switch change {
            case .removal(let lineage) where lineage.hasManualEdits || lineage.origin == .authored:
                lineage.id.rawValue
            default:
                nil
            }
        })
        return findings.firstIndex {
            $0.code == "editedLineageRemoval" && removals.remove($0.ownerID) == nil
        }
    }

    func permits(_ lineage: Lineage) -> Bool {
        permitted.contains(lineage.id)
    }
}
