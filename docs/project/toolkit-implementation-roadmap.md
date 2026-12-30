# LingvaKit implementation roadmap through toolkit acceptance

**Developer handoff · package baseline `develop` at `8b668e8` plus D27 and R35.** Two linguists and two Swift architects contributed the linguistic analyses, Swift design options and compatibility checks. The Product Manager owns scope, consequential design choices and acceptance. The [stabilization round](#parallel-stabilization-assignments) is integrated. I01 passed and the independent reviewers cleared I02 and I03 on `2784d49`. The Product Manager accepted the [I04 delivery](toolkit-acceptance.md) under R29 on 30 December 2026. All 33 toolkit tasks are complete.

**Finish line.** A Swift caller can describe a variety, check its authored forms and readings against reusable rules, inspect the evidence, save and reopen the description, and get the same answers. A reviewer can identify where the evidence is incomplete or contradictory. The accepted scope ends with the Swift modeling toolkit.

[Approved requirements](requirements.md#approved-scope-from-the-project-owner) · [Decisions D22–D71](architecture.md#decision-register) · [Existing evidence](status.md) · [Public grammar guide](../lingvakit/grammar.md)

## Delivery order

| Batch | Handoff | What the developer should be able to demonstrate |
| --- | --- | --- |
| [0](#0-baseline-and-contracts) | Baseline and contracts | Reproduce accepted behavior and freeze example outcomes before extending it. |
| [1](#1-grammatical-categories) | Grammatical categories | Describe two different number systems and share local values between word and clause checks. |
| [2](#2-lexemes-and-word-forms) | Lexemes and word forms | Explain why a supplied form fits a paradigm, including irregular forms and variants. |
| [3](#3-whole-forms-in-readings) | Whole forms in readings | Use an unanalyzed word in a sentence and save it without inventing internal structure. |
| [4](#4-phrases-and-clauses) | Phrases and clauses | Check a selected construction, order, arguments and agreement together. |
| [5](#5-expressions-and-meaning) | Expressions and meaning | Preserve a discontinuous expression, participants and the scope of negation. |
| [6](#6-pragmatics) | Pragmatics | Distinguish usage, honorific targets, sentence form and communicative intent. |
| [7](#7-letter-based-writing) | Letter-based writing | Explain a spelling and its correspondences, including ambiguity and silence. |
| [8](#8-dictionary-inspection) | Dictionary inspection | Find all authored associations in either direction without losing alternatives. |
| [9](#9-integrated-acceptance) | Integrated acceptance | Reopen a complete description and pass independent linguistic and software checks. |

The 33 toolkit tasks lead to I04. The three A-series tasks cover the separate authoring pilot. Use the table order for one developer in this checkout. The **Needs** column gives the actual prerequisites. Full writing integration needs batch 3. See the [approved parallel work](#independent-assignments-during-m05). Derivation and whole-form work can proceed independently once paradigms exist. Set aside the independent language example in batch 0. Keep it out of implementation fixtures until batch 9.

**Boundary.** D27/R35 approve lexeme-based morphology. D28–D29 and R36 approve the grammatical catalog and its identity rules. The existing supplied-description model is accepted. D30 and D31 approve the [C02 Swift API](catalog-swift-proposal.md) and [C03 feature checks](feature-checks-proposal.md). D32 approves [C04 persistence](catalog-persistence-proposal.md). D33 approves [M01 paradigm cells](paradigm-cells-proposal.md). D34 approves [M02 realization rules](realization-rules-proposal.md). D35 approves [M03 additional and replacement forms](realization-exceptions-proposal.md). D36 approves [M04 single-base derivation](derivation-proposal.md). D37–D39 approve F01–F02, the S01 declarations and W01–W02 direct speech work. D40–D43 approve M05 and the in-memory portions of F03, S02 and W03. D44–D47 approve F03 storage and independent in-memory work on S02–S03, E01 and W01–W03. D48–D51 approve S03 storage, E01 mixed uses, detailed E02 event meaning and the independent part of L01–L02. D52–D55 approve W03 storage, mixed E02, detailed E03 and in-memory P01. D56–D59 approve E04 expression and event storage, mixed E03, in-memory P02 and dictionary spelling evidence. D60–D63 approve combined scope and speech act storage, reusable usage restrictions, family identity and parent links, and dictionary expression lookup. D64 allows a single optional language alias. D65–D67 approve usage storage, family splits and conflict handling. The [schema 32 round](#parallel-assignments-for-schema-32) also starts the I01 client and dictionary usage inspection. D68–D69 approve hierarchy storage and automatic dictionary access to saved links. The [schema 33 round](#parallel-assignments-for-schema-33) also extends I01 and prepares performance evidence. D70–D71 approve strict schema version notation and automatic reuse of saved indexes in the [stabilization round](#parallel-stabilization-assignments). Later implementation contracts and sequencing remain proposals. Preserve the existing phonology under R31. Leave generation, automatic analysis, translation and profiles, vocabulary sourcing, derived-variety transformations and borrowing history out of these tasks. The [questionnaire](#separate-authoring-workstream) has a separate scheduling decision. No native app work.

## How to hand off a task

The Swift developer owns each implementation task unless the row names another owner. Give the developer one ID, its prerequisites, the batch's code pointers, approved decisions and expected checks. The lead supplies an example and a failing or incomplete control reviewed with a linguist. For design tasks the output is a decision brief with example inputs, expected results, alternatives and compatibility impact. For implementation tasks the output is a small reviewable diff with tests and a public usage example. Apply the [completion checks](#completion-checks) to each batch.

**First Swift assignment for Developer 2**

> Take B02 only. Read project status, the working agreement and batch 0. Use the root package. Preserve pending documentation. Exercise the unmodified public library from a separate Swift 6 client and record reproducible commands, file versions, diagnostics and the baseline results under `.build/toolkit-baseline/`. Include old initializer references and at least one invalid word or reading link. Report any mismatch before changing behavior. Return the evidence and a list of fixtures to retain for B03. Leave package sources and Git history untouched.

**Decision points.** Each batch below identifies the choice to settle before the affected code. The recommendation supplies a concrete planning assumption. Record approved architecture once in [the register](architecture.md#decision-register) and changes to scope in [requirements](requirements.md). Escalate breaking changes, dependencies and irreversible actions separately. No task authorizes a commit.

**Common behavior.** Report invalid structure and broken references at their authored fields. For well-formed examples distinguish a match, conflict, insufficient evidence and a rule outside its scope. Keep original and effective outcomes when an exception applies. Preserve existing throwing validation and query behavior. Omission, an explicitly unknown value, an inapplicable category, a zero exponent and an unrecorded expression make different claims. A spelling, pronunciation or gloss never establishes identity by itself.

## 0. Baseline and contracts

[Package](../../Package.swift) · [Configuration](../../LingvaKit/Models/Language/Configuration/) · [Tests](../../Tests/LingvaKitTests/) · [Working agreement](../../AGENTS.md)

| ID | Needs | Owner and work | Exit evidence |
| --- | --- | --- | --- |
| B01 | — | Lead and linguist. Map R1, R3–R5, R20, R27 and R29–R35 to existing tests, new tasks and explicit exclusions. Independently reserve a documented language example that challenges at least two domains. | Coverage matrix names an observable result and control for each in-scope domain. Record source and expected answers for the reserved case separately before implementation. R30 stays deferred. |
| B02 | — | Swift developer. Reproduce the baseline and capture a small legacy client and configuration corpus. Include the six guide programs, a pre-description file, v24, a mixed collection and malformed references. | Report actual toolchain, revision, commands and results. Compare with the recorded 548 tests at `1472b01`. Explain any difference. Keep the original inputs for subsequent runs. |
| B03 | B01, B02 | Lead and Swift developer. Review ownership, public entry points and schema policy. Trace a value from a form to an occurrence, a clause, writing and back through decoding. | Supply a before/after Swift call and file sketch for the first change. Show how two varieties can reuse IDs, how old callers compile, and how the writer selects the oldest sufficient schema. |

**Compatibility proposal.** Retain the single Swift 6 library, current platform and dependencies. Prefer additive records and named factories where changing an initializer would break callers holding a function reference. Keep variety IDs above entries, entry-local senses and forms, reading-local word and morpheme occurrences, and clause-local arguments. Sharing a prepared reading does not identify a unique clause interpretation.

## 1. Grammatical categories

[Grammar.swift](../../LingvaKit/Models/Grammar/Grammar.swift) · [Feature validation](../../LingvaKit/Models/Grammar/Grammar+FeatureValidation.swift) · [Grammar records](../../LingvaKit/Models/Language/Configuration/LanguageDescription+GrammarRecords.swift)

**Approved direction.** Apply [D28–D32](architecture.md#decision-register) under [R36](requirements.md#approved-scope-from-the-project-owner). The Product Manager approved the [C01b inventory](catalog-research.md). C01a covers how a variety identifies the role of each selection, including two uses of number on the same word. Use the examples below to check how varieties refine values without changing the catalog. Morphology relates values to forms and syntax constrains those values across occurrences.

| Supplied example | Expected result |
| --- | --- |
| English *we* | In this profile no clusivity value is required. The pronoun alone leaves inclusion of the listener open. |
| Lavukaleve *el* and *mel* | Both refer to two people. The first excludes the listener and the second includes the listener. |
| Lavukaleve *e* and *me* | Both refer to more than two people, with the same exclusion versus inclusion contrast. |
| A dual bundle with no selected form or clusivity evidence | Unresolved where the local pattern requires clusivity. An explicit exclusive assignment to *mel* conflicts. |

Source for the contrast and the dual suffix is [Cysouw, WALS chapter 39, §1.5, example 4](https://wals.info/chapter/39). The English and Lavukaleve profiles need not assign the same range to a value labeled “plural.”

| ID | Needs | Work | Exit evidence |
| --- | --- | --- | --- |
| C01 | B01 | Complete. The approved C01b inventory and [C01a briefs](#c01a-design-briefs) define the catalog and its uses. | Both briefs cleared independent review. D29 records the two decisions for C02. |
| C02 | B03, C01 | Complete. [Catalog and local usage](catalog-swift-proposal.md#developer-handoff) preserve `Grammar.categories` and support documented extensions and local refinements. See the [public example](../lingvakit/examples/CatalogUsage.swift). | Existing local IDs survive. Reject duplicate declarations and broken references. A local refinement leaves the shared definition and other varieties unchanged. A shared label never licenses a foreign value. |
| C03 | C02 | Complete. [Scoped feature checks](feature-checks-proposal.md) preserve form and occurrence evidence and distinguish values from expression. | Exercise all four rows above, contradictory assertions, an out-of-scope rule and explicit inapplicability. Apply the same checks to built-in and extended categories. Existing exact morpheme bundles still require joint compatibility. |
| C04 | C03 | Complete. [Schema 25](catalog-persistence-proposal.md) stores named feature rules and catalog usage independently. See the [public example](../lingvakit/examples/SavedFeatureRules.swift). | Reopen two varieties with overlapping IDs, repeat the checks, verify diagnostics and preserve legacy bytes. [Integration evidence](status.md) |

### Independent assignments during C04

The four assignments started from `89379e2` with package baseline `7548d4e` and the [legacy compatibility tests](../../Tests/LingvaKitTests/LegacyConfigurationCompatibilityTests.swift). The preparation work leaves M01 and the full W01 audit open.

| Developer | Assignment | Independent deliverable |
| --- | --- | --- |
| 1 | [M01 preparation](lexeme-form-baseline.md) | Add public API regression tests for existing entry and form identity, ambiguous or irregular forms, variants and conflicting features. Document the gaps for paradigm cells. Leave M01 implementation and API decisions for its planned milestone. |
| 2 | [C04 implementation](../../Tests/LingvaKitTests/GrammarPersistenceTests.swift) | Own the [complete C04 handoff](catalog-persistence-proposal.md#developer-handoff), including the Swift domain changes, configuration, integration tests and guide. |
| 3 | [Catalog revision 1](../../Tests/LingvaKitTests/GrammaticalCatalogRevisionTests.swift) | Preserve a reviewable, fixed reference for revision 1. Test definitions, labels, ordered evidence links and source records as well as all IDs. Demonstrate that changing a meaning or citation without changing the ID fails. Use the existing public catalog. |
| 4 | [W01 preparation](spelling-coverage-baseline.md) | Exercise existing spelling and reading links, spelling alternatives, multigraphs, silent and repeated letters and writing-only configurations. Add tests and record which claims are representable. Leave whole-form integration and new alignment APIs for their scheduled milestones. |

### C01a design briefs

Both briefs build on the approved inventory and the [B03 compatibility brief](toolkit-compatibility-brief.md). C02 introduced the Swift API and C04 added persistence.

| Owner | Deliverable | Review checks |
| --- | --- | --- |
| Developer 1 | [Catalog definitions and identity](catalog-definitions-contract.md). Describe how shared categories, scoped values, sources and documented extensions are identified. | Account for 34 categories and 160 distinct category–value pairs. Preserve equal value names across categories. Demonstrate a documented extension and the unsupported-category control. |
| Developer 2 | [Language selections and usage](catalog-usage-contract.md). Describe how existing local IDs select and refine shared definitions and how a word identifies what each value describes. | Test the pronoun contrasts above on paper. Preserve both numbers in Hungarian “their dog”, reject incompatible numbers for the same owner group, and preserve the interpretation of legacy descriptions. |

## 2. Lexemes and word forms

[WordEntry](../../LingvaKit/Models/Grammar/WordEntry.swift) · [WordForm](../../LingvaKit/Models/Grammar/WordForm.swift) · [Existing order rules](../../LingvaKit/Models/Grammar/WordStructure+Patterns.swift) · [Word tests](../../Tests/LingvaKitTests/WordStructureTests.swift)

**Approved direction.** Apply [D27 and D33–D36](architecture.md#decision-register) under [R35](requirements.md#approved-scope-from-the-project-owner). The [M01 contract](paradigm-cells-proposal.md) distinguishes three states for missing forms. The [M02 contract](realization-rules-proposal.md) checks explicitly linked markers. The [M03 contract](realization-exceptions-proposal.md) applies exceptions to those checks within a variety. The [M04 decision](derivation-proposal.md) covers single-base derivation. M05 covers saving morphology.

| ID | Needs | Work | Exit evidence |
| --- | --- | --- | --- |
| M01 | C04 | [Integrated](paradigm-cells-proposal.md#swift-api-and-developer-handoff). Define and inspect cells, feature bundles and links to known forms. Allow explicit cell selection on a use. Check the combined evidence on each link. | *Mouse/mice* and *go/went* each belong to one lexeme. Singular and plural *sheep* can share a form ID. Without a selected cell or decisive features, the cell stays unresolved. Past and participle *read* retain separate uses. Allow coexisting variants. Reject a foreign form and a contradictory bundle. |
| M02 | M01 | [Integrated](realization-rules-proposal.md#swift-handoff). Describe a reusable realization pattern with local applicability, expected evidence and rule identity. Compare supplied forms to that evidence independently of morpheme order. | One pattern checks plural *cats* and *hats* in the illustrative profile. A second checks the dual *-l* in both Lavukaleve pairs. A deliberately wrong exponent conflicts, omitted evidence stays unresolved, and unrelated cells fall outside scope. |
| M03 | M02 | Apply the [approved checks](realization-exceptions-proposal.md#swift-handoff) to the selected entry, cell, rule and form within one variety. [Swift example](../lingvakit/examples/RealizationExceptions.swift) Return the base result, effective result and contributing IDs. | A supplied irregular replacement blocks the ordinary candidate only in that cell. An additional variant keeps both. Incomplete declarations neither license forms nor block ordinary choices. Recheck Turkish ordering. Existing order exceptions depend on recorded morphemes, so keep their behavior separate. |
| M04 | M01 | Apply [single-base derivation](derivation-proposal.md#decision-for-m04). Query direct links in both directions. Allow chains and multiple derivatives of a base. | *Wrote* remains a form of WRITE. WRITER is a distinct entry derived from WRITE. Reject missing endpoints, duplicate links, a second base and cycles including self-links. Similar spelling creates no link. |
| M05 | M03, M04 | Apply [version 26](m05-parallel-handoff.md#developer-1--m05-morphology-storage) to cells, selections, rules, exceptions and derivations. Add a public Swift example inspecting the reasons for a result. | Reopen and repeat rule checks and derivation lookup. Preserve [both readings of *read*](../../Tests/LingvaKitTests/IntegratedReadConfigurationTests.swift). Damage a scoped exception and locate its bad reference. |

### Independent assignments during M01

All four assignments started from the package at `c481e01` and landed together in `a692cce`. The two preparation assignments used existing public APIs.

| Developer | Assignment | Ownership and acceptance |
| --- | --- | --- |
| 1 | M01 | Implement the [full cell and selection contract](paradigm-cells-proposal.md), including inspection, validation, feature checks, agreement, save protection, tests and a public example. |
| 2 | C04 diagnostic correction | Own the [configuration key scanner](../../LingvaKit/Models/Language/Configuration/ConfigurationKeyValidator.swift) and dedicated regression tests. Retain the variety ID and first failing indexed field when multiple revision tokens are malformed. Preserve strict rejection, duplicate-key precedence and valid file bytes. |
| 3 | M02 preparation | Test what existing claims about plural and dual markers establish independently of morpheme order. Compare matching, contrary, missing and out-of-scope evidence. Record the gaps in checking how a value is expressed. |
| 4 | F01 preparation | Test a mixed reading and repeated spoken-form IDs using current public APIs. Trace word ownership, absent versus empty analysis, incomplete coverage and a fully covered control through validation and projection. Document the first failures without weakening checks. |

### Independent assignments during M02

All four assignments started from `cd1ac70` and are integrated. The [v25 fixture](../../Tests/LingvaKitTests/Fixtures/Schema25/README.md), [exception baseline](paradigm-exception-baseline.md) and [clause baseline](clause-coverage-baseline.md) prepare later decisions. The subsequent [Option A handoff](m05-parallel-handoff.md) defines the approved scope.

| Developer | Assignment | Ownership and acceptance |
| --- | --- | --- |
| 1 | M02 | Implement the [realization rules contract](realization-rules-proposal.md#swift-handoff), validation, save protection, tests and public Swift example. Preserve the existing order and feature checks. |
| 2 | M05 compatibility preparation | Freeze a small v25 configuration with catalog usage and a named feature rule. Prove byte stability, behavior after reopening and individual version minima when mixed with existing v23 and v24 entries. Own the new fixture directory, its test resource declaration and compatibility tests. Preserve the frozen B02 files. |
| 3 | M03 exception preparation | Exercise existing order exceptions on entries with M01 paradigms. Compare additional and replacement behavior for variants, forms shared across cells, incomplete evidence and reused local IDs. Record what the order check can establish about a selected cell. Own the new tests and exception baseline notes. |
| 4 | F03 clause preparation | Extend the [whole-form evidence](whole-form-coverage-baseline.md) through clause validation. Contrast overt argument membership, phrase membership and word order with full, partial and absent segment contributions. Test selected cell evidence separately from overt membership. Own the new tests and clause baseline notes. |

### Independent assignments during M03

All four assignments started from `2173766` and are integrated. The [family](family-compatibility-baseline.md), [derivation](derivation-baseline.md) and [authoring](authoring-completeness-baseline.md) tests document current behavior. D36 settles the scope of derivational links. Nested family storage and questionnaire behavior remain open.

| Developer | Assignment | Ownership and acceptance |
| --- | --- | --- |
| 1 | M03 | Implement the [Swift handoff](realization-exceptions-proposal.md#swift-handoff), including declaration validation, effective results, save protection, tests and a runnable public example. Prove isolation by variety, entry, cell and rule. Recheck the existing order and agreement behavior. |
| 2 | R5 family compatibility | Add `FamilyCompatibilityBaselineTests.swift` and `family-compatibility-baseline.md`. Reopen a collection and its individual varieties. Confirm direct grouping and typed relations, then compare distinct rule outcomes for identical local IDs in sibling varieties. Record the limits of flat family names. |
| 3 | M04 derivation preparation | Add `DerivationBaselineTests.swift` and `derivation-baseline.md`. Keep *wrote* under WRITE and WRITER separate. Test local IDs, invalid lexical references and reopening eligible entries. Identify what the current model can establish about related words. |
| 4 | R11 authoring preparation | Add `AuthoringCompletenessBaselineTests.swift` and `authoring-completeness-baseline.md`. Follow one draft through missing, unknown, unavailable and supplied forms. Compare regular checks, incomplete evidence, validation diagnostics and save eligibility. Identify what still needs an answer from the author. |

### Compounding follow-up

Schedule a separate design discussion after M04. For TOOTHBRUSH, show how TOOTH and BRUSH contribute together and in which order. Distinguish joint parts from competing explanations of how a word formed. Decide on representation and storage before implementation. This follow-up stays outside the original 33-task count until scheduled.

### Independent assignments during M04

**Integrated, 2026-12-29.** All four developers started at `a64d0b1` under [D36–D39](architecture.md#decision-register). [Derivations](../lingvakit/derivations.md) and [whole-form validation](../lingvakit/whole-form-coverage.md) complete M04 and F01–F02. [Construction declarations](../lingvakit/construction-declarations.md) and [direct spelling alignment](../lingvakit/spelling-alignment.md) cover the independent portions of S01 and W01–W02. The remaining reading-dependent checks still require F03.

| Developer | Deliverable and ownership | Acceptance on the common starting revision |
| --- | --- | --- |
| 1 · M04 | Implement the [derivation handoff](derivation-proposal.md#swift-handoff). Own `WordStructure.swift`, its derivation extension and the configuration save guard. | WRITE leads to WRITER and REWRITE. *Wrote* remains a form of WRITE. Test direct lookup, chains, cycles, cross-variety isolation and safe rejection of lossy saves. |
| 2 · F01 then F02 | Validate a selected whole form using explicitly ordered positions in the spoken phrase. Own reading coverage and word validation in dedicated grammar files. Keep detailed projection strict. | Validate *went*, a mixed *she went* and repeated *go, go* with distinct positions. Require exact coverage with no gaps or overlap. Reject wrong links, contradictory cell values and broken spans. Unknown internal structure implies no claim about an ending. [Starting evidence](whole-form-coverage-baseline.md) |
| 3 · S01 declarations | Define reusable phrase and clause patterns in a new `ClauseStructure` extension. Validate required and optional slots, allowed fillers, number of occurrences, clause form and alternative orders against current declarations. | Accept a nested pattern and two independently valid orders. Reject unknown slots and contradictory precedence within one alternative. No order rule leaves order open. Keep optionality, unexpressed arguments and missing evidence distinct. [Clause evidence](clause-coverage-baseline.md) |
| 4 · W01 and W02 direct links | Complete the direct speech part of the [spelling audit](spelling-coverage-baseline.md). In a new `WritingDescription` extension, validate groups of written positions against specific underlying segment positions on one explicit speech link. | In *ship*, ⟨s⟩ and ⟨h⟩ together can represent one sound. In *knee*, mark ⟨k⟩ silent and address the two ⟨e⟩ positions separately. An unaligned letter remains unknown. Reject foreign targets and out-of-range positions. Preserve alternatives and writing-only records. |

**Integration boundaries.** Use explicit inputs to the new checks in the last three rows. Keep those inputs outside saved descriptions until their storage contracts are approved. Preserve all existing constructors, validation paths and file bytes. Developer 1 alone changes the shared save guard. The lead integrates guide indexes and runs the combined package, client and compatibility checks. All four developers use the [shared reviewer](project-manager-handoff.md#review-and-reporting).

### Independent assignments during M05

**Integrated, 2026-12-29.** The [four assignments](m05-parallel-handoff.md) started at `102450b` under [D40–D43](architecture.md#decision-register). [Saved morphology](../lingvakit/saved-morphology.md) completes M05. The other three features provide [whole-form clause and writing checks](../lingvakit/whole-form-readings.md), [detailed reading assignments](../lingvakit/construction-checks.md) and [direct spelling conventions](../lingvakit/spelling-conventions.md).

| Developer | Assignment | Acceptance in this round |
| --- | --- | --- |
| 1 | M05 · Configuration and versioning | Reopen morphology under schema 26, repeat checks and preserve unaffected v23–25 bytes. |
| 2 | F03 · Clause and writing validation | Validate *she went* using explicit whole-form coverage. Test a whole subject, mixed order and invalid links. |
| 3 | S02 · Construction checking extensions | Evaluate explicit assignments on detailed readings. Distinguish a missing required argument from incomplete evidence. |
| 4 | W03 · Spelling convention extensions | Check direct speech links in context. Test *cats*, *buses*, a conflicting plural candidate and a licensed alternative. |

### Parallel assignments for schema 27

**Integrated, 2026-12-30.** The [four assignments](schema27-parallel-handoff.md) started at `2d38406` under [D44–D47](architecture.md#decision-register). [Saved whole-form readings](../lingvakit/saved-whole-forms.md) complete F03. The other three deliver [mixed construction and agreement checks](../lingvakit/mixed-agreement.md), [explicit expression uses on detailed readings](../lingvakit/multiword-expressions.md) and [spelling checks through readings](../lingvakit/reading-spelling.md).

| Developer | Scope | Acceptance example |
| --- | --- | --- |
| 1 | F03 · Schema 27 and integrated validation | Reopen *she went* with the same clause, whole verb and spelling link. Preserve v23–26 bytes for unaffected files. |
| 2 | S02–S03 · Mixed readings and agreement | Show why *she run* can satisfy word order while violating present-tense agreement. |
| 3 | E01 · Declarations and explicit uses on detailed readings | Link *gave* and *up* in *gave it up* while retaining *it* as an argument. |
| 4 | W01–W03 · Alignment and conventions on reading links | Check the selected pronunciation of *read* and distinguish past from participle even with shared sounds. |

Only F03 changed storage in this round. Saving expressions and spelling analyses remains open.

### Parallel assignments for schema 28

**Integrated, 2026-12-30.** The [four assignments](schema28-parallel-handoff.md) started at `10ace83` under [D48–D51](architecture.md#decision-register). [Saved sentence patterns](../lingvakit/saved-constructions.md) complete S03. [Mixed expressions](../lingvakit/mixed-expressions.md) complete E01. [Event meaning](../lingvakit/event-meaning.md) covers detailed E02 readings and [dictionary lookup](../lingvakit/dictionary-lookup.md) covers L01–L02 over existing records.

| Developer | Assignment | Evidence |
| --- | --- | --- |
| 1 | S03 · Sentence pattern storage | Reopen two interpretations sharing one prepared reading and preserve each selected pattern and assignment. |
| 2 | E01 · Mixed expression uses | Resolve *gave it up* with a whole *gave* while retaining *it* as a separate argument. |
| 3 | E02 · Event meaning on detailed readings | Preserve the child’s role as actor when *the child opened the door* becomes *the door was opened by the child*. |
| 4 | L01–L02 · Dictionary lookup over existing records | Return three uses of *read* by spelling and two by the shared past pronunciation. |

Only S03 changed storage. E02 uses the existing detailed E01 API.

### Parallel assignments for schema 29

**Integrated, 2026-12-30.** The [four assignments](schema29-parallel-handoff.md) started at `36e2f54` under [D52–D55](architecture.md#decision-register). [Saved spelling](../lingvakit/saved-spelling.md) completes W03. [Mixed events](../lingvakit/mixed-events.md) complete E02. [Meaning scope](../lingvakit/meaning-scope.md) covers detailed E03 readings. [Register and politeness](../lingvakit/register-politeness.md) cover P01 in memory.

| Developer | Assignment | Evidence |
| --- | --- | --- |
| 1 | W03 · Spelling storage | Reopen three uses of *read*, an exception and explicit silence. Preserve incomplete alignment. |
| 2 | E02 · Mixed event meaning | Bind an event to GIVE UP with whole *gave* and a separate object in *she gave it up*. |
| 3 | E03 · Negation and obligation | Show why *must not leave* and *doesn’t have to leave* have different meanings. |
| 4 | P01 · Register and politeness | Check familiar and polite address and distinguish listener and referent honorifics. |

Only W03 changes storage. E03 uses the existing detailed E02 API. P01 uses current lexical records and clause participants independently of E04. Mixed scope integration, saving meanings, speech acts, usage storage and later dictionary links remain open.

### Parallel assignments for schema 30

**Integrated, 2026-12-30.** The [four assignments](schema30-parallel-handoff.md) started at `77cdc6d` under [D56–D59](architecture.md#decision-register). [Saved meanings](../lingvakit/saved-meanings.md) cover E04 expression and event storage. [Mixed scope](../lingvakit/mixed-scope.md) completes E03. [Primary speech acts](../lingvakit/speech-acts.md) cover P02 in memory. [Dictionary spelling evidence](../lingvakit/dictionary-spelling.md) extends L01–L02.

| Developer | Assignment | Evidence |
| --- | --- | --- |
| 1 | E04 · Expression and event storage | Reopen two interpretations with shared word evidence and distinct selected meanings in either order. |
| 2 | E03 · Mixed scope | Preserve both orders of negation and obligation with a whole word in the predicate. |
| 3 | P02 · Primary speech act | Compare an ability question, a request and an unspecified intent while holding interrogative form fixed. |
| 4 | L01–L02 · Dictionary spelling evidence | Inspect a saved exception and distinguish a silent letter from a missing alignment after reload. |

Only E04 changed storage in this round. Saving scope, usage and speech acts and inspecting stored expression and usage links in the dictionary remain later work.

### Parallel assignments for schema 31

**Integrated, 2026-12-30.** The [four assignments](schema31-parallel-handoff.md) under [D60–D64](architecture.md#decision-register) started on planning revision `f297894` and package baseline `2169ad2`. See [verification](status.md).

| Developer | Assignment | Evidence |
| --- | --- | --- |
| 1 | E04 and P02 · Scope and speech act storage, optional language alias | Reopen a prohibition, an absence of obligation and alternative intentions. Allow two varieties to share one alias. |
| 2 | P01 · Shared usage restrictions | Link one named restriction to several entries or forms and check each occurrence explicitly. |
| 3 | R5 · Nested families | Rename a family, retain multiple parents and count a shared ancestor once. |
| 4 | L01–L02 · Dictionary expression lookup | Show expressions without examples and keep two recorded meanings of GIVE UP distinct. |

[Scope and primary speech acts](../lingvakit/saved-scope-and-acts.md) persist per interpretation. [Usage restrictions](../lingvakit/shared-usage-restrictions.md) and [family hierarchies](../lingvakit/family-hierarchy.md) stay in memory. [Dictionary expression lookup](../lingvakit/dictionary-expressions.md) uses existing schema 30 records.

### Parallel assignments for schema 32

**Integrated, 2026-12-30.** The [four assignments](schema32-parallel-handoff.md) under [D65–D67](architecture.md#decision-register) started on planning revision `e84a21a` and package baseline `817cba3`. See [verification](status.md).

| Developer | Assignment | Evidence |
| --- | --- | --- |
| 1 | P01 · Usage storage | Reopen shared rules, links and optional example context. Repeat explicit checks with matching, conflicting and missing evidence. |
| 2 | I01 · Public client preparation | Reopen and revise *Could you give it up?* alongside a second variety on v31. Preserve the last valid file after an invalid edit. |
| 3 | R5 · Family splits and reassembly | Carry all ancestors along both paths to a shared family. Reject incompatible definitions. |
| 4 | L01–L02 · Dictionary usage links | Inspect entry and exact-form restrictions against a direct scan, with no automatic judgment. |

The [two-variety client](../lingvakit/integrated-usage.md) demonstrates revisions under v31. Integration checked [saved v32 inputs](../lingvakit/saved-usage.md) with the [dictionary usage view](../lingvakit/dictionary-usage.md) and [family splits](../lingvakit/family-splits.md). The next round covers hierarchy storage, automatic dictionary access to saved links and the I01 client with saved usage.

### Parallel assignments for schema 33

**Integrated, 2026-12-30.** The [four assignments](schema33-parallel-handoff.md) under [D68–D69](architecture.md#decision-register) started on planning revision `8fdccc6` and package baseline `c907e5f`. See [verification](status.md).

| Developer | Assignment | Evidence |
| --- | --- | --- |
| 1 | R5 · Family storage | Reopen full and split configurations with their ancestry and reassemble without supplying family definitions again. |
| 2 | I01 · Saved usage lifecycle | Save and revise two varieties with v32. Recheck saved context and intent independently and recover the last valid file after a rejected edit. |
| 3 | I02 preparation · Performance | Compare dictionary, usage and file operations across increasing sizes with a reproducible Release benchmark and bounded correctness controls. |
| 4 | L01–L02 · Ordinary dictionary queries | Show stored links automatically while preserving explicit views and separate context checks. |

The lead verified the [saved usage workflow](../lingvakit/integrated-saved-usage.md) with [persisted ancestry](../lingvakit/saved-families.md) and [ordinary dictionary queries](../lingvakit/saved-dictionary-usage.md). The [performance benchmark](../../Benchmarks/README.md) provides repeatable measurements. Formal I02 and I03 acceptance reviews remain independent.

### Parallel stabilization assignments

**Integrated, 2026-12-30.** The [developer handoff](stabilization-parallel-handoff.md) defines independent ownership and verification on package baseline `bf5e2d6` under [D70–D71](architecture.md#decision-register). Schema 33 stays current.

| Developer | Assignment | Evidence |
| --- | --- | --- |
| 1 | Configuration version validation | Reject decimal and exponent tokens, including fractions that round to a supported version. Preserve valid bytes and diagnostic precedence. |
| 2 | P01 · Saved usage index | Reuse validated restrictions across checks. Verify independent occurrence results, revisions and reloads. |
| 3 | I02 preparation · Memory and performance | Extend the baseline to memory, larger reading sets and repeated calls. Compare evidence with direct scans. |
| 4 | L01–L02 · Dictionary link index | Reuse saved link groupings across ordinary queries. Keep explicit views independent and preserve order and scope. |

The [integration record](status.md) compares setup, reload, repeated calls and [memory use](../../Benchmarks/Memory.md) with the baseline. The combined package passed I01 again. Independent software review (I02) and linguistic review (I03) ran in parallel on `d71dc9a`. The [integrated follow-up](toolkit-review/report.md#integration-follow-up) resolved the three findings and profiled large-file reloads. Both original reviewers independently cleared `2784d49`.

## 3. Whole forms in readings

[Prepared reading](../../LingvaKit/Models/Grammar/PreparedGrammaticalReading.swift) · [Lexical validation](../../LingvaKit/Models/Grammar/WordStructure+Validation.swift) · [Projection](../../LingvaKit/Models/Grammar/Grammar+Projection.swift) · [Clause validation](../../LingvaKit/Models/Grammar/ClauseStructure+Validation.swift) · [Writing validation](../../LingvaKit/Models/Writing/WritingDescription+Validation.swift) · [Integrated validation](../../LingvaKit/Models/Language/Configuration/LanguageDescription.swift)

**Decision.** D27 permits a stored form without internal analysis. F01–F02 implement D37 through `validateCoverage` and `projectDetailed`. F03 also supports validation of clauses and spelling links using those claims in memory. D44 extends this evidence to stored descriptions under schema 27.

| ID | Needs | Work | Exit evidence |
| --- | --- | --- | --- |
| F01 | M01 | Specify how a selected whole form points to its ordered spoken occurrences. Give examples for a single word, repeated form IDs and a mixed reading. | Agree on the address and coverage rules. Distinguish omitted morpheme structure, an explicitly empty list and an overt form with unknown segmentation. No synthetic past suffix or zero is needed for *went*. |
| F02 | F01 | Validate whole and detailed material together against the language. Check lexical links, selected cells, feature consistency, occurrence order, bounds, overlap and coverage. Keep the analyzed projection strict. | A supplied *went* and a mixed *she went* validate. Reject a plural *sheep* cell with a singular assertion. A wrong spoken ID, uncovered material, double claim or invalid detailed span fails at its origin. Requesting detailed projection names the unanalyzed occurrence. Never catch a projection failure and treat it as permission to skip validation. |
| F03 | F02 | Use the same evidence in clause overt membership and order, writing links, integrated construction and decoding. Retain the full detailed path wherever available. | Reopen the mixed example and its spelling. Reject an inconsistent link through both entry points. Recheck Welsh mutation, break control, Chintang discontinuity, separate hosts and trace correspondence in [projection tests](../../Tests/LingvaKitTests/WordStructureProjectionTests.swift). |

## 4. Phrases and clauses

[ClauseStructure](../../LingvaKit/Models/Grammar/ClauseStructure.swift) · [ClauseReading](../../LingvaKit/Models/Grammar/ClauseReading.swift) · [Agreement](../../LingvaKit/Models/Grammar/ClauseStructure+Agreement.swift) · [Clause records](../../LingvaKit/Models/Language/Configuration/LanguageDescription+ClauseRecords.swift)

**Decision.** D38 approves declarations of reusable phrase and clause constraints alongside the current agreement constructions. Start with membership, allowed fillers, cardinality, expression and relative order. Keep explicit alternatives and unconstrained order distinct. S02 checks a caller’s assignments on detailed readings. D45 extends those checks to mixed readings and includes agreement in memory.

| ID | Needs | Work | Exit evidence |
| --- | --- | --- | --- |
| S01 | Existing clause model for declarations, F03 for integration | Declare scoped phrase and clause slots, allowed members, required or optional arguments and order constraints. Record clause form, including interrogative, on the selected construction. Check references and incompatible constraints. | A nested phrase and two explicitly permitted orders fit. Reject unknown slots and contradictory precedence. Absence of an order rule imposes no order. |
| S02 | S01 declarations for detailed readings, F03 for mixed readings | Check a supplied assignment of words, phrases and arguments to the construction. Return the rule and affected occurrences. | A disallowed reversal conflicts. A required argument absent from a complete list conflicts, a partial list remains unresolved, and explicitly unexpressed arguments obey the chosen construction. Preserve [Japanese shared participants and deep phrase checks](../../Tests/LingvaKitTests/ClauseReadingTests.swift). |
| S03 | S02, M05 | Reconcile selected forms, cell values, contextual features and the existing agreement check. Save declarations and interpretation-specific uses under D48. | In a scoped present-tense profile *she runs* and plural *they run* fit. *She run* and plural *they runs* conflict. Verify [Hindi controller, default and unresolved cases](../../Tests/LingvaKitTests/ClauseAgreementTests.swift) before and after reload. A partial candidate list cannot justify a default. |

## 5. Expressions and meaning

[Entry senses](../../LingvaKit/Models/Grammar/WordEntry.swift) · [Events and participants](../../LingvaKit/Models/Grammar/ClauseReading.swift) · [Description records](../../LingvaKit/Models/Language/Configuration/LanguageDescriptionRecord.swift) · R33

**Decision.** D46 brings explicit expression uses forward on existing detailed clause readings. Give a multiword expression its own sense before attaching meaning to a sentence. Several clause readings can share one prepared reading and reuse local event IDs. Keep expression uses local to the supplied clause interpretation. D49 extends E01 to whole words. D50 starts E02 on detailed readings. D53 adds mixed E02 readings and D54 starts E03 on detailed readings. D56 stores expression uses and event bindings with the interpretation. D57 adds mixed scope checks. D60 pairs scope storage with speech act storage in schema 31. Start with explicit predicate senses, roles, negation and obligation. Leave world knowledge and inference outside R33.

| ID | Needs | Work | Exit evidence |
| --- | --- | --- | --- |
| E01 | Detailed readings and D45 mixed checks | Declare a reusable expression and sense, with component requirements and separate argument positions. Link an authored use to occurrence IDs. | In *gave it up*, *gave* remains past of GIVE, *up* is a component, *it* is the intervening argument and the whole has a selected sense of *give up*. Reject a missing component or foreign sense. No inference from adjacency. |
| E02 | D46 and D49 | Bind a word or expression sense to an event. Preserve clause-local arguments, semantic roles and participants independently. | Compare *The child opened the door* and *The door was opened by the child*. The actor and affected participant match despite changed grammatical relations. An agentless passive leaves the actor unspecified. A role swap must change the inspected meaning even if structurally valid. Reject a wrong-clause argument. |
| E03 | D50 detailed E02, D53 for mixed integration | Describe scope over a supplied predicate and preserve alternatives or unspecified scope. Check operands and cycles. | *Must not leave* records obligation over negation. *Does not have to leave* records negation over obligation. Inspect the two distinct structures. Missing scope stays open. Reject dangling operands and cycles at the responsible edge. |
| E04 | E01 and E02 for schema 30, mixed E03 for later scope storage | Save expression declarations, uses and event bindings. Inspect the selected predicate and roles after reload. Later extend storage and inspection to scope. | Reorder two interpretations sharing word evidence and local event IDs. Reopen and verify each retains its own meaning. A damaged reference cannot resolve through a neighboring interpretation. |

## 6. Pragmatics

[Clause readings](../../LingvaKit/Models/Grammar/ClauseReading.swift) · [Integrated descriptions](../../LingvaKit/Models/Language/Configuration/LanguageDescription.swift) · R34

**Decision.** Limit this batch to register, politeness including honorifics, and speech acts. D55 starts with local usage conditions on entries and forms and separate context for a supplied occurrence. D58 starts P02 with one primary act per clause and interpretation. Avoid a universal scale of respect.

| ID | Needs | Work | Exit evidence |
| --- | --- | --- | --- |
| P01 | Existing entries, forms and clause participants for in-memory checks | Describe local register and politeness conditions. Save shared rules, links and supplied example context under D65. Link the relevant speaker, addressee or referent where known. Distinguish usage restrictions from a claim about a particular utterance. | Test a formal and a familiar use. German polite *Sie* alone leaves addressee count open. In a reviewed Japanese example, distinguish deference toward the listener from deference toward a person discussed. A foreign target fails. Missing required context stays unresolved. |
| P02 | P01 | Check one supplied primary act per clause while preserving clause form. Save acts with scope under D60. P01 covers explicit usage checks under D61 and their saved inputs under D65. | Check [*Could you close the door?*](../lingvakit/examples/SpeechActs.swift) in memory and reopen [*Could you give it up?*](../lingvakit/examples/SavedScopeAndActs.swift) as an ability question and as a request. Both retain interrogative form. A third use without a stated intent stays open. A register change alone does not choose the act. |

The linguist reviewed the [German and Japanese examples and their analysis](schema29-parallel-handoff.md#developer-4--p01-register-and-politeness) before implementation.

## 7. Letter-based writing

[WritingSystem](../../LingvaKit/Models/Writing/WritingSystem.swift) · [WritingDescription](../../LingvaKit/Models/Writing/WritingDescription.swift) · [Writing records](../../LingvaKit/Models/Language/Configuration/LanguageDescription+WritingRecords.swift) · R32

**Decision.** D25 supports whole spellings, optional unit sequences and links to speech and readings. D39 approves explicit occurrence correspondences and silence for direct speech links. W03 implements D43 for direct speech links. D47 adds reading-based checks. D52 saves conventions, exceptions and alignments together under schema 29. Whole-spelling links alone cannot explain which letter is silent. If the agreed examples require only existing operations, close the relevant task with tests and documentation.

| ID | Needs | Work | Exit evidence |
| --- | --- | --- | --- |
| W01 | Existing direct speech links, F03 for reading coverage | Audit existing lookups and validation against a spelling matrix. Specify the spoken target of each alignment, the unit segmentation and the local spelling convention. | Demonstrate a multigraph, a silent letter, repeated letters, alternatives, a writing-only description and one spelling with several readings. Mark each check as covered or missing. |
| W02 | W01 for the corresponding link type | For approved gaps, attach written-unit occurrences to underlying segment occurrences within a specific link. Distinguish explicit silence from absent alignment. | In a supplied analysis of *ship*, *s* and *h* jointly correspond to one segment. In *knee*, *k* is silent and the two *e* occurrences remain addressable. Reject out-of-range or wrong-link targets. Preserve a partially aligned spelling. |
| W03 | W02 alignment for the selected link type | Check selected spelling conventions in declared contexts, including alternatives and exceptions. Save authored evidence under D52 and repeat checks after reopening. | In a limited English plural convention, *cats* and *buses* fit. Reject *buss* for the plural of that BUS entry. Keep an explicitly allowed spelling variant on a separate fixture. Missing conditioning evidence stays unresolved. Recheck [Arabic direction, marks and alternatives](../../Tests/LingvaKitTests/WritingArabicTests.swift), [Unicode and unit segmentation](../../Tests/LingvaKitTests/WritingDescriptionTests.swift) and English *read*. |

## 8. Dictionary inspection

[WordStructure](../../LingvaKit/Models/Grammar/WordStructure.swift) · [Writing lookups](../../LingvaKit/Models/Writing/WritingDescription.swift) · [LanguageDescription](../../LingvaKit/Models/Language/Configuration/LanguageDescription.swift)

**Decision.** Expose the variety's linked entries as a dictionary using the existing owners of each record. D51 and R37 bring forward deterministic lookup over the links already available. D59 adds inspection of schema 29 spelling evidence. D63 adds all linked expression declarations and their recorded uses. D69 adds automatic inspection of saved links alongside the existing view for caller-supplied D61 links. D71 retains the grouping of saved links in response to the [integrated measurements](status.md). Measure any further indexing separately. No shared concept list or duplicate source of truth is required.

| ID | Needs | Work | Exit evidence |
| --- | --- | --- | --- |
| L01 | M05 and D47 for basic records, D52 for spelling evidence, D56 for expressions, D61 for supplied usage links and D65 for saved inputs | Inspect an entry by ID and follow senses, cells, forms, variants, derivations, expression uses, spellings and usage conditions. Distinguish a direct form spelling from an occurrence in a longer text. | WRITE leads to *wrote* and the related WRITER entry. *Give up* leads to its discontinuous use. The entire sentence *Could you give it up?* is evidence of use, never a spelling of GIVE. Missing optional information stays absent. An unknown ID and a known entry without uses are distinguishable. |
| L02 | Corresponding L01 records | Trace spelling, spoken sequence and reading matches through explicit lexical references. Return the evidence path, retaining unselected sense alternatives as such. Document ordering and scope. | Spelling lookup for *read* returns base, past and participle. The shared past pronunciation returns past and participle. All authored Arabic alternatives remain accessible. An unlinked spelling yields no sense. A shared sound or local ID cannot import another entry’s senses. Compare with a direct scan before and after reload. Include a standalone Swift example. |

## 9. Integrated acceptance

[Configuration API](../lingvakit/README.md#save-an-integrated-description) · [Validation history](status.md) · R4, R5, R29

**Language metadata under R5.** Verify that US English and UK English can both carry the optional `Language.alias` value *English* and that a language can omit it. Keep the field purely descriptive under [D64](architecture.md#decision-register).

**Family hierarchy follow-up under R5.** The [current family view](swift-model-proposal.md#implemented-root-and-file-format) groups varieties by a single name. D62 added stable family IDs, editable names and multiple parents in memory, with tests for renaming and shared ancestors reached by two paths. D66–D67 added in-memory splits and reassembly with conflict detection. D68 stores the hierarchy with the configuration. The combined client verified independent sibling varieties after reopening and reassembling their saved hierarchies. Keep flat fixture compatibility checks.

| ID | Needs | Owner and work | Exit evidence |
| --- | --- | --- | --- |
| I01 | D65 and the explicit dictionary view for the v32 client, D68 and D69 for final integration | Swift developer. Build a public-client fixture around *Could you give it up?* and a second variety. Author a selected form and paradigm, clause and argument, expression sense, participant links, usage, speech and spelling. | Save, reopen, inspect, revise and re-save. An alternative intent survives, a deliberate invalid revision points to the exact field and the last valid file remains usable. Check family and typed relation identity across the collection. |
| I02 | I01 | Independent software reviewer. Exercise public APIs, file compatibility, malformed and partial data, deep graphs, large reloads and repeated identities. Compare small bounded combinations to a separate reference. | Supply replayable inputs, observed versus expected results, timing for suspicious cases and regression tests for confirmed defects. Run the clean package and client checks below after fixes. |
| I03 | I01 | Independent linguist. Apply the reserved language example to the public package. Test a minimally changed counterexample and an incomplete description. | Compare outcomes with the prior independent expectations. Document any alternative valid analysis and uncovered distinction. Reopen affected tasks for in-scope gaps and repeat the relevant reviews. |
| I04 | I02, I03 | Lead. Deliver the updated guide, example files, scope matrix, version notes, compatibility results, issue dispositions and limitations to the Product Manager. | Each accepted requirement has reproducible evidence. Each remaining gap has an explicit disposition. Record acceptance or return named tasks for revision. **Stop at the R29 decision.** |

## Completion checks

1. **Every model change.** Agree on expected results with a linguist first. Include a positive case, a targeted contradiction, missing evidence and a wrong-owner control where applicable. Identify attested, illustrative and deliberately malformed examples. Keep language-specific data in fixtures. Preserve public initializers, function references, enum switches and Swift 6 concurrency guarantees. Follow [Swift declaration order](../../AGENTS.md#swift-declaration-order).
2. **Every saved extension.** Pair model work with the associated records, validation, version checks and round trip in the same batch. Extend [strict records](../../LingvaKit/Models/Language/Configuration/LanguageDescriptionRecord.swift) and the [key validator](../../LingvaKit/Models/Language/Configuration/ConfigurationKeyValidator.swift) as needed. Reconstruct through validated domain values. Keep 24 as the introduction version for descriptions. Separate latest supported schema from minimum required by fields actually present. Use the maximum of entry minima for collections. Group new fields in one revision only when released together. Review each schema change before coding.
3. **Every file check.** Exercise single and mixed files, earlier inputs and deterministic re-saving. Reject duplicate or unknown keys and newer fields under an older header, even when null. Preserve canonical file keys and the existing bare `Entry` snake-case behavior, including literal category IDs. Assert the exact variety and field path, including the collection index when applicable. Check construction, load and inspection agree.
4. **Every review.** Run the focused tests, the full suite and the affected examples. Have a separate reviewer inspect the diff and results, then recheck fixes. The linguist reviews integrated behavior. The lead repeats final verification, records commands and outcomes in [status](status.md), and obtains manual approval for each commit. Keep edits, scratch files, caches and build products under the workspace. Never push or reset.

Suggested verification from the repository root for future implementation. Use a fresh workspace-local scratch directory for the final clean run. Expand the filter to include the new suites in the assigned batch.

```sh
export TMPDIR="$PWD/.build/toolkit-tmp"
export CLANG_MODULE_CACHE_PATH="$PWD/.build/toolkit-clang"
export SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/toolkit-modules"
mkdir -p "$TMPDIR" "$CLANG_MODULE_CACHE_PATH" "$SWIFTPM_MODULECACHE_OVERRIDE" .build/toolkit-cache
swift test --scratch-path .build/toolkit --cache-path .build/toolkit-cache \
  --filter 'Integrated|Writing|WordStructure|Clause|PreparedGrammaticalReading'
swift test --scratch-path .build/toolkit --cache-path .build/toolkit-cache
swift build -c release --scratch-path .build/toolkit --cache-path .build/toolkit-cache
```

Compile and run the [guide examples](../lingvakit/README.md#run-the-examples) using the same scratch and cache options on both Swift build commands, plus the old client from B02 and each new example. Report the actual results. Keep the existing 1,024-occurrence background reloads and 8,192-level phrase regression. Use deterministic enumeration or fixed seeds for new combination checks and record the failing inputs.

## Separate authoring workstream

R11 and D7 establish questionnaire-based authoring over MCP. The delivery date and [Q3](requirements.md#product-questions) remain open. I01 demonstrated the Swift operations. The Product Manager accepted the toolkit separately from the live pilot. A01–A03 remain open.

| ID | Needs | Work | Exit evidence |
| --- | --- | --- | --- |
| A01 | B03 | Agree on the first questionnaire, required answers, correction flow and supported edits with the Product Manager. | Each question maps to an operation and a field diagnostic. Require all necessary answers for finalization under R11. Keep optional information distinguishable from unanswered required questions. |
| A02 | A01, C04 | Connect the approved questions to public read, validate, revise, save and reopen operations through a separate adapter. Wait for any additional model batches those questions require. | Prompts, incomplete answers and MCP transport stay outside LingvaKit. A bad answer can be corrected without losing prior answers or replacing a valid file. |
| A03 | A02 | Run a live agent session and inspect the resulting configuration through the public package. | Create, correct, save, reopen and revise a variety using the questionnaire alone. Preserve scoped references and record the session outcome. |
