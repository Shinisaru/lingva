# I04 · LingvaKit acceptance decision

**Accepted under R29 on 30 December 2026.** The Product Manager accepted the Swift modeling toolkit at `2784d49` on `develop`, with configuration schema 33. All 33 toolkit tasks are complete. I01 passed. The independent software and linguistic reviewers cleared the same revision after the three corrections. The Product Manager accepted the observed reload time for the measured workload.

**Accepted scope.** A caller can supply a description, ask what it supports and why, change it, save it and recover the same distinctions. The caller must supply analyses. An incomplete draft can be valid to save. Completing a language through a guided interview remains a separate [authoring milestone](toolkit-implementation-roadmap.md#separate-authoring-workstream).

## Two examples to inspect

| Example | What it demonstrates |
| --- | --- |
| [English varieties](../lingvakit/samples/english-varieties.json) · schema 33 | In *Could you give it up?*, the word *it* stays the object of *give up*. The sentence can ask about ability or make a request. The sample contains the **revised** descriptions. The two varieties share the label *English*, keep different rules and can be saved separately with both paths to their common ancestor. |
| [Basque readings](../lingvakit/samples/basque-readings.json) · schema 30 | One sentence retains two interpretations. In one, the woman sees the men. In the other, the man sees the women. Reversing the declaration order preserves both. The [independent replay](toolkit-review/Acceptance.swift) changes the evidence for one argument at a time and checks that only the corresponding comparison fails. |

These are small examples with illustrative sound positions. The English usage rules and family graph are invented test data. The [source and analysis for the Basque example](toolkit-review/report.md#i03--grammatical-queries-on-whole-words) distinguish the published contrast from synthetic controls. The examples demonstrate preservation and validation of supplied analyses. They make no claim of automatic interpretation or complete coverage of either language.

## Scope and evidence

The [requirements](requirements.md#approved-scope-from-the-project-owner) define the scope. The [33 tasks](toolkit-implementation-roadmap.md#delivery-order) concluded with I04. The links below identify reproducible checks. Run the package suite for the linked tests and the [public examples](../lingvakit/README.md#run-the-examples) for the corresponding API calls.

| Requirement and tasks | Demonstrated behavior | Evidence and limits |
| --- | --- | --- |
| R1–R4 · B01–B03 | Swift 6 library with no app or transport dependency. Supplied spoken and written descriptions, independent language example and public-client controls. | [Package](../../Package.swift), [baseline](toolkit-baseline-coverage.md), [compatibility contract](toolkit-compatibility-brief.md). The native app was cancelled. Sign languages and iOS are outside scope. |
| R5 · I01–I02 | One or several varieties, local identities, optional shared alias, typed relations, named families with multiple parents, export and conflict detection. | [Saved families](../../Tests/LingvaKitTests/SavedFamiliesTests.swift), [split and reassemble](toolkit-review/Collection.swift). Related varieties supply their own rules. |
| R6–R10, R13–R15, R19, R21, R25, R31 | Segment inventories, syllables, classes, local and nonlocal constraints, syllabification, weight, stress and rule diagnostics. | [Word phonology](../lingvakit/word-phonology.md), [syllabification](../../Tests/LingvaKitTests/SyllabificationTests.swift), [nonlocal constraints](../../Tests/LingvaKitTests/NonlocalPhonotacticsTests.swift), [stress](../../Tests/LingvaKitTests/GeneralStressTests.swift). Phonetics is limited to the supported realizations. |
| R12, R16–R18, R20, R22–R24, R26 | Tone and mora links, variants, segment correspondence, phrasing, intonation, cross-word effects and connected speech. | [Phrase phonology](../lingvakit/phrase-phonology.md), [lexical tone](../../Tests/LingvaKitTests/LexicalToneTests.swift), [sequence prosody](../../Tests/LingvaKitTests/SequenceProsodyTests.swift), [Welsh handoff](../../Tests/LingvaKitTests/PreparedReadingPhonologyTests.swift), [connected speech](../../Tests/LingvaKitTests/ConnectedSpeechTests.swift). Requires the relevant context and authored analyses. |
| R36 · C01–C04 | 34 categories, 160 values, local choices, refinements, namespaced extensions and reusable grammatical rules. | [Catalog revision](../../Tests/LingvaKitTests/GrammaticalCatalogRevisionTests.swift), [extensions](../../Tests/LingvaKitTests/GrammaticalCatalogExtensionTests.swift), [saved rules](../lingvakit/examples/SavedFeatureRules.swift). Local mapping is optional. Linguistic review verifies real-world attestation. |
| R35 · M01–M05 | Unrecorded, known with form unknown, and unavailable combinations remain distinct. Rules, zero expression, additional and replacement forms and one direct derivational base survive reload. | [Saved morphology](../lingvakit/saved-morphology.md), [exception tests](../../Tests/LingvaKitTests/RealizationExceptionTests.swift), [derivation](../lingvakit/derivations.md). Detailed realization checks require spans. [Compounding](toolkit-implementation-roadmap.md#compounding-follow-up) is separate. |
| R27, R35 · F01–F03 | Whole words and segmented material coexist. On a whole word, adding only plural can leave one possible form without selecting it or assuming case. | [Coverage](../../Tests/LingvaKitTests/CoverageStorageTests.swift), [queries](../lingvakit/whole-form-queries.md). Detailed projection still requires segmentation. |
| R27 · S01–S03 | Phrase and clause patterns, overt membership, order and agreement. Missing evidence stays distinct from a contradiction. | [Saved constructions](../lingvakit/saved-constructions.md), [Hindi agreement](../../Tests/LingvaKitTests/ClauseAgreementTests.swift). The caller chooses the construction and supplies assignments. |
| R33 · E01–E04 | Word and expression senses, separated components, event roles across voice changes, unspecified actors, prohibition versus lack of obligation. | [Event tests](../../Tests/LingvaKitTests/EventMeaningTests.swift), [meaning](../lingvakit/saved-meanings.md), [scope](../lingvakit/saved-scope-and-acts.md). No general reasoning or world knowledge. |
| R34 · P01–P02 | Register, listener and referent politeness, one primary intent per clause or unknown. Context alone never selects intent. | [Usage](../lingvakit/saved-usage.md), [door question in memory](../lingvakit/examples/SpeechActs.swift), [GIVE UP question after reload](../lingvakit/examples/SavedScopeAndActs.swift). |
| R32 · W01–W03 | Letter groups, spelling alternatives, exceptions, silence and missing alignment on speech and reading links. | [Writing](../lingvakit/saved-spelling.md), [Arabic ambiguity](../../Tests/LingvaKitTests/WritingArabicTests.swift), [distinct uses of read](../../Tests/LingvaKitTests/IntegratedReadConfigurationTests.swift). Letter-based writing only. |
| R37 · L01–L02 | Follow an entry, spelling, reading or exact spoken sequence to linked forms, senses, expressions, spelling evidence and usage restrictions. | [Lookup](../lingvakit/dictionary-lookup.md), [expression links](../lingvakit/dictionary-expressions.md), [saved links](../lingvakit/saved-dictionary-usage.md). Context evaluation is explicit. |
| R4, R29 · I01–I04 | Create, save, reopen, inspect, revise and reject an invalid edit without losing the last valid file. Independent software and linguistic checks passed. | [Revision workflow](../lingvakit/integrated-saved-usage.md), [review and replay](toolkit-review/report.md#integration-follow-up). The Product Manager accepted the milestone. |

## File versions and compatibility

The [file guide](../lingvakit/README.md#configuration-files) describes versions 1–33. A flat collection uses the highest version required by its entries. A saved family hierarchy requires 33. The root version requires integer notation. Exact integral spellings such as `1.0` remain valid for the tested payload positions. Fractional positions fail even when ordinary numeric conversion would round them to an integer.

| First version | Stored addition |
| --- | --- |
| 24 | Integrated word, clause, reading and writing descriptions |
| 25 | Catalog usage and named grammatical rules |
| 26 | Paradigms, selections, realization rules, exceptions and derivation |
| 27–29 | Whole-form coverage in 27, construction patterns and assignments in 28, spelling evidence in 29 |
| 30–32 | Expressions and predicate bindings in 30, scope, speech acts and optional alias in 31, usage conditions and contexts in 32 |
| 33 | Family hierarchy and explicit label associations |

The reviewed build passed 1,001 package tests, 139 external client tests, Release and 48 guide programs on Apple Swift 6.4.4. Earlier API references, the frozen B02 files and eight diagnostic controls, and B03 ownership checks passed. I02 independently reproduced 12 byte-stable examples spanning versions 23–33 and 38 standalone entry round trips. These are development fixtures. The counts do not imply a deployed file base or exhaustive testing of every historical format. See the [version tests](../../Tests/LingvaKitTests/Schema33CompatibilityTests.swift) and [fixture tests](../../Tests/LingvaKitTests/LegacyConfigurationCompatibilityTests.swift).

## Disposition of findings

| Finding | Disposition |
| --- | --- |
| Fractional positions could round silently or lose the location of the error | **Resolved.** The [numeric regression](../../Tests/LingvaKitTests/PayloadIntegerValidationTests.swift) and both independent builds passed. All 159 invalid numeric tokens in the broader sweep identified their fields. Ambiguous broken JSON can still produce a document-level error. |
| Partial forms repeatedly searched equivalent choices | **Resolved.** The same reviewer's 15-choice example went from 438.03 ms to 0.802 ms median. [Tests](../../Tests/LingvaKitTests/PartialBundleValidationTests.swift) preserve valid alternatives and diagnostics. Distinct possibilities may still require substantial search. |
| Whole words could not answer feature and paradigm queries | **Resolved.** [I03](toolkit-review/Acceptance.swift) passed all 16 combinations of whole and detailed coverage across both declaration orders. Each build passed 179 byte-stable round trips and 2,752 agreement comparisons. The caller supplies the comparison to perform. |
| Large-file reload | **Accepted for this workload.** The 19,128,494-byte synthetic collection had 2,048 entries and 2,048 readings per variety. Integrated median reload took 3.28 s. I02 measured 3.27 s. The [profile](../../Benchmarks/ReloadProfile.md) found repeated vocabulary lookups. No optimization is required for R29. This is neither a time guarantee nor a general file-size limit. |
| Malformed benchmark argument | **Deferred tooling issue.** The [memory runner](../../Benchmarks/sample-memory.sh) may interpret `3::7:2` as `3:7:2`. Published runs used well-formed arguments. The configuration reader is unaffected. |

## What remains separate

- **R11 and the finalization clause of R35.** A valid draft may still lack required forms. The [completeness tests](../../Tests/LingvaKitTests/AuthoringCompletenessBaselineTests.swift) demonstrate this boundary. A01–A03 cover the questionnaire, required answers, correction flow, MCP adapter and live trial. Finalization must require every relevant use to have a regular pattern, supplied form or explicit unavailability.
- **R28 and R30.** Vocabulary sourcing, transformations between related varieties, generation and English translation remain deferred. The next design discussion can now begin. Model selection and implementation remain open.
