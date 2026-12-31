import Foundation

/// Internal adapter for exercising approval and file handling before a real migration exists.
struct ProjectUpgradeAdapter: Sendable {
    let sourcePins: VersionPins
    let targetPins: VersionPins
}

struct ProjectUpgradeToken: Equatable, Sendable {
    let id: UUID
}

struct ProjectUpgradePreview: Sendable {
    let report: Report
    let revision: UInt64
    let token: ProjectUpgradeToken
}

extension GenerationProject {
    func applyUpgrade(_ token: ProjectUpgradeToken, to archive: URL) async throws -> Report {
        await acquireSave()
        defer { releaseSave() }
        try Task.checkCancellation()
        let preview = try upgrade(for: token)
        let destination = archive.standardizedFileURL
        if archives[destination] != nil {
            throw GenerationError(
                "upgradeDestination", category: .conflict, operation: "upgrade", path: ["archive"],
                reason: "An upgrade copy needs a new destination.", action: "Choose an unused path."
            )
        }

        var copy = record
        let revision = try copy.advance()
        let upgradeRecord = ProjectUpgradeRecord(
            after: availablePins, before: copy.pins, findings: preview.report.findings, revision: revision
        )
        copy.upgrades.append(upgradeRecord)
        copy.pins = availablePins
        copy.invalidateReviews(of: Set(copy.sources.map(\.snapshot.id)), at: revision, upgrade: upgradeRecord)
        let payload = try copy.encode()
        // The archive service verifies the staged file by reopening it before commit.
        guard try ProjectRecord.decode(payload) == copy else {
            throw ProjectRecord.invalid(["upgrade"], "The copied record changed in a codec round trip.")
        }
        let prepared = try await storage.prepare(destination, payload, nil)
        var committed = false
        defer { if !committed { prepared.cancel() } }
        try Task.checkCancellation()
        _ = try upgrade(for: token)
        _ = try prepared.commit()
        committed = true
        pendingUpgrade = nil
        return preview.report
    }

    func discardUpgrade(_ token: ProjectUpgradeToken) throws {
        _ = try upgrade(for: token)
        pendingUpgrade = nil
    }

    func previewUpgrade(using adapter: ProjectUpgradeAdapter) throws -> ProjectUpgradePreview {
        guard adapter.sourcePins == record.pins, adapter.targetPins == availablePins,
            adapter.sourcePins.format == 1, adapter.targetPins.format == 1,
            !unavailablePins().isEmpty else {
            throw GenerationError(
                "unavailableUpgrade", category: .prerequisite, operation: "upgrade", path: ["pins"],
                reason: "There is no matching upgrade for this pin set.", action: "Use a compatible generator."
            )
        }
        let step = try GenerationStep(path: "1")
        let affected = record.sources.filter { !$0.snapshot.lineages.isEmpty }.map { entry in
            Finding(
                code: "reviewAfterUpgrade", ownerID: entry.snapshot.id.rawValue, path: ["lineages"],
                reason: "The source retains results from the earlier pin set. Review them before replacing them.",
                severity: .warning, step: step
            )
        }
        let preview = ProjectUpgradePreview(
            report: Report(affectedTargets: [], findings: unavailablePins() + affected),
            revision: record.revision, token: ProjectUpgradeToken(id: UUID())
        )
        pendingUpgrade = preview
        return preview
    }

    func replayReport() -> Report {
        Report(affectedTargets: [], findings: unavailablePins() + record.upgrades.flatMap {
            $0.findings.filter { $0.code == "reviewAfterUpgrade" }
        })
    }

    private func unavailablePins() -> [Finding] {
        let stored = record.pins
        let available = availablePins
        // Step 1 is the only generation operation supported by format 1.
        guard let step = try? GenerationStep(path: "1") else { return [] }
        var entries: [(path: [String], value: String)] = []
        if stored.engine != available.engine { entries.append((["engine"], stored.engine)) }
        if stored.seedEncoding != available.seedEncoding { entries.append((["seedEncoding"], stored.seedEncoding)) }
        if stored.format != available.format { entries.append((["format"], String(stored.format))) }
        let dictionaries = [
            ("algorithms", stored.algorithms, available.algorithms),
            ("profiles", stored.profiles, available.profiles),
            ("dataDigests", stored.dataDigests, available.dataDigests)
        ]
        dictionaries.forEach { field, required, present in
            Set(required.keys).union(present.keys).sorted().forEach { key in
                if required[key] != present[key] { entries.append(([field, key], required[key] ?? "missing from draft")) }
            }
        }
        return entries.map { path, value in
            Finding(
                code: "unavailablePin", ownerID: record.projectID.rawValue, path: ["pins"] + path,
                reason: "\(path.joined(separator: ".")) pin \(value) is unavailable.", severity: .blocker, step: step
            )
        }
    }

    private func upgrade(for token: ProjectUpgradeToken) throws -> ProjectUpgradePreview {
        guard let pendingUpgrade, pendingUpgrade.token == token, pendingUpgrade.revision == record.revision else {
            throw GenerationError(
                "staleUpgrade", category: .prerequisite, operation: "upgrade", path: ["token"],
                reason: "The approval no longer identifies a current upgrade preview.",
                action: "Preview the upgrade again before approving the copy."
            )
        }
        return pendingUpgrade
    }
}
