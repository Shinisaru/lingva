# Schema 29, mixed events, scope and politeness

**Approved by the Product Manager on 2026-12-30.** Option A for spelling saves rules, exceptions and correspondences together. Option B for pragmatics starts with register and politeness. Speech acts remain in P02. All four branches start from one planning commit on package baseline `a387072`. Only Developer 1 changes storage.

[Decisions D52–D55](architecture.md#decision-register) · [Roadmap](toolkit-implementation-roadmap.md#parallel-assignments-for-schema-29) · [Review and reporting](project-manager-handoff.md#review-and-reporting)

## Developer 1 · W03 spelling storage

Own the [writing models](../../LingvaKit/Models/Writing/), [configuration and versioning](../../LingvaKit/Models/Language/Configuration/) and dedicated compatibility tests. Start from the [writing records](../../LingvaKit/Models/Language/Configuration/LanguageDescription+WritingRecords.swift) and [schema 28 controls](../../Tests/LingvaKitTests/Schema28CompatibilityTests.swift).

- Save authored [conventions](../lingvakit/spelling-conventions.md) in the variety’s writing description. Preserve writing system, entry restrictions, feature conditions, ordered alternatives and scoped exceptions. Validate all stored exception links, including reading-only links outside the first reading. Preserve writing-only clients that supply context at check time.
- Save [direct alignments](../lingvakit/spelling-alignment.md) and [reading alignments](../lingvakit/reading-spelling.md) with their explicit targets. A link can have both targets. For a reading, retain the grammatical word occurrence as well as the link. Resolve the registered reading and its coverage on load. Preserve omitted speech IDs, partial alignments, repeated positions and explicitly silent units.
- Recheck authored evidence on construction and load. Recompute results from stored evidence and supplied context. Ad hoc checks stay transient, including the [existing round-trip control](../../Tests/LingvaKitTests/SpellingAlignmentTests.swift). Reopen the three uses of *read*, distinguish silence from missing alignment in *knee*, and check *cats*, *buses*, an exception, two words on one link and Arabic marks. Preserve a well-formed example that conflicts with a rule.
- Require schema 29 only for new records. Preserve v23–28 bytes, earlier minima, old function references and direct entry coding. Test single, mixed and split files, repeated saves, unknown and duplicate keys, older headers even with null fields, v28 reader refusal and failed-write safety. Damage an exception, word target, range and repeated position. Reject fractional, overflowing and out-of-bounds indices at the owning variety and indexed field. The inherited fractional header issue stays separate.

## Developer 2 · E02 mixed event meaning

Own [event resolution](../../LingvaKit/Models/Grammar/ClauseStructure+EventMeaning.swift) and dedicated mixed-event extensions. Use the existing [mixed expression resolver](../lingvakit/mixed-expressions.md) and whole-form validation. Keep [EventMeaning](../../LingvaKit/Models/Grammar/EventMeaning.swift) and the detailed resolver contract stable for Developer 3.

- Allow explicit word and expression sense bindings on a clause reading with detailed and whole words. Validate coverage before resolving predicates, including calls with no supplied expression. Use one interpretation’s events, arguments and participants throughout.
- In *she gave it up*, supply whole *gave*, select GIVE UP’s ‘abandon’ sense and keep GIVE’s past cell and the separate object *it*. Reopen a schema 28 interpretation and supply the bindings again. Compare detailed and mixed controls, including an ordinary word predicate and active and passive roles.
- Preserve the distinction between an unspecified actor and a known participant with no spoken argument. Test repeated occurrences, foreign senses, incorrect clause or use IDs, overlapping and missing coverage and reused IDs in different interpretations. Keep scope and storage separate.

## Developer 3 · E03 negation and obligation

Own new dedicated scope files under [grammar](../../LingvaKit/Models/Grammar/). Use the existing [detailed event resolver](../lingvakit/event-meaning.md) unchanged. No dependency on the mixed-event work.

- Represent how negation and obligation apply to a supplied event or to one another. Keep the chosen nesting inspectable within the supplied interpretation. Preserve explicit alternatives and distinguish an unspecified scope from a known analysis.
- In the obligation readings of *you must not leave* and *you don’t have to leave*, the first prohibits leaving and the second removes the requirement to leave. Test obligation over negation and negation over obligation respectively. Neither determines what happened. [British Council, permission and obligation](https://learnenglish.britishcouncil.org/free-resources/grammar/b1-b2/modals-permission-obligation)
- Test a bare event, each operator alone, both orders, alternatives and missing evidence. Reject missing operands in an explicitly supplied structure, foreign references and cycles at the responsible edge. Check repeated local IDs across interpretations and deep valid and invalid inputs. Leave automatic interpretation, mixed scope integration and saving meanings to later work.

## Developer 4 · P01 register and politeness

Own new dedicated usage files under [grammar](../../LingvaKit/Models/Grammar/). Use current [entries and forms](../../LingvaKit/Models/Grammar/WordEntry.swift) and [clause participants](../../LingvaKit/Models/Grammar/ClauseReading.swift). Keep usage conditions and the supplied context for one occurrence separate. Use local categories for the variety and keep language-specific assumptions in fixtures.

- Check a selected entry or form against explicitly supplied register and politeness evidence. Preserve the relevant speaker, addressee and person discussed where known. Make each target and reason inspectable. Distinguish a known conflict from missing required context. Reject foreign participants at the authored field.
- **German address.** In the reviewed example, familiar *du* addresses one person and familiar *ihr* several. Polite *Sie* can address one or several. Test both contexts and an unspecified count. Agreement alone cannot settle the number addressed. [Helmbrecht, WALS chapter 45, §1](https://wals.info/chapter/45)
- **Japanese honorifics.** The linguist reviewed these constructed verb contrasts for ‘eat’ using [Pizziconi, §3.2, tables 3.1–3.2](https://soas-repository.worktribe.com/OutputFile/358549#page=4). Select the sense ‘eat’ explicitly. [Japan’s Agency for Cultural Affairs, p. 8](https://www.bunka.go.jp/seisaku/kokugo_nihongo/kyoiku/seikatsusha/h24_nihongo_program_a/pdf/a_43.pdf#page=8) also illustrates the polite forms. Keep a third-person eater and a different listener fixed. The table records only the positive markings supplied on the verb.

| Verb | Politeness toward listener | Honorific for eater |
| --- | --- | --- |
| 食べる (*taberu*) | Unmarked | Unmarked |
| 食べます (*tabemasu*) | Marked | Unmarked |
| 召し上がる (*meshiagaru*) | Unmarked | Marked |
| 召し上がります (*meshiagarimasu*) | Marked | Marked |

Keep these two roles distinguishable even if one person fills both. An unmarked form alone establishes no negative judgment. Test a register condition independently from honorific targeting. Avoid a universal ranking of people or a rule that guesses social relationships. Speech acts, usage storage and dictionary integration follow separately.

## Verification and integration

Each developer owns dedicated tests and a separate guide with one runnable public Swift example. Use `SavedSpelling`, `MixedEvents`, `MeaningScope` and `RegisterPoliteness`, respectively. Keep the package manifest, shared guides and indexes, project records and other assignments’ sources untouched. Follow the [completion checks](toolkit-implementation-roadmap.md#completion-checks) with caches and build paths inside the assigned worktree.

Submit directly for independent review, resolve findings and send one completion report after clearance. The lead will compare hashes, run the combined suite, recheck spelling on reopened mixed readings and verify the detailed event, scope and usage clients together. Each integration commit requires separate manual approval.
