# Step 1 development handoff

**Development authorized.** The [first delivery](generator-implementation-roadmap.md#first-useful-delivery) ends when an author can review families and isolates, save a pending choice and retry one source after reopening. [Status](status.md) controls the start. Use the [Swift and CLI contract](generator-api-plan.md#smallest-shared-interface) and Step 1 defaults for this cycle. R88 approves adjustable breadth and exact overrides. The integer range 0–100, default 0 and [sampling weights](generator-calibration.md#interpolate-the-count) are the starting settings. R83 approves compressed packages and the [language file boundary](generator-planning-decisions.md#package-and-language-boundaries). Step 1 produces zero finalized languages.

## G00 · Lead foundation

1. Preserve pending work. Record the approved revision, toolchain, package tests and [core client replay](toolkit-review/report.md#replay-the-three-findings) before changing the package. Reserve independent examples and seed sets for review. Keep the existing LingvaKit sources, schema 33 and public imports unchanged.
2. Own `Package.swift`, `Package.resolved`, shared contracts, test resources and composition. Verify the proposed ZIPFoundation 0.9.21 release, resolved revision, license notice, Swift 6 build, Deflate round trip, bounded reads and cancellation on the supported macOS baseline. Pin the verified release for LingvaGenerator only. Escalate an incompatible dependency or a change to the package boundary. Build independent Swift 6 consumers of each library and verify the core target has no generator or ZIP imports.
3. Add the generator library, `lingva` executable and test targets. Implement the checked values, shared validation, diagnostics, input decoding and operation catalogue in `Sources/LingvaGenerator/Contracts/`. Reserve `Composition/` under both products for the lead. Give the executable real help and an accurate list of available operations. Register Step 1 for production only when it runs. Keep incomplete operations unavailable. Never ship successful test responses or empty implementations.
4. Freeze the interfaces below, a reference draft payload and ordered examples in test-only support under `Tests/GeneratorFixtures/`. Make the fixtures available to both test suites. Include a small, runnable conformance test for each boundary and a test-only dispatcher for the CLI. Keep internal injection points out of the public API. Publish exact limits for source and root allocation, archive sizes, member count, expansion and JSON depth with boundary tests. Check a maximum supported draft fits the agreed storage budget.
5. Verify the clean foundation alone. Obtain independent review. Give all four threads the same integrated G00 snapshot, fixture hashes and exact commands. When the snapshot includes pending changes, verify the manifest against each checkout. Each developer must be able to run the baseline tests before writing any code. Escalate a missing shared capability to the lead for a common correction.

### Values crossing each boundary

The [shared service contracts](../../Sources/LingvaGenerator/Contracts/GenerationServices.swift) fix the internal interfaces. G01 owns the typed project record and all semantic checks. G03 validates the ZIP container and JSON byte stream before G01 decodes those bytes. Use immutable, Sendable inputs and outputs, typed IDs and explicit public initializers. G00 owns common value checks used in Swift construction and decoding. G01 checks record shape, IDs, ownership, counters, review dependencies and replay compatibility before exposing a session. An invalid record cannot become an active project.

| Caller and provider | Input → output | Isolated check |
| --- | --- | --- |
| G01 calls G02 | `FamilyInput` carrying a source snapshot, permanent ordinal, prior slots, edit origins, protections, effective `RootCounts` and variant, plus a bounded draw function → `FamilyPlan` containing ordered retained IDs, proposed slots and kinds, removals and findings | G01 injects plans. G02 injects keyed draws and records every request. G01 allocates new identities and converts the plan to reviewed changes. |
| G02 calls the G01 draw function | `DrawRequest` with purpose, slot and positive bound → unsigned value below bound. G01 binds seed, source ordinal and variant and handles retry attempts internally. | An unexpected draw fails the fixture. The exact-count fixture permits no draws. No mutable shared stream. |
| G01 calls G03 | Read URL → validated `ProjectRecord` and exact opened bytes. Prepare immutable record and expected destination (absent or previous bytes) → verified temporary file. Publish → committed baseline or typed failure. | G01 injects delayed and failing saves. G03 uses the shared record and controls the commit point. Specify temporary file cleanup and a synchronous final check and rename so actor state cannot change between them. |
| G04 calls the library | Validated invocation and project location → typed catalogue, `Snapshot`, `Review`, `Report` or diagnostic. Numbered input passes through `StepOperation(step:input:)`. | A recording dispatcher verifies call order, exact inputs and save failures. G05 supplies the real actor adapter. No linguistic rules in the command parser. |

The record includes its own format version, replay pins, seed, project ID, revision, ordered source specifications, allocation counters, accepted results, edits, decisions, pending reviews, exact dependencies and empty finalized-file index. Freeze diagnostic code, operation, owner where known, indexed path, reason and corrective action. Include invalid inputs and expected failures alongside successful fixtures.

### Initial limits

Each draft supports up to 32 sources and 256 slots per source. Labels and identifiers each allow up to 256 UTF-8 bytes. The single JSON member can expand to 16 MiB within a 17 MiB archive. JSON nesting is limited to 64 containers. The byte limit applies to the complete draft including history. Reject an oversized save without truncating records. The G00 allocation test exercises all 8,192 slots with full-length labels. Test complete histories and publication separately as those record types land.

### Reference vectors

Use [the independent calculation](generator-calibration.py) and [stream encoding](generator-api-plan.md#replay-and-compatibility). F means family and I means isolate in sampling slot order. Use Humans, Elves and an unnamed source in creation order. Omission of all sources gives one automatic source with ordinal 1. Source membership implies no shared ancestry.

| Seed | Breadth | Variants by source | Ordered results |
| ---: | ---: | --- | --- |
| 0 | 0 | 0, 0, 0 | FFI / FFF / FFI |
| 1 | 0 | 0, 0, 0 | IIFF / FII / FFF |
| 42 | 0 | 0, 0, 0 | FIFI / FFF / IFF |
| 42 | 50 | 0, 0, 0 | FIFIFF / FFF / IFFF |
| 42 | 100 | 0, 0, 0 | FIFIFFF / FFF / IFFFFF |
| 42 | 0 | 0, 1, 0 | FIFI / FFI / IFF |
| 42 | 0 | 1, 1, 1 | FFIF / FFI / FFI |

Include a variant-only change. At seed 11, source 1 at Compact produces IFF at both variants 0 and 1. Expose the proposed variant even when no root changes. Discard preserves 0. Acceptance and reopen must show 1.

At seed 42, variant 0, coarse and fine draws are (3, 155), (1, 85), (2, 297). The ranks are 2255, 785 and 1697. Source 1's first four kind draws are 2, 0, 2, 0. Freeze a pending review for the source 2 retry beside its accepted baseline. Also freeze duplicate names, blank name rejection, exact (0 families, 1 isolate), invalid (0, 0), a protected isolate in slot 7 with gaps and a conflicting request for families only. Compare semantic records across fresh projects. Within a saved project verify exact IDs, history and decisions.

## Parallel work from G00

Use the [assignment and review workflow](project-manager-handoff.md#review-and-reporting). The lead supplies the actual branch, absolute checkout, base, approval reference, lead and reviewer IDs, ownership and acceptance checks. Use the paths below relative to each checkout. Each developer owns only their row. Keep local examples, probes and logs under the assigned build directory unless listed. No edits to shared contracts, fixtures, indexes, manifests or other worktrees. Never copy a peer's unreviewed sources.

| Task and thread | Checkout and branch | Owned source and tests | Local build directory |
| --- | --- | --- | --- |
| G01 · Developer 1 | `.worktrees/generator-1` · `dev/g01-project` | `Sources/LingvaGenerator/Project/`, `Tests/LingvaGeneratorTests/Project/` | `.build/G01/` |
| G02 · Developer 2 | `.worktrees/generator-2` · `dev/g02-families` | `Sources/LingvaGenerator/Families/`, `Tests/LingvaGeneratorTests/Families/` | `.build/G02/` |
| G03 · Developer 3 | `.worktrees/generator-3` · `dev/g03-archive` | `Sources/LingvaGenerator/Archive/`, `Tests/LingvaGeneratorTests/Archive/` | `.build/G03/` |
| G04 · Developer 4 | `.worktrees/generator-4` · `dev/g04-commands` | `Sources/lingva/Commands/`, `Tests/LingvaCLITests/Commands/`, `Examples/Generator/G04Client/` | `.build/G04/` |

### G01 · Project state and review

1. Implement project construction with injected dependencies, inspection and deterministic draws. Check the digest prefix for seed 42 against the [SDK probe](check-generator-archive.py). Force rejection and retry with a controlled stream. Reverse scheduling and rename or reorder sources without changing draws.
2. Run all sources or one. Preview settings, root changes and protected edits without mutating accepted results. Test adding, renaming, protecting, unlocking and removing. A kind replacement retires the old identity. Commit variant and breadth only on application. An omitted override reuses the saved setting.
3. Exercise review, individual decisions, replacement, partial acceptance, application, shortcut acceptance and discard. Revalidate the whole candidate. Refresh tokens after decisions. Reject foreign, stale or consumed tokens, changed dependencies including previously absent members, and shortcut acceptance after individual choices. Preserve disjoint edits through suspension and reload.
4. Serialize saves and recheck state before commit. Keep dirty work after failure. Under R89 allow inspection of compatible stored results when pins are missing, report unavailable pins and prevent exact replay. Simulate a changed algorithm with a test-only upgrade adapter. Require preview and explicit approval to create a verified separate copy. Preserve the original and history, flag affected results and invalidate changed proposals. Test refusal, stale approval, attempted overwrite and failed copy. A real migrator is due with the first incompatible change.

### G02 · Families and isolates

1. Implement the pure planner with the [calibration rules](generator-calibration.md#interpolate-the-count). Verify all 2,800 ranks at each of 101 proposed settings. For untouched sources check monotonic totals, stable slot kinds and mean `3 + breadth / 50`. Permit all families or all isolates.
2. Filter counts by retained roots, including manual edits. At Compact with three retained roots, expect totals 3 and 4 in a 2 to 1 ratio. Retain the protected slot 7 without forcing seven roots. Exercise exact counts, incompatible locks, overflow and out-of-budget requests before allocation.
3. Compare the 12 Compact cells for seeds 0–65,535 against independently supplied draws and counts. Use a test-only reference stream or frozen draw data from G00. Report mismatches and investigate deviations over five standard deviations. G05 repeats with the real stream.

### G03 · Compressed drafts

1. Implement [format 1 and replacement](generator-api-plan.md#project-format-1) against the reference record. A draft contains a single Deflate-compressed `generation.json`. Inspect with a second ZIP reader. Reopen pending decisions without regeneration. Reject unsupported formats and required features before writing.
2. Test duplicate keys and members, unsafe paths, links, corrupt CRCs, false lengths, truncated directories, expansion and depth limits, malformed IDs, ownership and counters. Bound streaming reads and verify exact numeric inputs. Keep project format independent of schema 33.
3. Race cooperating creators and replacers in separate processes. Check exact destination bytes under the stable sibling lock, including equal revisions, deletion and changed content. Inject failed writes and cancellation before and after rename. Verify the earlier archive after every precommit failure and the new baseline after commit.
4. Leave publication to F06. R83 groups finalized dialects by language file, preserves each variety's identity and permits links across languages in the package. Never manufacture a language for an unfinished project or treat the synthetic planning archive as proof of publication.

### G04 · CLI and public client

1. Parse command arguments and files. The generator library owns the registry and validates numbered step inputs. Map `list`, `create`, `inspect`, `run`, `review`, `edit`, `decide`, `apply`, `accept` and `discard` to the [shared operations](generator-api-plan.md#one-catalogue-for-swift-and-the-cli). Test each against the recording dispatcher. A state change must be saved before reporting success.
2. Check one JSON response on stdout or one structured error on stderr. Assert exit codes 0 for success or pending review, 2 for invalid input, 3 for missing prerequisites or stale review, 4 for file conflicts and 1 for other failures. Cover duplicate and unknown keys, full unsigned decimal seed and variant strings, bad counts, unknown paths and distinct future or deferred steps. Never run prerequisites implicitly.
3. Build a separate Swift 6 package consuming the G00 public types and fixture inputs without test imports. Supply a reusable comparison of ordered public outcomes with expected responses. Leave actor construction and real process comparisons to G05.

## Verification and clearance

Run from the assigned checkout after the G00 pin exists. Replace `G01` with the task ID. Prefix focused XCTest suites with their task ID. Keep build artifacts inside that checkout. These are proposed commands for development.

```bash
set -euo pipefail
task=G01
base="$PWD/.build/$task"
mkdir -p "$base"/{tmp,clang,modules}
export TMPDIR="$base/tmp" CLANG_MODULE_CACHE_PATH="$base/clang" SWIFTPM_MODULECACHE_OVERRIDE="$base/modules"
options=(--scratch-path "$base/out" --cache-path "$base/cache" --config-path "$base/config" --security-path "$base/security" --force-resolved-versions)
swift --version
swift test "${options[@]}" --filter "$task"
swift test "${options[@]}"
swift build -c release "${options[@]}"
SWIFT_DETERMINISTIC_HASHING=1 swift test -c release "${options[@]}" --filter "$task"
python3 -B docs/project/generator-calibration.py
git diff --check
```

Record nonzero focused test counts, full results, exact additional commands and seeds, diagnostics, before and after files, distribution counts and failure traces. Separate toolchain or dependency failures from product findings. Submit all tracked and untracked deliverables by path and SHA-256 with reproduction evidence. Freeze files during review. Send numbered submissions and corrections to the shared Independent Reviewer. After clearance verify the hashes and send one completion report to the lead. Only the reviewer maintains the queue.

## G05 · Lead integration

1. Verify all four cleared manifests against G00 and integrate only those paths. Connect the real planner, actor, archive and CLI. Supply public construction and open methods, register `1` as `taxonomy.families`, and run a separate Swift 6 client and the executable in fresh processes. Document executable commands including token and ID capture.
2. Replay all vectors in both builds, varied scheduling and hash modes. Create the three sources, inspect the preview, accept, rename and protect, save the pending source 2 retry, reopen and discard. Repeat and accept. Compare untouched source records, accepted settings, IDs, histories, findings and the next current run. Repeat with omitted sources, equal names, explicit isolate, midpoint, Wider and the seed 11 variant-only change. Verify a conflicting edit leaves the accepted draft unchanged.
3. Repeat the numerical suite against production draws. Exercise malformed archives, stale decisions, concurrent CLI saves, failed replacement and the R89 simulation. Confirm the prior file still opens after rejected writes. Reproduce the full package checks above and the independent core replay. For the latter, run the verification block above with `task=G05` and the integration suite, then pass the Release directory containing the module and core library to the published script.

```bash
release=$(swift build -c release "${options[@]}" --show-bin-path)
bash docs/project/toolkit-review/replay.sh "$release"
"$release/lingva" list
```

4. Freeze a reviewed Step 1 snapshot and a separately authored expanded-tree fixture with expected membership for T01 and T02. Supply K01 with independent schema 33 bytes, public client commands and expected results. Keep fixture trees separate from generated output. Record unresolved defects, timing and memory observations, and independent software and linguistic verdicts. Commit completed tasks under the working agreement and verify committed blobs against cleared hashes. Seek milestone acceptance separately.
