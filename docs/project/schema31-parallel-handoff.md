# Schema 31, usage restrictions, nested families and dictionary expressions

**Approved by the Product Manager on 2026-12-30.** All four developers start from the same planning commit on package baseline `2169ad2`. Each assignment can be built and tested independently. Developer 1 owns the file format and the optional language field. Developers 2–4 use the schema 30 APIs.

[Decisions D60–D64](architecture.md#decision-register) · [Roadmap](toolkit-implementation-roadmap.md#parallel-assignments-for-schema-31) · [Review and reporting](project-manager-handoff.md#review-and-reporting)

## Developer 1 · E04 and P02 persistence

Own [ClauseReading](../../LingvaKit/Models/Grammar/ClauseReading.swift), scope and speech act resolvers, [configuration records](../../LingvaKit/Models/Language/Configuration/) and [Language](../../LingvaKit/Models/Language/Language.swift). Use [saved meanings](../lingvakit/saved-meanings.md), [mixed scope](../lingvakit/mixed-scope.md) and [primary speech acts](../lingvakit/speech-acts.md).

- D60 saves scope per bound event and the optional primary act per clause inside the owning interpretation. Reuse its saved events, expression selections, constructions, participants and registered coverage. Preserve ad hoc calls and existing initializers. Validate the selections on construction and load and recompute results on inspection.
- Reopen *you must not leave* and *you don’t have to leave*. Preserve both nesting orders, explicit alternatives, bare events and unspecified scope. Reorder interpretations of *Could you give it up?* with shared IDs and different intent. A question, a request and omitted intent retain the same interrogative form. Preserve caller-defined labels. Check detailed and mixed readings, duplicate or foreign targets, cycles and deep valid and invalid scope.
- D64 adds one optional `Language.alias: String?`. US English and UK English can both carry *English*. Test omission and round trips with and without a grammatical description. No search, matching, indexing, grouping, default selection, uniqueness checks or effect on identity and families.
- Use schema 31 for entries carrying new fields and preserve earlier minima and v23–30 bytes otherwise. Verify direct coding, exact variety and indexed errors, duplicate and unknown keys, earlier headers even with null fields, mixed and split files, v30 reader refusal and failed-write safety. Keep the known fractional header issue separate.

## Developer 2 · P01 reusable restrictions

Own [usage checks](../../LingvaKit/Models/Grammar/ClauseStructure+UsageChecks.swift), usage types and new dedicated helpers in grammar. Keep this work in memory using the existing entry, form and clause APIs.

- Under D61, define a named restriction once per variety and explicitly link it to several entries or exact forms. Show that changing the shared definition affects all its links while an unrelated entry stays unchanged. Validate duplicate identifiers and missing, foreign or mismatched references with the responsible field.
- Check a selected restriction explicitly against one occurrence and its own context. Multiple linked restrictions remain independently selectable. Preserve the existing single-condition API, outcomes and per-requirement evidence. Do not automatically combine, prioritize or enforce restrictions.
- Repeat checks with detailed and whole-word coverage and reused IDs in different interpretations. Use the [German and Japanese controls](../lingvakit/register-politeness.md). Keep unknown count open for polite *Sie* and listener and referent cues distinct, including when one person fills both roles. Retain the difference between absent evidence, a conflict and an explicitly unconstrained condition.

## Developer 3 · R5 nested families

Own new dedicated hierarchy types and extensions under [Language](../../LingvaKit/Models/Language/). Use [existing family groups](../../LingvaKit/Models/Language/LanguageFamily.swift) and the [flat family controls](family-compatibility-baseline.md). Leave existing shared models, alias and configuration files untouched.

- D62 permits a family to have zero, one or several parents. Keep stable IDs independent of editable display names. Preserve existing direct membership from the variety’s family label. Explicitly associate legacy groups with stable IDs so renaming a display name cannot move a variety. Distinguish direct membership from membership through nested families.
- Test a hierarchy with two paths to one ancestor. Preserve both parent links and return each reachable ancestor and member once. Test separate roots, repeated display names, renamed families, deep chains, duplicate IDs, missing parents, self-links and longer cycles. Keep results deterministic and errors attributable to the supplied reference.
- Prove sibling varieties retain separate grammar and vocabulary even with overlapping local IDs. Keep typed language relations independent. Reuse existing flat configurations without changing their bytes. Hierarchy persistence is later work. No dependency on D64.

## Developer 4 · L01–L02 expression lookup

Own [dictionary records and queries](../../LingvaKit/Models/Dictionary/). Use the existing [schema 30 declarations, uses and bindings](../lingvakit/saved-meanings.md) and preserve [spelling evidence](../lingvakit/dictionary-spelling.md).

- D63 exposes every declaration containing the inspected lexical entry as a component, including declarations without examples. Show recorded uses separately, even when no event binding is present. Follow explicit links on reading, spelling and speech matches. Keep selected expression senses separate from component senses.
- In *she gave it up*, GIVE and UP lead to GIVE UP. Keep *it* as the intervening argument. Preserve the past cell on *gave*. A sentence spelling remains evidence for the reading. Adjacency or a shared pronunciation alone supplies no expression use.
- Compare a direct scan before and after reload. Test detailed and whole words, reordered interpretations sharing IDs but selecting different senses, separate varieties and missing selections. Preserve deterministic order and existing public calls. No changes to grammar, writing or storage. Usage lookup follows separately.

## Verification and integration

Each developer owns dedicated tests and a guide with one public Swift program. Use `SavedScopeAndActs`, `SharedUsageRestrictions`, `FamilyHierarchy` and `DictionaryExpressions`, respectively. Keep the package manifest, shared guide indexes and project records with the lead. Follow the [completion checks](toolkit-implementation-roadmap.md#completion-checks) with all builds and evidence under the assigned worktree.

Submit directly to the shared reviewer, address findings and report once after clearance. The lead will compare hashes and run combined checks on reopened interpretations, including saved scope and intent, explicit usage checks, dictionary expression links and family membership across varieties. Each integration commit requires separate manual approval.
