# Stabilization before independent toolkit acceptance

**Approved by the Product Manager on 2026-12-30.** All four developers start from the same planning commit on package baseline `bf5e2d6`. Work independently against schema 33. The public API, writer, current version and minimum versions stay unchanged. No migration or additional schema is needed.

[Decisions D70–D71](architecture.md#decision-register) · [Roadmap](toolkit-implementation-roadmap.md#parallel-stabilization-assignments) · [Baseline results](status.md) · [Review and reporting](project-manager-handoff.md#review-and-reporting)

## Developer 1 · Strict configuration version validation

Own [LanguageConfiguration.swift](../../LingvaKit/Models/Language/Configuration/LanguageConfiguration.swift), [ConfigurationKeyValidator.swift](../../LingvaKit/Models/Language/Configuration/ConfigurationKeyValidator.swift), dedicated parsing helpers and tests. Leave `LanguageDescription.swift` to Developer 4.

- Apply D70 to the root `schemaVersion` before integer decoding can hide a fraction. Accept supported integer tokens. Reject decimals, exponents, quoted numbers, booleans, null, malformed and out-of-range values. Report the responsible field. Keep the existing unsupported-version behavior for well-formed unsupported integers.
- Reproduce both near-integer failures from [status](status.md). Include `33`, `33.0`, `33e0`, `33.5`, negative and overflowing integers, missing and duplicate keys, escaped root keys, misleading strings, reordered fields and nested keys. Preserve duplicate-key precedence and existing diagnostic ownership for other fields. Exercise single and multi-entry files with and without attached ancestry.
- Verify valid v23–33 captures and repeated saves byte for byte. Run the existing compatibility controls, including malformed fixtures. Keep unrelated numeric fields unchanged.

## Developer 2 · P01 saved usage checks

Own [ClauseStructure.swift](../../LingvaKit/Models/Grammar/ClauseStructure.swift), [usage restriction checks](../../LingvaKit/Models/Grammar/ClauseStructure+UsageRestrictions.swift), dedicated grammar helpers and tests. Keep `storedUsageRestrictionIndex()` usable by the current description code without editing it.

- Under D71 retain the validated index for stored usage definitions and ordered links on the owning clause structure. Reuse it across explicit checks. Keep occurrence validation and judgments specific to the supplied interpretation, registered coverage and context. Caller-supplied definitions still require validation against their own inputs.
- Compare to direct checks before and after reload, changing shared definitions, links and scope. Preserve the original value alongside an edited copy. Test overlapping entry and exact-form links, missing cues, conflicts, unconstrained rules, foreign participants and repeated local IDs across varieties. Repeat German *Sie* and independent Japanese listener and referent controls. Keep the selected word and each applicable link inspectable.
- Use the existing [benchmark](../../Benchmarks/README.md) unchanged to compare repeated saved checks, setup and reload against the baseline. Keep comparative logs in your own build directory.

## Developer 3 · I02 memory and performance preparation

Own [Benchmarks](../../Benchmarks/) and dedicated performance correctness tests. Use only the public APIs in `bf5e2d6`. Preserve the existing runner’s invocation, original workload and published reference results. Do not edit production code or the package manifest.

- Extend the Release measurements to larger sets of readings, repeated queries and checks, and different numbers of selections. Measure memory during construction, after loading and during repeated operations. Distinguish peak memory from retained memory where measurable. Document units, sampling method, process lifetime, noise and what each measurement can establish.
- Vary lexical breadth and reading count independently. Include identical local IDs in different varieties, misses, overlapping links and explicit versus ordinary views. At bounded sizes compare every ordinary query path and selected usage results to an independent scan. Keep correctness tests deterministic and free of timing thresholds.
- Deliver a repeatable baseline on the current package with raw samples, medians, variability, host conditions and commands. The lead will rerun the same workload with both optimizations after integration. Do not wait for their implementations. This is preparation for the independent review. Keep the reserved I03 material sealed.

## Developer 4 · L01–L02 automatic dictionary queries

Own [dictionary sources](../../LingvaKit/Models/Dictionary/), the derived dictionary state and its initialization in [LanguageDescription.swift](../../LingvaKit/Models/Language/Configuration/LanguageDescription.swift), dedicated helpers and tests. Preserve the existing grammar and saved-check call sites. Do not change configuration parsing or clause structures.

- Under D71 retain the grouping of saved usage links by entry for ordinary dictionary queries. Use the existing declarations and links. Keep explicit views independent, including the empty view. Preserve authored link order, overlapping scopes, unselected forms, candidate evidence, expression senses and spelling alignment. Ordinary queries must never evaluate context.
- Compare entry, reading, spelling and speech hits and misses against direct scans and an explicit view built from the same evidence. Include edited copies, reordered inputs, reused local IDs, unknown entries, known entries without links and files without restrictions. Verify that one variety’s index cannot influence another.
- Run the unchanged [benchmark](../../Benchmarks/README.md) for before-and-after comparisons of all lookup paths, construction and reload. Keep logs in your own build directory. Broader dictionary indexing needs separate evidence.

## Verification and integration

Use isolated worktrees, caches and build outputs. Developers 2 and 4 each own a different immutable index. Preserve Swift 6 concurrency guarantees, value semantics, equality, public method references and serialized bytes. Rebuild derived data from the new inputs on revision and load. No global mutable state, serialized indexes or cached judgments. No developer needs another submission.

Follow the [completion checks](toolkit-implementation-roadmap.md#completion-checks). Include focused and full tests, Release, affected public clients, relevant diagnostic controls and exact reproduction commands. Keep shared documentation and project records with the lead. Submit directly to the shared reviewer. Resolve findings, resubmit as needed, verify the cleared hashes and report once to the lead. Leave files frozen and unstaged.

The lead will repeat the integrated I01 workflow, compare baseline and combined Release runs sequentially on the same host, and report lookup and check times alongside memory, construction and load costs. Any integration commit needs separate manual approval. Formal I02 and I03 reviews follow on the same verified candidate. I04 and the Product Manager’s decision under R29 remain separate.
