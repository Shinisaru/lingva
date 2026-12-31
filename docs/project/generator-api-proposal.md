# LingvaGenerator · Swift API proposal

**Design review, 31 December 2026.** [R84](requirements.md#approved-scope-from-the-project-owner) and [D121](architecture.md#decision-register) approve the package boundary and individual operations. The API below is a design sketch from the lead and Swift architect. There is no generator implementation yet. The [delivery sequence](roadmap.md#generator-library-and-command-line-interface) starts with a small taxonomy and a reopenable draft.

## How a client works

Open one project, inspect the available steps, run the requested operation and read the result. Changes are proposed against a specific draft. A client can accept an ordinary proposal in one call. A repair pass always stops for review, including when there are no automatic fixes. Saving a project records progress at any of these points. Only explicit finalization replaces a language file.

## Shared family changes

**Coordinated approval adopted, 31 December 2026.** [R87](requirements.md#approved-scope-from-the-project-owner) and [D125](architecture.md#decision-register) cover shared metadata. The remaining API details are proposals.

Suppose English has two finalized dialects in one file. Another language in the package shares a family with them. The author renames the shared family or changes its parents, then finalizes one English dialect. The current [family reassembly rules](../lingvakit/family-splits.md) reject contradictory records for the same family ID.

Preview the exact affected files, both versions of each shared record and the selected linguistic edits. Require one explicit approval covering the full set. Group updates by language file. Retain the last accepted description of each other dialect in that file. Refresh only the affected family information in other language files. Preserve all unfinished drafts. Validate the individual files and their reassembly before replacing the set together. Recompute the preview if the affected set changes.

If the author declines, keep the family change in the draft and preserve the finalized files. Where valid, offer a separate preview for linguistic changes against the accepted family information. If the changes cannot be separated safely, keep both in the draft.

## Representative Swift surface

The interface excerpt incorporates the [Step 1 source and count refinements](generator-api-plan.md#smallest-shared-interface). It shows the types crossing the module boundary. Additional step payloads, edit cases, result fields and public constructors for value types are omitted. Stable identifiers are opaque to callers. The actual implementation must supply checked public initializers in accordance with the project conventions.

```swift
import Foundation

public struct SourceID: Hashable, Sendable { public let rawValue: String }
public struct StageID: Hashable, Sendable { public let rawValue: String }
public struct LanguageFileID: Hashable, Sendable { public let rawValue: String }
public struct TargetID: Hashable, Sendable { public let rawValue: String }
public struct MeaningID: Hashable, Sendable { public let rawValue: String }
public struct ReviewID: Hashable, Sendable { public let rawValue: String }
public struct ChangeID: Hashable, Sendable { public let rawValue: String }
public struct ReviewToken: Hashable, Sendable { public let rawValue: String }
public struct FinalizationToken: Hashable, Sendable { public let rawValue: String }

public enum RootCounts: Sendable {
    case automatic(breadth: Int)
    case exact(families: Int, isolates: Int)
}

public struct SourceSpec: Sendable {
    public let counts: RootCounts
    public let name: String?

    public init(name: String? = nil, counts: RootCounts = .automatic(breadth: 0)) throws
}

public struct LineageID: Hashable, Sendable { public let rawValue: String }
public enum LineageKind: Sendable { case family, isolate }
public enum LineageOrigin: Sendable { case generated, authored }

public struct Lineage: Sendable {
    public let hasManualEdits: Bool
    public let id: LineageID
    public let isProtected: Bool
    public let kind: LineageKind
    public let label: String
    public let origin: LineageOrigin
    public let slot: UInt64
    public let source: SourceID
}

public struct SourceSnapshot: Sendable {
    public let creationOrdinal: UInt64
    public let id: SourceID
    public let lineages: [Lineage]
    public let specification: SourceSpec
    public let variant: UInt64
}

public struct GenerationStep: Sendable {
    public let id: String
    public let inputGuide: String
    public let path: String
    public let title: String

    public init(path: String) throws

    public static var all: [Self] { get }
}

public enum Variation: Sendable { case current, alternative(UInt64) }
public enum Unseen: Sendable { case disallow, allow, require }
public enum Applicability: Sendable { case included, excluded, pending }

public struct GenerationRequest: Sendable {
    public static func ancestors(_ stages: [StageID]) throws -> Self
    public static func consonants(for stage: StageID, unseen: Unseen = .disallow) -> Self
    public static func families() -> Self
    public static func families(for source: SourceID, counts: RootCounts? = nil) -> Self
    public static func targets(_ targets: [TargetID]) throws -> Self
    public static func validateAndProposeRepairs(for target: TargetID) -> Self
    public static func vocabulary(for stage: StageID) -> Self
}

public enum StepOperation: Sendable {
    case run(GenerationRequest, Variation)
    case save(URL)
    case export([TargetID], URL)

    public init(step: GenerationStep, input: Data) throws
}

public enum Edit: Sendable {
    case applicability(MeaningID, at: StageID, choice: Applicability, reason: String)
    case addLineage(to: SourceID, kind: LineageKind, label: String)
    case protectLineage(LineageID, Bool)
    case removeLineage(LineageID)
    case renameLineage(LineageID, String)
    case renameSource(SourceID, String)
    case renameStage(StageID, String)
}

public enum Decision: Sendable { case accept, reject, replace(Edit) }
public enum Severity: Sendable { case information, warning, blocker }

public struct Finding: Sendable {
    public let code: String
    public let ownerID: String
    public let path: [String]
    public let reason: String
    public let severity: Severity
    public let step: GenerationStep
}

public enum ReviewedChange: Sendable {
    case insertion(Lineage)
    case removal(Lineage)
    case modification(before: Lineage, after: Lineage)
    case settings(before: SourceSpec, after: SourceSpec, source: SourceID)
    case variant(before: UInt64, after: UInt64, source: SourceID)
    case applicability(MeaningID, at: StageID, before: Applicability?, after: Applicability, reason: String)
    case stageName(StageID, before: String, after: String)
}

public struct Change: Sendable {
    public let content: ReviewedChange
    public let decision: Decision?
    public let id: ChangeID
}

public struct Review: Sendable {
    public let affectedTargets: [TargetID]
    public let changes: [Change]
    public let findings: [Finding]
    public let id: ReviewID
    public let token: ReviewToken
}

public struct ProjectID: Hashable, Sendable { public let rawValue: String }

public struct VersionPins: Sendable {
    public let algorithms: [String: String]
    public let dataDigests: [String: String]
    public let engine: String
    public let format: Int
    public let profiles: [String: String]
    public let seedEncoding: String
}

public struct Snapshot: Sendable {
    public let pending: [ReviewID]
    public let pins: VersionPins
    public let projectID: ProjectID
    public let revision: UInt64
    public let seed: UInt64
    public let sources: [SourceSnapshot]
    public let stages: [StageID]
    public let targets: [TargetID]
}

public struct Report: Sendable {
    public let affectedTargets: [TargetID]
    public let findings: [Finding]
}

public struct FinalizationPreview: Sendable {
    public let affectedFiles: [LanguageFileID]
    public let findings: [Finding]
    public let selectedTargets: [TargetID]
    public let token: FinalizationToken?
}

public actor GenerationProject {
    public init(seed: UInt64, sources: [SourceSpec] = []) throws

    public static func open(from archive: URL) async throws -> GenerationProject
    public func acceptProposal(_ token: ReviewToken) throws -> Report
    public func apply(_ token: ReviewToken) throws -> Report
    public func decide(_ choices: [ChangeID: Decision], in token: ReviewToken) throws -> Review
    public func discard(_ token: ReviewToken) throws -> Report
    public func export(targets: [TargetID], to file: URL) async throws
    public func extract(language: LanguageFileID, to file: URL) async throws
    public func finalize(_ token: FinalizationToken) throws -> Report
    public func inspect() -> Snapshot
    public func previewFinalization(of targets: [TargetID]) throws -> FinalizationPreview
    public func propose(edits: [Edit]) throws -> Review
    public func review(_ id: ReviewID) throws -> Review
    public func run(_ request: GenerationRequest, variation: Variation = .current) async throws -> Review
    public func save(to archive: URL) async throws
}
```

When a different variant produces the same lineages, show the variant change itself. Keep accepted settings and the resulting records consistent when choosing a subset. Preserve a manual edit independently of whether it is protected.

The proposed `acceptProposal` shortcut records acceptance of all changes in an ordinary preview and applies them. Disable it for repair passes and for a preview with recorded individual decisions. Explicit `decide` and `apply` work for both kinds. The full surface also needs inspection by owner, typed changes for the later operations, protection and impact details, applicability evidence, final file differences, and a history of discarded proposals.

## Swift client examples

These are independent calls. The caller obtains IDs from the project and presents the previews and decisions to the author. The repair example leaves the review open across invocations. The export example assumes the chosen target was already finalized.

```swift
import Foundation
import LingvaGenerator
import LingvaKit

func begin(at url: URL) async throws -> ReviewID {
    let project = try GenerationProject(seed: 42, sources: [SourceSpec(name: "Humans"), SourceSpec(name: "Elves")])
    let proposal = try await project.run(.families())
    try await project.save(to: url)
    return proposal.id
}

func adjustBreadth(in project: GenerationProject, source: SourceID) async throws -> Review {
    try await project.run(.families(for: source, counts: .automatic(breadth: 50)))
}

func tryAnotherInventory(in project: GenerationProject, stage: StageID) async throws -> Review {
    try await project.run(.consonants(for: stage), variation: .alternative(2))
}

func includeReportedMeaning(in project: GenerationProject, stage: StageID,
                            meaning: MeaningID) async throws -> Review {
    try await project.propose(edits: [
        .applicability(meaning, at: stage, choice: .included, reason: "Known from stories")
    ])
}

func beginRepair(in project: GenerationProject, target: TargetID, at url: URL) async throws -> ReviewID {
    let review = try await project.run(.validateAndProposeRepairs(for: target))
    try await project.save(to: url)
    return review.id
}

func resume(at url: URL, id: ReviewID) async throws -> Review {
    let project = try await GenerationProject.open(from: url)
    return try await project.review(id)
}

func record(at url: URL, reviewed token: ReviewToken,
            choices: [ChangeID: Decision]) async throws -> Review {
    let project = try await GenerationProject.open(from: url)
    let preview = try await project.decide(choices, in: token)
    try await project.save(to: url)
    return preview
}

func applyReviewedChanges(at url: URL, token: ReviewToken) async throws -> Report {
    let project = try await GenerationProject.open(from: url)
    let report = try await project.apply(token)
    try await project.save(to: url)
    return report
}

func checkExport(in project: GenerationProject, target: TargetID, file: URL) async throws {
    try await project.export(targets: [target], to: file)
    _ = try LanguageConfiguration.load(from: file)
}
```

The `reviewed` argument is the token the author actually saw. A client must never fetch a fresh token and silently reuse old choices against it. Saving and reopening unchanged state preserves that token. Finalization takes a different type, issued only for a complete preview with no blocking findings.

## One operation catalogue

- Maintain one library registry of stable semantic IDs, display paths, input definitions, defaults, help, dependencies and result types. Keep paths as strings so `6.1.10` and `6.1.1` stay distinct. List implemented operations only. Distinguish an unknown path from an explicitly deferred one such as `6.1.6`.
- Swift clients use typed requests. The CLI and future MCP adapter can decode a validated `StepOperation` through the same registry. Reject unknown input fields and invalid combinations with field paths. Both routes use the same defaults and validation. No second interpretation of step numbers or linguistic rules in the executable.
- A parent operation schedules its defined children in dependency order up to a mandatory review or missing prerequisite. A child request runs only that child. For example, `6.1.2` requires the chosen count and never silently reruns `6.1.1`. Step 5 requires explicit targets. Step 6.5 can report open expression dependencies on Steps 6.6–6.8. The [applicability proposal](vocabulary-applicability.md) identifies which ones block descent. Step 8.4 pauses after one repair pass. Step 8.5 routes directly to save or export. No operation silently finalizes a language.
- A command opens the project, executes one operation and saves any changed state, including pending decisions, before reporting success. Support listing, inspection and review by ID. Example syntax is `lingva run 6.1.2 project.lingva --input request.json`. Keep prompts and explanations for the author in the questionnaire. No interactive CLI wizard.
- Throw for malformed requests, missing prerequisites, unknown or foreign identifiers, stale edits, incompatible project versions or file failures. Include a stable code, operation, owner, indexed field path and actionable explanation. Return valid linguistic gaps as findings, including the exact downstream work blocked. No partial edits on a failed operation.

## State, reproducibility and review

1. **Draft identity.** Generate each shared ancestor once. Keep taxonomy IDs, historical stage IDs, target selections and standalone variety IDs explicitly related. Support later promotion of an ancestor to a target. Source names and optional aliases are display data. Renaming them must leave identity, seeds and assumed cultural needs intact.
2. **Reproducibility.** Pin the generator, data, profile and seed derivation versions. Derive streams from the master seed, semantic step, stable object identity and explicit variant using a specified stable encoding. Reserve the default variant and persist the accepted choice. Previewing, rejecting or retrying another variant never advances any stream. Keep ordering independent of Swift hash randomization, task scheduling and display names.
3. **Isolation.** The actor owns mutable state. Run expensive work on bounded immutable Sendable snapshots. Track all inputs and outputs, including absent entries, membership, sibling population totals, shared dependencies and protections. Recheck them after suspension and before applying a scoped delta. A sibling edit outside the dependency set survives. A changed parent total or a new affected descendant invalidates the preview. Cancellation and failed rechecks publish no partial result.
4. **Review.** Persist project and proposal identity, revision and dependency checks behind opaque tokens. Store decisions by change ID. Undecided and rejected are distinct. Replacements use the same typed validation as direct edits. Return updated impacts and a new token after decisions. Reopen choices affected by changed dependencies. Reject stale, consumed, cross-project and undecided submissions. Applying a reviewed subset revalidates the draft, reports remaining blockers and ends that pass. Even an empty repair requires explicit closure. Never start the next pass automatically.
5. **Finalization.** Bind the approval to the reviewed draft revisions, affected accepted files and shared metadata. Require successful standalone validation and combined export checks under R87. Keep the prior finalized bytes available during review. A later draft edit never changes what ordinary export returns.

## Saving and concurrency

Use [R83’s archive layout](roadmap.md#step-85--saving-and-output). Keep incomplete state and pending reviews in `generation.json`. Allow a taxonomy-only archive with no language files. The current `LanguageConfiguration` requires at least one entry. Use its URL-based load and save operations in isolated staging and the existing [family selection and reassembly APIs](../lingvakit/saved-families.md) for finalized files. Use a stable file ID per language. Each file contains separate accepted records for that language’s finalized dialects, with no synthetic standard dialect. Extract the entire language by file ID. Export selected targets to an independent R5 configuration. Preserve the other accepted dialect records when updating one, and retain the bytes of unaffected files. Reject unsafe paths, duplicate entries, inconsistent IDs, incomplete references and unsupported formats before replacement.

Coordinate cooperating writers per destination across processes. At the point of replacement compare the current file with the exact snapshot opened. Refuse an unexpected existing file on first save. Two clients can independently choose the same next revision, so comparing that number alone is insufficient. Verify the staged archive, then replace atomically. Keep dirty in-memory work recoverable on failure. Serialize saves and recheck the project snapshot after asynchronous work. A disk conflict and an obsolete proposal have different remedies.

`LanguageConfiguration`, its entry type, `Language` and the family hierarchy lack declared Sendable conformance in the current package. Keep them local to the operation that builds or loads them. Return Sendable summaries, typed snapshots and URLs across isolation boundaries. Do not weaken Swift concurrency checking or require LingvaKit to import generation code. Use [ZIPFoundation and explicit upgrades to a copy](generator-api-plan.md#archive-and-publication) under D127–D128.

## Verification and first implementation

Run `python3 -B docs/project/check-generator-api.py` from the workspace. The [interface check](check-generator-api.py) compiles the existing core module, supplies placeholder bodies for the signature excerpt in workspace scratch space and type-checks the external client and the [Step 1 example](generator-api-plan.md#smallest-shared-interface) in Swift 6. It also checks that a stage ID cannot approve a review, a lineage ID cannot select a source and a review token cannot finalize a language. This checks signatures only.

Start with project creation, one taxonomy operation, draft save/reopen and independent command-line replay. Then test the following before accepting the respective features.

- Compare typed and decoded requests, deterministic results and diagnostics under different task schedules. Run `6.1.10` and check its independent identity. Try a missing prerequisite and a deferred path.
- Save a partial repair, resume it in another process, reject a stale choice, preserve an unrelated edit, close an empty pass, and verify that no automatic pass follows. Include an explicit unresolved vocabulary choice.
- Open the same archive twice. Save different changes from both clients. Require a conflict on the second save and a valid first result. Inject failed writes, cancellation and damaged entries. Verify the original archive remains usable.
- Finalize two dialects, change shared parents, leave an unrelated sibling edit pending and exercise approval and refusal. Load each export and the combined result using only LingvaKit. Check all unaffected bytes.
