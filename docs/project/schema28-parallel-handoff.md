# Schema 28, expressions, event meaning and dictionary lookup

**The Product Manager approved option A for both decisions on 2026-12-30.** Keep each pattern selection with its own sentence interpretation. Start dictionary lookup now using existing records. All four branches start from one planning commit with package baseline `577afaf`. Only Developer 1 changes storage. Each assignment can be tested using this baseline alone.

[Decisions D48–D51](architecture.md#decision-register) · [Roadmap](toolkit-implementation-roadmap.md#parallel-assignments-for-schema-28) · [Review and reporting](project-manager-handoff.md#review-and-reporting)

## Developer 1 · S03 sentence pattern storage

Own [configuration and versioning](../../LingvaKit/Models/Language/Configuration/), the core clause and construction records needed for storage, and dedicated tests. Preserve existing public constructors, method references and validation behavior. Start with [pattern declarations](../lingvakit/construction-declarations.md), [assignments](../lingvakit/construction-checks.md) and [mixed agreement](../lingvakit/mixed-agreement.md).

- Save reusable phrase and clause patterns once per variety. Store each selected clause pattern ID and assignment with the clause interpretation it describes. Preserve nested phrase assignments, order alternatives, unexpressed arguments and incomplete evidence. Never identify an interpretation by the prepared reading ID alone or by its current array offset.
- Reopen two interpretations sharing a prepared reading and local clause IDs. Reverse their order and verify each retains its own selections. Check a variety with reused local IDs. Reject dangling references with the owning variety and indexed field, including a damaged nested assignment.
- Revalidate structure on construction and load. Recompute order and agreement separately, retaining well-formed examples such as *she runs* and *she run* with different agreement results. Preserve both the pattern's agreement reference and the clause's selection. Demonstrate any discrepancy explicitly and retain the current clause-based agreement check. Do not silently rewrite either selection. Recheck [Hindi controller and default cases](../../Tests/LingvaKitTests/ClauseAgreementTests.swift).
- Require schema 28 only for the new records. Preserve prior minima and v23–27 bytes. Exercise direct entry coding, unknown and duplicate keys, older headers even with null fields, mixed collections and splits, repeated saves, refusal by the v27 reader and last-good-file preservation on failure. Use the [v27 controls](../../Tests/LingvaKitTests/Schema27CompatibilityTests.swift). Keep the inherited fractional header issue separate.

## Developer 2 · E01 mixed expression uses

Own [expression resolution](../../LingvaKit/Models/Grammar/ClauseStructure+MultiwordExpressions.swift) and dedicated expression extensions. Use the existing [validated reading evidence](../../LingvaKit/Models/Grammar/ClauseStructure+Validation.swift) and [mixed checks](../lingvakit/mixed-agreement.md). Preserve the detailed API for Developer 3 and existing callers.

- Extend [explicit expression uses](../lingvakit/multiword-expressions.md) to words with whole-form coverage alongside segmented words. Validate the coverage before using it as evidence of spoken membership. Reuse existing occurrence identities, including words in nested phrases.
- Resolve *she gave it up* with a whole *gave*. Preserve the past form of GIVE, the selected sense of GIVE UP and the separate argument *it*. Exercise the existing order and agreement operations on the same input with caller-supplied patterns. Keep their results independent of the expression selection.
- Compare detailed and mixed controls. Test repeated word forms, an uncovered or overlapping position, a component outside the clause, a foreign sense, and two interpretations sharing IDs. A match of words alone selects no expression. Use [existing expression tests](../../Tests/LingvaKitTests/MultiwordExpressionTests.swift) and [saved coverage](../lingvakit/saved-whole-forms.md). No schema 28 dependency.

## Developer 3 · E02 event meaning

Own new dedicated event-meaning files in [grammar](../../LingvaKit/Models/Grammar/). Use the existing [clause events, roles, participants and arguments](../../LingvaKit/Models/Grammar/ClauseReading.swift) and detailed expression resolver unchanged. Supply the new bindings in memory.

- Associate a supplied event with an explicitly selected sense of its predicate word or an explicitly resolved expression use in that clause. Make the sense, roles, participants and argument links inspectable. Keep every reference local to the supplied interpretation. Do not choose a sense or infer an actor from subject position.
- In *the child opened the door* and *the door was opened by the child*, show the same actor and affected participant despite different grammatical relations. In *the door was opened*, leave the actor unspecified. Distinguish that case from a known participant with no spoken argument. A role swap must change the inspected meaning.
- Test the selected GIVE UP sense on a detailed reading, unknown or foreign senses, an argument from another clause, and two interpretations reusing a prepared reading and event IDs. Reject broken references at the authored field. Keep mixed expression integration, negation, obligation and storage for later work.

## Developer 4 · L01–L02 dictionary lookup

Own new read-only dictionary files and extensions over the existing [language description](../../LingvaKit/Models/Language/Configuration/LanguageDescription.swift), [lexical entries](../../LingvaKit/Models/Grammar/WordEntry.swift) and [writing links](../../LingvaKit/Models/Writing/WritingDescription.swift). Place new files outside configuration. Use the baseline records without changing their definitions.

- Inspect entries by ID, including senses, forms, cells, available variants, [derivations](../lingvakit/derivations.md) and spelling evidence. Distinguish an unknown entry from one with no recorded uses. Follow WRITE to *wrote* and WRITER. Separate a direct form spelling from a sentence containing the form.
- Query spelling and spoken sequences through explicit links and lexical references. Return evidence for each match in a documented deterministic order. Retain all alternatives and distinguish selected senses from candidates. A shared sound or local ID cannot import another entry's senses. An unlinked spelling supplies no lexical meaning.
- For [*read*](../../Tests/LingvaKitTests/IntegratedReadConfigurationTests.swift), return three grammatical uses by spelling and two by the shared past pronunciation. Preserve [Arabic alternatives](../../Tests/LingvaKitTests/WritingArabicTests.swift), repeated occurrences and variety scope. Compare results with a direct scan before and after reload.
- Later work will add usage conditions and stored expression links. Keep the postponed shared concept list, automatic analysis and vocabulary generation outside this assignment.

## Verification and integration

Each developer owns dedicated tests and a separate guide with a runnable Swift example. Use `SavedConstructions`, `MixedExpressions`, `EventMeaning` and `DictionaryLookup`, respectively. Keep the package manifest, shared indexes and project records with the lead. Follow the [completion checks](toolkit-implementation-roadmap.md#completion-checks) with caches and build outputs inside the assigned worktree. Preserve frozen inputs.

Submit directly for independent review, resolve findings and send one completion report after clearance. The lead will verify hashes, run the combined suite, check lookup and mixed expression uses on reopened interpretations, and confirm the detailed event client still works. Each integration commit requires separate manual approval.
