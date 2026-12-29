# M05, F03, S02 and W03 · Parallel development

**Option A approved by the Product Manager, 2026-12-29.** Start each branch at the same planning commit with package baseline `88a91bb`. [Decisions D40–D43](architecture.md#decision-register) · [Roadmap](toolkit-implementation-roadmap.md#independent-assignments-during-m05) · [Review and reporting](project-manager-handoff.md#review-and-reporting)

All four developers can implement and test their features using the starting package. Only Developer 1 changes the configuration format. The other three features take explicit inputs in memory. Keep those inputs outside saved descriptions so a save cannot silently discard information. Existing public constructors, function references and previously valid files must continue to work.

## Developer 1 · M05 morphology storage

Own version 26 in [configuration](../../LingvaKit/Models/Language/Configuration/), the morphology save protections, their tests, the saved morphology example and guide. Start from the [v25 compatibility fixture](../../Tests/LingvaKitTests/Fixtures/Schema25/README.md).

- Store optional [paradigm cells](paradigm-cells-proposal.md) on their entry and the selected cell ID on the reading word’s lexical reference. Preserve missing versus empty collections where meaningful. Preserve unknown, unavailable and unrecorded uses, multiple forms, reused local IDs and explicit selections.
- Store named [realization rules](realization-rules-proposal.md), [exceptions](realization-exceptions-proposal.md) and [derivation links](../lingvakit/derivations.md) on the shared word structure. Keep the existing order patterns and exceptions distinct. Reconstruct through validated domain values. Recompute check results and indexes after loading.
- Use strict versioned records. Keep 24 for descriptions and 25 for catalog usage and feature rules. Require 26 only for new morphology fields, and use the highest minimum for a collection. Omit unused fields. Reject newer keys under older headers even when null. Preserve duplicate and unknown key diagnostics, indexed paths, owning varieties, canonical keys and direct entry encoding behavior.
- Replace temporary save-rejection assertions with positive round trips and targeted failure checks. Exercise word structures supplied through clauses, mixed and split collections, repeated saves, unchanged v23–25 bytes, rejection by an older reader and preservation of the last good file on failure. Never regenerate the frozen compatibility inputs.
- Reopen and check *mice* against its regularized competitor, WRITE with *wrote* and its derivative WRITER, and the [read fixture](../../Tests/LingvaKitTests/IntegratedReadConfigurationTests.swift). Damage a scoped exception, a selection and a derivation. Report the exact bad fields. Use today’s supported detailed readings for stored examples.

## Developer 2 · F03 whole forms in clauses and writing

Own clause and writing validation changes and new operations for explicit [whole-form coverage](../lingvakit/whole-form-coverage.md). Work in the grammar and writing models. Keep configuration files, S02 checks and W03 convention code outside this assignment.

- Apply validated spoken positions to overt membership, phrase membership, word order and spelling links. Support mixed whole and detailed material. Keep the original detailed path strict. A whole form contributes spoken material without asserting internal structure or a grammatical ending.
- Demonstrate *she went* with a whole predicate, then an example with a whole subject that tests overt argument membership. Include repeated spoken IDs, a broken detailed span, overlapping claims, a wrong reading and a mismatched spelling link. Reject invalid claims before using them. Retain the [clause controls](clause-coverage-baseline.md) and projection regressions for Welsh and Chintang.
- Demonstrate writing validation against the supplied reading and coverage without constructing a saved description that depends on transient claims. Integrated construction, decoding and reload remain open.

## Developer 3 · S02 sentence pattern checks

Own new `ClauseStructure` extensions for checking explicit assignments of words, phrases and arguments to [construction declarations](../lingvakit/construction-declarations.md). Use existing validated detailed readings. Leave the existing clause validator to Developer 2.

- Report the chosen pattern, the affected slots and occurrences, and why the assignment fits, conflicts or lacks evidence. Distinguish broken references from a well-formed assignment that violates a rule.
- Check allowed fillers, cardinality, expression, nested phrases and the permitted orders. Use explicit order evidence. Member array order alone establishes no precedence. Test two valid alternatives and a distinct disallowed order.
- A required argument absent from a complete list conflicts. An incomplete list can leave it unresolved. An explicitly unexpressed argument counts where allowed. Cover unknown evidence, foreign IDs, shared participants and deep phrase checks. Leave mixed readings, agreement integration and storage for the follow-up.

## Developer 4 · W03 spelling conventions

Own new `WritingDescription` extensions for checking an explicitly supplied spelling convention on an existing direct speech link. Use [direct alignment](../lingvakit/spelling-alignment.md) and the author’s supplied context. Leave writing validation for mixed readings to Developer 2.

- Scope the check to the variety, writing system, link and relevant grammatical use. Keep the rule generic and put language-specific choices in fixtures. A spelling or pronunciation alone cannot select a grammatical use.
- Demonstrate a limited plural convention accepting *cats* and *buses*. Test *buss* as a conflicting plural candidate for BUS. Include an authorized variant, an exception, missing conditions, a wrong link, repeated positions and explicit silence versus absent alignment. Preserve the explanation for each result.
- Recheck Arabic direction and alternatives, Unicode segmentation and the readings of *read*. Reading-dependent checks and storage of alignments and conventions remain open.

## Verification and integration

Each developer owns dedicated tests and a separate runnable guide. Use the example names `SavedMorphology`, `WholeFormReadings`, `ConstructionChecks` and `SpellingConventions`, respectively. Keep the shared guide indexes and project records with the lead. Follow the [completion checks](toolkit-implementation-roadmap.md#completion-checks) and use only workspace-local build paths in the assigned checkout.

Submit directly to the shared reviewer. Resolve findings with that reviewer and send one completion report to the lead after clearance. The lead will verify the reviewed files, connect the guides, run combined validation and seek manual approval for the integration commit. Remaining cross-feature checks and storage require a later handoff.
