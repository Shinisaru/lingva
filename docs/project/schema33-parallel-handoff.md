# Schema 33 family storage, integrated usage, performance and dictionary queries

**Approved by the Product Manager on 2026-12-30.** All four developers start from the same planning commit on package baseline `c907e5f`. Developer 1 owns the file format. Developers 2–4 use the public schema 32 APIs. Build and verify independently in separate worktrees. No assignment depends on another submission.

[Decisions D68–D69](architecture.md#decision-register) · [Roadmap](toolkit-implementation-roadmap.md#parallel-assignments-for-schema-33) · [Review and reporting](project-manager-handoff.md#review-and-reporting)

## Developer 1 · R5 family hierarchy storage

Own [configuration storage](../../LingvaKit/Models/Language/Configuration/), [family hierarchy](../../LingvaKit/Models/Language/LanguageFamilyHierarchy.swift) and [selection and reassembly](../../LingvaKit/Models/Language/LanguageFamilyHierarchy+Reassembly.swift). Supply dedicated tests and the `SavedFamilies` example and guide.

- Under D68, persist the hierarchy once in the configuration, including for a single variety. Retain family IDs, editable names, ordered parent links and explicit family label associations. Store metadata without duplicating entries or creating a recursive configuration value. Ordinary configuration load and save must preserve it. Document how callers attach and inspect the hierarchy.
- A full save retains unused families and associations. A [split](../lingvakit/family-splits.md) carries only its selected entries, direct associations and every ancestor path. Reopen splits independently and reassemble without supplying metadata again. Reject D67 conflicts without modifying either input. Check renamed families, shared ancestors, separate roots, unassigned entries, repeated aliases, overlapping local IDs and external typed relations.
- Require schema 33 when the new metadata is present. Keep the existing minimum when absent. Preserve bare entry and language APIs. The earlier files are internal fixtures. Retain their compatibility checks and bytes without adding migration logic or deriving stable IDs from labels.
- Exercise deep graphs, unknown or duplicate keys, missing parents, cycles, duplicate IDs, invalid associations, old headers including null new fields, precise indexed diagnostics, deterministic re-saving, v32 reader refusal and failed-write safety. Keep the inherited fractional header issue separate.

## Developer 2 · I01 saved usage lifecycle

Own dedicated public API tests and the `IntegratedSavedUsage` example and guide. Use the existing [two-variety client](../lingvakit/integrated-usage.md), [saved usage](../lingvakit/saved-usage.md) and [explicit dictionary view](../lingvakit/dictionary-usage.md). Preserve the v31 control. No package implementation changes.

- Save *Could you give it up?* and a second variety with v32. Use the reopened definitions and links directly in `dictionaryWithUsageRestrictions`. Check entry, exact form, speech, spelling and expression evidence. Keep GIVE’s form, the separate object *it*, the sense of GIVE UP and the participant roles intact.
- Rotate matching, conflicting and missing register evidence independently across an ability question, a request and unspecified intent. Preserve interrogative form and open scope. Use separate interpretations or files for alternative contexts. Mark the register rule as illustrative.
- Revise a saved rule and an interpretation, reopen and recheck the affected examples. Verify unrelated evidence and the neighboring variety remain intact. Check a rejected edit with the exact owning variety and field, then reopen the last valid file. Verify split and reassembled entries using existing family APIs. Run the workflow from an external Swift 6 client. The lead will repeat it with D68 and D69 after integration.

## Developer 3 · I02 performance preparation

Own a standalone public Swift benchmark under `Benchmarks/`, its instructions and results, and dedicated bounded correctness tests. Use v32 without changes to the package manifest, library, existing examples or other developers’ fixtures. The formal independent I02 review remains separate.

- Use deterministic synthetic inputs at increasing sizes. Measure configuration save and reload, ordinary dictionary lookup, creation and reuse of the explicit usage view, and selected usage checks. Include entry, spelling and speech queries, hits and misses, repeated local IDs across varieties and overlapping entry and form links.
- Check results against a simple direct scan at bounded sizes and verify round trips. Separate setup, lookup and load costs. Include a warm-up, repeated Release measurements, sample counts, median and variability, file sizes, toolchain, hardware and reproducible commands. Record limits and any concurrent load. Keep timing thresholds out of correctness tests.
- Report suspicious scaling with a small reproducer. Leave optimization decisions to a later review. Keep the benchmark reusable against the combined package without assuming ordinary queries always omit saved links. Do not access the reserved I03 example.

## Developer 4 · L01–L02 automatic dictionary evidence

Own [dictionary implementation](../../LingvaKit/Models/Dictionary/), dedicated tests and the `SavedDictionaryUsage` example and guide. Use [stored v32 definitions and links](../lingvakit/saved-usage.md). Leave configuration and grammar sources untouched.

- Under D69, ordinary entry, reading, spelling and speech queries expose the stored usage links in their existing evidence paths. Keep the [explicit view](../lingvakit/dictionary-usage.md) scoped to exactly the caller’s inputs, including an empty set. Do not merge sources or automatically check a context.
- Compare default queries against both a direct scan and a view built from the same saved rules before and after reload. Test changed definitions, entries with no examples, missing selections, known and unknown forms, multiple form candidates, both link scopes for one rule, reused IDs and descriptions without restrictions. Preserve authored link order, expression senses and spelling alignment evidence.
- Check German *Sie* and the separate Japanese listener and referent cues. Lookup alone cannot establish addressee count or decide whether a use fits. Preserve public signatures and legacy method references.

## Verification and integration

Follow the [completion checks](toolkit-implementation-roadmap.md#completion-checks). Keep work, caches, measurements and build outputs in the assigned checkout. The lead owns shared indexes, project records and the package manifest.

Submit directly to the shared reviewer. Resolve findings, resubmit as needed and report once after explicit clearance and hash verification. Leave reviewed files frozen and unstaged. The lead will verify the complete lifecycle with persisted ancestry and ordinary dictionary queries, replay the benchmark, and seek separate manual approval for the integration commit. Final acceptance and generation remain separate.
