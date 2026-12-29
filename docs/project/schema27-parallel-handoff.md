# Schema 27, agreement, expressions and spelling

**The Product Manager approved option A for both decisions on 2026-12-29.** Developer 1 owns the only file format change. The independent part of E01 starts now using existing clause readings. All four developers start from the same planning commit on package baseline `5ef61ce`. Each can complete implementation and tests with that package alone.

[Decisions D44–D47](architecture.md#decision-register) · [Task dependencies](toolkit-implementation-roadmap.md#parallel-assignments-for-schema-27) · [Review and reporting](project-manager-handoff.md#review-and-reporting)

## Developer 1 · F03 whole-form storage

Own [configuration and versioning](../../LingvaKit/Models/Language/Configuration/), integrated construction, `WritingDescription.swift` and `WritingDescription+Validation.swift` as needed. Use the existing [clause and writing operations](../lingvakit/whole-form-readings.md) for validation. Leave clause internals and spelling extensions with Developers 2 and 4.

- Store [whole-form coverage](../lingvakit/whole-form-coverage.md) once with the owning prepared reading. Clauses and writing links use that same evidence. Validate through both public construction and decoding. Recompute results after loading. Detailed projection must still identify the first word missing segmentation.
- Save and reopen *she went* with a detailed subject, a whole predicate and a spelling link. Test a whole subject, repeated spoken IDs in *go, go*, multiple interpretations sharing a reading and two varieties reusing local IDs. Reject missing, overlapping, duplicate, foreign or mismatched claims, damaged detailed spans and inconsistent spelling links. Check the owning variety and indexed field.
- Require schema 27 only when the new coverage is stored. Preserve earlier minimum versions, including 24 for descriptions, 25 for catalog usage and feature rules, and 26 for morphology. Exercise mixed collections, splits and repeated saves. Verify byte stability for unaffected v23–26 files and refusal by the v26 reader. Preserve the last good file on failure.
- Preserve direct entry coding and strict duplicate, unknown and out-of-version key checks. Reject new fields under earlier headers even when null. Keep the [fractional version issue](status.md) separate. Keep construction assignments, expressions and spelling analyses outside this schema.

## Developer 2 · S02 and S03 agreement

Own the [clause validator](../../LingvaKit/Models/Grammar/ClauseStructure+Validation.swift), [agreement](../../LingvaKit/Models/Grammar/ClauseStructure+Agreement.swift), construction checks, `ConstructionReadingIndex` and dedicated grammar extensions. Keep the public `validateCoverage` operation available unchanged. Supply coverage directly.

- Extend [construction checks](../lingvakit/construction-checks.md) and agreement to detailed and mixed readings. Validate coverage before relying on overt membership, including nested phrases. Reconcile selected forms, paradigm cells and contextual features. Keep the explanation for each pattern and agreement result separately inspectable.
- In a scoped present-tense example, *she runs* and plural *they run* fit. *She run* and plural *they runs* conflict in agreement even with valid order. Isolate reverse-order failures and contradictions in selected features. Distinguish invalid references from grammatical conflicts and insufficient evidence.
- Preserve the [Hindi controller and default cases](../../Tests/LingvaKitTests/ClauseAgreementTests.swift) and [Japanese and deep phrase controls](../../Tests/LingvaKitTests/ClauseReadingTests.swift). A partial candidate list cannot justify a default. Distinguish optional, absent and explicitly unexpressed arguments. Preserve separate argument and member identities without inferring predicate roles or imposing new restrictions on shared spoken material.

## Developer 3 · E01 multiword expressions

Own new dedicated [grammar](../../LingvaKit/Models/Grammar/) files for expression declarations, senses and explicit uses. Use existing detailed [clause readings](../../LingvaKit/Models/Grammar/ClauseReading.swift) and [lexical entries](../../LingvaKit/Models/Grammar/WordEntry.swift). Leave existing clause and construction code unchanged.

- Declare reusable expressions with their own senses, required components and separate argument positions. Validate an explicit use against concrete occurrences and arguments within one supplied clause interpretation. Make the selected sense and its links inspectable.
- In *she gave it up*, link *gave* and *up* to GIVE UP in the sense ‘abandon’. Preserve *gave* as past of GIVE. Keep *it* as the intervening argument. Demonstrate that the same words without a supplied use acquire no expression meaning automatically.
- Reject missing components, dangling references and a sense belonging to another expression. Check two interpretations sharing a prepared reading and local IDs in both orders. Each keeps its own meaning. Defer S03 integration, automatic recognition, event roles, scope and storage.

## Developer 4 · W01–W03 spelling through readings

Own [alignment](../../LingvaKit/Models/Writing/WritingDescription+SpellingAlignment.swift), [convention checks](../../LingvaKit/Models/Writing/WritingDescription+SpellingConventionValidation.swift), `WritingDescription+SpellingConvention.swift` and dedicated extensions. Use the existing `WritingDescription.validateReadingLinks` with supplied readings and coverage. Leave integrated construction and link validation with Developer 1.

- Check alignment and conventions against the selected reading, word occurrence, variety, writing system and link. Support both detailed and mixed coverage. Resolve the spoken sequence from a reading-only link without adding a direct target. When both targets are supplied, require agreement.
- Use the [three grammatical uses of *read*](../../Tests/LingvaKitTests/IntegratedReadConfigurationTests.swift). Distinguish the base pronunciation from the past. Preserve the distinction between past and past participle even where pronunciation is identical. Never select a grammatical use from spelling or pronunciation alone.
- Exercise stale or foreign targets, repeated positions, alternatives, exceptions and insufficient context. Preserve [explicit silence versus missing alignment](../lingvakit/spelling-alignment.md), [Arabic direction and marks](../../Tests/LingvaKitTests/WritingArabicTests.swift), Unicode segmentation and existing direct-link behavior.

## Verification and integration

Each developer owns dedicated tests, a separate guide and a runnable public Swift example. Use `SavedWholeForms`, `MixedAgreement`, `MultiwordExpressions` and `ReadingSpelling` respectively. Keep the new checks for Developers 2–4 as explicit in-memory operations. Preserve old public function references and frozen inputs. Follow the [completion checks](toolkit-implementation-roadmap.md#completion-checks) using build paths inside the assigned worktree. Leave shared indexes, project records and the package manifest to the lead.

Follow the [review workflow](project-manager-handoff.md#review-and-reporting). Freeze each submission, address findings directly with the reviewer and send one completion report after clearance. The lead will compare the reviewed hashes, update guide indexes, run the combined suite and exercise agreement and spelling with reopened coverage. Integration commits require separate manual approval.
