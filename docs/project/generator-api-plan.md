# Generator API and project files

**Working contract for the [first development milestone](roadmap.md#proposed-first-development-milestone).** The approved [requirements](requirements.md#approved-scope-from-the-project-owner) and [decisions](architecture.md#decision-register) cover author control and independent seeds (R39, D72), sources (R45), repair review (R82), a portable ZIP (R83), three products (R84) and shared family approval (R87). The [first handoff](generator-first-handoff.md) applies these decisions to G00–G05. The Product Manager authorized implementation after planning. See [current status](status.md) for what has passed review.

## Approved direction

Under [D126–D132](architecture.md#decision-register), authors can adjust breadth, exact replay uses matching versions, an upgrade creates a separate copy and ZIPFoundation provides compression. Each language file groups its dialects and may link to other languages in the same package. The foundation pins ZIPFoundation 0.9.21. Check the [working contracts](../../Sources/LingvaGenerator/Contracts/GenerationServices.swift) for the internal interfaces used in the first round. A real migrator is due with the first incompatible change.

## Smallest shared interface

Keep the [current manifest](../../Package.swift) at Swift tools 6.4, Swift 6 mode and macOS 14. The original package had one library and one test target. G00 adds `LingvaGenerator` depending on `LingvaKit`, an executable product `lingva` depending on `LingvaGenerator`, and separate tests. Keep all draft structures, datasets, step definitions and I/O in the generator. The CLI supplies arguments and files. The future MCP client owns the questionnaire.

Use the [Swift proposal](generator-api-proposal.md#representative-swift-surface) with these refinements for the first milestone. The excerpt below gives proposed signatures and a client sequence. The proposed source specification lets a caller request a deliberately unnamed group. The [Swift interface check](check-generator-api.py) also type-checks this example.

| Public type or operation | First contract |
|---|---|
| `RootCounts` | `.automatic(breadth: Int)` or `.exact(families: Int, isolates: Int)`. Propose an integer from 0 (Compact) to 100 (Wider) per source, with 0 for omitted input. Reject values outside the range. Validate each explicit count as nonnegative and their checked sum as positive and within the supported allocation budget. |
| `SourceSpec` | `init(name: String? = nil, counts: RootCounts = .automatic(breadth: 0)) throws`. Omit a name for an editable placeholder. Reject blank names. Equal names are valid. |
| `GenerationProject` | Actor with `init(seed: UInt64, sources: [SourceSpec] = []) throws`. Empty creates one default source. `inspect()` returns an immutable snapshot with project ID, revision, version pins, sources, roots and pending review IDs. |
| `GenerationRequest` | `.families()` for all sources or `.families(for: SourceID, counts: RootCounts? = nil)` for one. An omitted override reuses the saved setting. A supplied override is part of the proposal. |
| `run(_:variation:)` | Returns a pending `Review`. Include the source, effective settings, variant, typed additions, removals and modifications, old and new records, protected edits, affected results and findings. Keep the accepted draft unchanged. |
| `propose(edits:)` | Support renaming a source or root, adding a specified family or isolate, removing a root and changing protection. Use the same change types and validation as generation. Preserve compatible edits. Surface incompatible ones for resolution before applying. |
| Review and storage | Keep `review(_:)`, `acceptProposal(_:)`, `decide(_:in:)`, `apply(_:)`, `open(from:)` and `save(to:)` from the proposal. Add `discard(_ token: ReviewToken) throws -> Report` to close an ordinary preview and retain its audit record. |

```swift
let project = try GenerationProject(seed: 42, sources: [
    SourceSpec(name: "Humans"), SourceSpec(name: "Elves"), SourceSpec()
])
let first = try await project.run(.families())
_ = try await project.acceptProposal(first.token)
let source = await project.inspect().sources[1].id
let reroll = try await project.run(.families(for: source), variation: .alternative(1))
try await project.save(to: url)
let reopened = try await GenerationProject.open(from: url)
let pending = try await reopened.review(reroll.id)
```

The example accepts an ordinary proposal in the fixture. A real client presents the reviewed token. Persist undecided, rejected, replaced and accepted choices separately. Refresh the token on each decision and reject consumed or stale tokens. Validate the whole proposed result after partial acceptance, including counts, protections and ownership. Bind each token to project, review, decisions and exact dependencies, including absent members. Check again after suspension and before applying. A change to another independent source must survive. After a dependency changes, require renewed review of affected choices. Never infer approval from a new token. For R82 require explicit closure even for a pass with no changes and disable the ordinary shortcut and discard bypass.

**Identity.** Use checked, distinct, Sendable value types with explicit public initializers. Scope IDs to their project and check ownership on every request. Give each source a permanent creation ordinal starting at 1. Keep each root's stable ID, source, sampling slot, kind, editable label, origin and protection. A family awaiting expansion and an isolate are different kinds. A source contributes no ancestry edge. Keep compatible roots in place. Represent a change of kind as reviewed removal and addition with a fresh ID. Retire deleted IDs permanently. A slot can be reused for a draw without reusing its deleted object's identity. Preserve explicit mappings to later stage, target and standalone variety IDs.

A protected or compatible edited lineage retains its identity and slot when requested counts change, even if the remaining slots have gaps. If a count contradicts a lock, identify the lock and ask for revised counts or a separately reviewed unlock. Replacing a lineage with an unrelated one assigns a new ID. Later classification of an existing language preserves that variety’s identity.

## Replay and compatibility

For Step 1, use the [calibration check](generator-calibration.py) as the independent oracle. Encode the UTF-8 bytes of `Lingva|rng1|taxonomy.families|` followed by six unsigned 64-bit big-endian integers in order.

1. Master seed
2. Source creation ordinal
3. Variant, initially zero. `.current` reuses each accepted variant. `.alternative(n)` requires a positive value.
4. Purpose, zero for the coarse count, one for kind and two for the finer count draw. See the [calibration procedure](generator-calibration.md) for retained slots.
5. Slot, zero for count and one-based for kinds
6. Rejection attempt starting at zero

Take the first eight SHA-256 bytes as an unsigned big-endian integer. For a positive bound `b`, retry below `2^64 mod b` by incrementing only this attempt. Otherwise use the value modulo `b`. Never seed from names, mutable order, approval IDs, Swift hashing or task scheduling. Persist the accepted variant on application only. A preview or rejection never advances the accepted variant. When variants give identical lineages, include the variant itself in the review and persist it only on acceptance. Use the same rank for intermediate breadth settings so an unedited source cannot shrink as breadth increases at the same seed. Seed 42 and three automatic sources with the proposed compact profile give `FIFI / FFF / IFF` in slot order. Rerolling only source two with variant 1 gives `FIFI / FFI / IFF`. Compare ordered semantic records and choices across fresh projects. Unique project IDs and tokens may differ.

Keep the project format version independent of the standalone configuration schema. Record engine release, algorithm revision per operation, seed encoding, data and profile revisions with content digests, effective inputs and defaults, outputs, edits, decisions and dependency revisions. Preserve old provenance for unchanged results across upgrades.

- **Open** by decoding the supported format and validating stored records. Inspection and export of compatible accepted files require no regeneration. Reject unknown newer formats and unsupported required features before writing anything.
- **Continue** unchanged when compatible rules and inputs are available. Otherwise allow inspection only until the author previews the changes and approves migration to a separate file. Preserve finalized bytes, edits and review history. Mark affected outputs for review and invalidate altered proposals. Reopen and verify the copy before reporting success.
- **Replay** only with matching behavior and data pins. Identify each missing pin. Publish versioned release references and test fixtures. Make no guarantee that a future generator or manually repacked archive will produce identical results. Unchanged accepted files retain their exact bytes.

## One catalogue for Swift and the CLI

Keep path strings separate from stable semantic IDs. Register only implemented operations with validated inputs, visible defaults, help, requirements, affected owners and result types. Begin with `1` mapped to `taxonomy.families`. A parent follows its dependency order until blocked or review is required. Running a child alone never reruns a prerequisite. Distinguish `6.1.10` from `6.1.1`, deferred `6.1.6`, known future paths and unknown paths.

| Step | Required inputs and observable result as operations become available |
|---|---|
| 1–3 | Sources → families and isolates → recursive branches → varieties with relative population, geographic distribution and neighbours. Check placement and shares against the immediate parent. |
| 4–5 | Complete taxonomy → directed contact opportunities with timing and domain → explicit target IDs and shared stage references. Adding a target reuses prior ancestors and history. |
| 6 | Stage and applicable controls → ancestral systems with protected edits, evidence and open dependencies. R85 distinguishes an omitted answer from explicit uncertainty. Block affected descent until applicable vocabulary and prerequisite boundaries are resolved. |
| 7 | Ordered stages and relevant donors → recorded changes with local and inherited effects. Under R86, exposure can introduce a topic without forcing borrowing. |
| 8.1–8.3 | Selected targets and supplied controls → writing and transcription, local name counterparts and contextual guidance. Preserve caller ownership of characters and intended style. |
| 8.4–8.5 | One repair review at a time → separately approved finalization → standalone exports. Allow a draft save throughout. Saving or exporting never grants approval. |

Proposed noninteractive commands use a single JSON result on stdout, or one structured error on stderr. In the example, `sources.json` contains `[{"name":"Humans"},{"name":"Elves"},{}]`. After inspection, supply the returned source ID in `again.json` as `{"sourceID":"<id>","variant":"1"}`. To preview a breadth change with the current seed and variant, send `{"sourceID":"<id>","counts":{"automatic":{"breadth":50}}}`. Use decimal strings for unsigned 64-bit seed and variant in interchange to avoid rounding.

```sh
lingva list
lingva create world.lingva --seed 42 --sources sources.json
lingva run 1 world.lingva
lingva accept world.lingva --token "$reviewed_token"
lingva inspect world.lingva
lingva run 1 world.lingva --input again.json
lingva review world.lingva --id "$review_id"
```

Route `edit`, `decide`, `apply` and `discard` through the same public methods. Use `StepOperation(step:input:)` for numbered requests. Reject duplicate or unknown keys and invalid combinations with field paths. Return code, operation, owner when available, indexed path, reason and corrective action. Exit 0 for success including findings and pending review, 2 for invalid invocation/input, 3 for missing prerequisites or stale review, 4 for file conflicts and 1 for other failures. Save changed state before success. A stale proposal requires review, a disk conflict requires reopening. Do not retry either silently.

## Archive and publication

Use ZIPFoundation in the generator target to read and write compressed packages under D128. Keep ZIP handling outside LingvaKit. The [PKWARE ZIP specification](https://pkware.cachefly.net/webdocs/casestudies/APPNOTE.TXT) defines the container. Restrict the reader to the documented project layout. A general ZIP tool can extract members.

Evaluate the [ZIPFoundation 0.9.21 release](https://github.com/weichsel/ZIPFoundation/releases/tag/0.9.21) first. Its [Swift 6.4 manifest](https://raw.githubusercontent.com/weichsel/ZIPFoundation/0.9.21/Package%40swift-6.4.swift) declares macOS 12 and Swift 5 mode for its library. Include the [license notice](https://raw.githubusercontent.com/weichsel/ZIPFoundation/0.9.21/LICENSE) with distributions. Verify the pinned version, Swift 6 clients, archive limits, cancellation and damaged input during G00 and G03. The planning probe uses independent ZIP tools. See [status](status.md) for the subsequent ZIPFoundation build and checks.

### Project format 1

- Store exactly one `generation.json` in a draft. Include format and version pins, project ID and revision, ordered source specifications, allocation counters, accepted roots, edits, pending reviews and a finalized-file index initially empty. Use strict UTF-8 JSON with duplicate-key checks and exact discrete fields. Validate all IDs, ownership, references, counters and review dependencies after decoding.
- When finalization lands, index each `languages/<language-id>.json` by a safe, stable language file ID, its accepted variety IDs and revisions, file size and digest. An undivided language has one record. A language with several finalized dialects has one file containing their individual R5 records. A draft-only dialect belongs in generation state. A file can contain dialects with different family placements. Use explicit membership, never matching aliases, family labels or spelling. Validate package references against the intended language, variety and local record. Preserve link identity if a language is extracted separately.
- Write regular ZIP members with Deflate compression. Verify sizes and CRCs and use stable member ordering. Reject unsupported features, duplicate or unsafe paths, links, inconsistent directories, damaged content and unexpected members. Enforce limits on member count, compressed input, streamed expansion per member and in aggregate, and JSON nesting. Check sizes with overflow-safe arithmetic. Test truncated input, an oversized expansion and a member with a false declared length. Define tested limits in G00. Fail without truncating accepted data.
- Read one consistent file snapshot. Avoid bulk filesystem extraction. For later core URL operations use a private staging directory and internally chosen filenames. Integrity checks detect accidental damage. They do not authenticate an archive or its author.

### Commit one complete file

1. The actor captures an immutable Sendable snapshot and serializes save operations. Keep [core configuration values](../../LingvaKit/Models/Language/Configuration/LanguageConfiguration.swift) local to their worker. Build and verify a fresh restricted temporary file beside the destination, flush and close it, reopen it through the production reader and compare the payload. Never mutate the original ZIP in place.
2. Coordinate cooperating writers with an in-process queue and a stable sibling [advisory lock](https://developer.apple.com/library/archive/documentation/System/Conceptual/ManPages_iPhoneOS/man2/flock.2.html). Keep the lock file stable across replacements. Reject symlinks and unexpected file types. Hold the lock through destination comparison and publication. Compare the exact opened bytes against the current destination, including when revision numbers agree. A missing original or mismatched content is a conflict.
3. Recheck cancellation and captured state immediately before publication, without actor suspension through the commit. Create exclusively using `renameatx_np` with `RENAME_EXCL` for a new path. For an existing verified file use same-filesystem [rename](https://developer.apple.com/library/archive/documentation/System/Conceptual/ManPages_iPhoneOS/man2/rename.2.html). Successful rename is the commit point. Update the session baseline then. Earlier failures remove temporary files and retain dirty in-memory work. A late cancellation must never report that a committed save failed.
4. Test two independent CLI processes racing to create and replace, equal revisions with different bytes, failed writes, cancellation before and after commit, a truncated central directory, CRC damage and malformed JSON. Verify every previous valid package reopens unchanged after a failed precommit operation. Limit the concurrency guarantee to cooperating local writers on filesystems supporting these primitives. Power-loss durability and unsynchronized external edits require separate evidence.

### Standalone publication under R87

The core [configuration initializer](../../LingvaKit/Models/Language/Configuration/LanguageConfiguration.swift) rejects empty collections. Never invent placeholder languages. Later, project accepted families through `withFamilyHierarchy` and [selectingVarieties](../../LingvaKit/Models/Language/LanguageFamilyHierarchy.swift). Use stable distinct flat labels for equal family display names. [Reassembly](../../LingvaKit/Models/Language/LanguageFamilyHierarchy+Reassembly.swift) checks conflicting names, ordered parent lists and label mappings.

Preview the complete set of affected files using both old and new ancestor paths. Show selected linguistic changes and every affected family record before and after. Keep each sibling's accepted description and pending work. Validate each candidate through `LanguageConfiguration.load(from:)` and the complete accepted set through `LanguageFamilyHierarchy.reassembling(_:)`. Bind a distinct finalization token to the reviewed inputs, file revisions and exact candidate set. On approval recheck dependencies, validate again and publish all members in one archive replacement. Refusal leaves prior bytes intact. Offer a separate linguistic-only preview against accepted family data where valid. A stale affected set requires a new preview.

Test two dialects in one language file, a related second language and an unrelated third file. Include a link across languages, matching display names, a parent change and a pending sibling edit. Updating a dialect must preserve its sibling’s accepted record in the same file. A shared record change lists each affected file once. Check refusal, stale approval, failed replacement, unchanged third-file bytes and both individual and combined exports from a client importing only LingvaKit.

## Shared fixtures and checks

Before [G01–G04](generator-implementation-roadmap.md#first-useful-delivery), land G00 with the public value types, one library registry and injectable internal boundaries. Give project state a pure Step 1 operation taking source snapshots and a bounded draw function. Give storage a versioned project value, expected destination state and replacement result. Give CLI tests an operation dispatcher returning the same public responses as the actor. Ship no fixture behavior in production.

Freeze one source-less request, the seed 42 three-source request and result above, a single explicit isolate, an invalid count, a protected noncontiguous slot, and a pending review that survives reopen. Include a reference draft payload and exact diagnostics. Test doubles let the four assignments proceed independently. Replay in Debug and Release with the real library and executable at G05, varying hash order, scheduling and process boundaries. Check the original core package and external clients separately.

Run `python3 -B docs/project/check-generator-archive.py` from the workspace. The [probe](check-generator-archive.py) compiles a scratch Swift 6 client targeting macOS 14 and exercises system CRC, the first seed vector's digest prefix, advisory lock, exclusive creation and replacement. Python writes two illustrative archives with a mock marker. Python and the system unzip reader compare every payload with its source. With the [38,494-byte v30 sample](../lingvakit/samples/basque-readings.json), the stored archive measured 38,815 bytes and the deflated one 3,466. Both draft-only examples measured 156 bytes. A second probe combines [both English dialects](../lingvakit/samples/english-varieties.json) in one member with a separate Basque member. The archive measured 81,581 bytes stored and 6,878 compressed. The example link between the two files is synthetic. The readers verify exact bytes and the marker’s file mapping. Resolution of a genuine linguistic link is a separate integration test. This tests the SDK and container tradeoff only. The marker is a test input, the sample predates family storage and generator I/O and racing writers still require G03 and G05.
