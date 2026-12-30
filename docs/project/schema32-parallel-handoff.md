# Schema 32, integrated examples, family splits and dictionary usage

**Approved by the Product Manager on 2026-12-30.** All four developers start from the same planning commit on package baseline `817cba3`. Use the APIs in that revision. Only Developer 1 changes storage. Each developer can implement, test and submit independently without importing another assignment.

[Decisions D65–D67](architecture.md#decision-register) · [Roadmap](toolkit-implementation-roadmap.md#parallel-assignments-for-schema-32) · [Review and reporting](project-manager-handoff.md#review-and-reporting)

## Developer 1 · P01 usage persistence

Own [configuration records and versioning](../../LingvaKit/Models/Language/Configuration/), [ClauseReading](../../LingvaKit/Models/Grammar/ClauseReading.swift), usage models and dedicated grammar helpers. Start with [shared restrictions](../lingvakit/shared-usage-restrictions.md) and [saved interpretations](../lingvakit/saved-scope-and-acts.md).

- Under D65, store definitions once per variety and preserve ordered entry and exact-form links. Allow an interpretation to retain explicit selections of a restriction for a word occurrence with the supplied [context](../../LingvaKit/Models/Grammar/UsageContext.swift). Reuse registered coverage and local participant IDs. Allow multiple independently selected restrictions on one occurrence. Do not copy rules into examples or store computed outcomes.
- Preserve explicit checks under D61. Validate declarations, links, selections and references on construction and load, including unused definitions and links. Valid evidence can conflict with a usage requirement or leave it unresolved. Both outcomes must survive as reproducible examples. Preserve omitted selections, empty requirements and missing cues. Compare reopened checks to the existing public calls on detailed and mixed readings.
- Test overlapping local IDs across varieties and reordered interpretations with different contexts. German polite *Sie* leaves addressee count open. Japanese listener and referent cues remain independent even if one person fills both roles. Change a shared rule and recheck all linked examples. Include wrong-owner, wrong-form and dangling participant controls with precise paths.
- Introduce schema 32 only for entries carrying new fields. Keep earlier minima and v23–31 captures stable. Check direct coding, mixed collections and splits, duplicate and unknown keys, earlier headers even with null fields, indexed owner diagnostics, an archived v31 reader refusing v32 and a failed write preserving the previous file. Keep the fractional header issue separate. Preserve existing initializers and function references.

## Developer 2 · I01 public client preparation

Own a dedicated public API test suite and the `IntegratedUsage` example and guide only. Use [schema 31](../lingvakit/saved-scope-and-acts.md), [dictionary expressions](../lingvakit/dictionary-expressions.md), [spelling evidence](../lingvakit/dictionary-spelling.md) and caller-supplied [usage restrictions](../lingvakit/shared-usage-restrictions.md). Use ordinary `import LingvaKit`. Leave production sources, the package manifest and the reserved I03 example untouched.

- Model *Could you give it up?* and a second independent variety. Connect a paradigm and selected form, spoken positions, written links, clause and argument, expression sense and participant roles. Keep *it* as the object and the sentence spelling as reading evidence. Hold interrogative form and expression sense fixed across an ability question, a request and omitted intent. Do not infer obligation from *could*.
- Vary the supplied register or politeness evidence independently. Demonstrate a fit, conflict and missing cue without changing intent. Save, reopen, inspect, revise one interpretation and save again. Resupply definitions, links and context explicitly after reload. Confirm the other interpretation and variety, typed relations, family labels and distinct IDs remain intact with overlapping local IDs and a shared descriptive alias.
- Demonstrate a rejected edit with the exact responsible field and reopen the unchanged last valid file. Reproduce the workflow as an external Swift 6 client. Record any package gap for the lead. This prepares I01 on v31. Full acceptance still requires integrated storage and lookup checks.

## Developer 3 · R5 family splits and reassembly

Own [LanguageFamilyHierarchy](../../LingvaKit/Models/Language/LanguageFamilyHierarchy.swift) and dedicated hierarchy helpers. Use the existing [in-memory hierarchy](../lingvakit/family-hierarchy.md) and flat configuration API. Leave serialization and shared language models unchanged.

- Under D66, extract a selection of varieties with their entries, direct family associations and all ancestors along every parent path. Include each shared ancestor once, preserving parent links and their order. Leave unrelated families and unused mappings in the original collection. Retain unassigned varieties without inventing membership. A typed relation can still point outside the selection.
- Under D67, combine compatible selections deterministically. Reuse identical shared declarations and associations. Reject conflicting names or parent lists for one stable ID, conflicting label associations and invalid combined graphs. Identify the conflicting record, preserve both inputs and retain existing configuration validation for duplicate variety IDs. A repeated display name or alias alone establishes no shared identity.
- Test a diamond, separate roots, a deep chain, sibling varieties with overlapping local IDs, renamed families, partial selections and reassembly in both orders. Compare membership and flat configuration bytes in original order. Check that no unrelated or unused family is fabricated during reassembly. Document the distinction between an in-memory selection and saving a flat file.

## Developer 4 · L01–L02 dictionary usage links

Own [dictionary queries and records](../../LingvaKit/Models/Dictionary/). Build on [entry lookup](../lingvakit/dictionary-lookup.md) with caller-supplied D61 definitions and links. Use the public validation rules from [shared usage restrictions](../lingvakit/shared-usage-restrictions.md). Leave grammar, writing and storage untouched.

- Show all linked restrictions for an entry, including ones with no recorded uses. Distinguish entry-wide and exact-form links. At a selected form retain both applicable scopes in declaration order. Preserve the link evidence when both refer to the same definition. Do not infer a form from shared spelling or speech, run a context check or prioritize competing restrictions.
- Compare with a direct scan before and after a v31 reload, resupplying the same inputs. Include multiple forms, an entry with no links, missing selections, reused IDs across entries and varieties, wrong-owner links and changes to a shared definition. Preserve the distinction between an unknown entry and a known one without restrictions.
- Show a German shared restriction and the separate Japanese listener and referent restrictions. Preserve existing dictionary calls, spellings and expression uses. The lead will test with definitions returned by the v32 loader.

## Verification and integration

Each developer owns dedicated tests and a guide with one standalone Swift example. Use `SavedUsage`, `IntegratedUsage`, `FamilySplits` and `DictionaryUsage`, respectively. Keep shared guide indexes, project records and the package manifest with the lead. Follow the [completion checks](toolkit-implementation-roadmap.md#completion-checks). Keep scratch files, caches, builds, manifests and logs inside the assigned worktree.

Submit directly to the shared reviewer. Resolve findings and resubmit until cleared, then recheck the manifest and send one completion report to the lead. Keep reviewed files frozen and unstaged. The lead will run the combined client with reopened restrictions, dictionary links and family splits, check compatibility and obtain separate manual approval before any integration commit. Family hierarchy storage, automatic access to saved rules from dictionary queries and final acceptance remain separate.
