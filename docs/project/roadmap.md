# Product roadmap and design backlog

The project’s end goal is English-to-fictional-language translation for use in other projects (R30). The Product Manager accepted the language-modeling toolkit under R29 on 30 December 2026. [Approved scope](requirements.md#approved-scope-from-the-project-owner)

| Milestone | Workstream | Scope |
| --- | --- | --- |
| M1 | General linguistic modeling framework | Design and build Swift representations capable of describing linguistic structure across spoken languages and their written forms. Use documented analyses of diverse languages to drive the model and its tests. |
| M2 | Grammatical model | Build the grammar model on the framework. Define how it represents and relates grammatical units, patterns, features, and exceptions. |
| M3 | Common-word dictionary · postponed | Preserve the shared concept list and its verification as reference material. Revisit vocabulary sourcing after the modeling toolkit is accepted. |
| M4 | Language inheritance and dialects · transformations postponed | Describing related varieties and their relationships belongs to the toolkit. Recording lexical borrowing is a proposed modeling follow-up. Revisit transformations that produce derived varieties after toolkit acceptance. [Borrowing provenance](#borrowing-provenance) |
| M5 | Generation · design in progress | Generate languages that the English translator can use. [Generation notes](#language-generation) |
| M6 | Native macOS configuration UI · cancelled | The Product Manager cancelled the app. Its build and integration tasks are retired. |

Aldisch's status as the first reference language remains open. See [requirements](requirements.md).

## Modeling toolkit roadmap

The [verified baseline](status.md) covers supplied word and clause descriptions, writing and integrated configuration (D23–D26). The Product Manager has approved [lexeme-based morphology and the grammatical catalog, D27–D36](architecture.md#decision-register). The independent reviews cleared `2784d49`. The [I04 acceptance record](toolkit-acceptance.md) closes the 33 toolkit tasks and lists the remaining boundaries.

**[Developer handoff and task dependencies](toolkit-implementation-roadmap.md).** Batches 0 and 1, [M01 paradigm cells](paradigm-cells-proposal.md), [M02 realization rules](realization-rules-proposal.md) and [M03 additional and replacement forms](realization-exceptions-proposal.md) are integrated. The [four integrated assignments](toolkit-implementation-roadmap.md#independent-assignments-during-m04) cover [single-base derivation](../lingvakit/derivations.md), [whole forms](../lingvakit/whole-form-coverage.md), [construction declarations](../lingvakit/construction-declarations.md) and [direct spelling links](../lingvakit/spelling-alignment.md). The [following round](toolkit-implementation-roadmap.md#independent-assignments-during-m05) delivered version 26 morphology storage and in-memory checks for whole forms, sentence patterns and spelling conventions. The [schema 27 assignments](toolkit-implementation-roadmap.md#parallel-assignments-for-schema-27) added schema 27 whole-form storage, mixed-reading agreement, explicit multiword expressions and spelling checks through readings. The [schema 28 assignments](toolkit-implementation-roadmap.md#parallel-assignments-for-schema-28) delivered sentence pattern storage, mixed expression uses, event meaning on detailed readings and dictionary lookup using existing records. The [schema 29 round](schema29-parallel-handoff.md) delivered spelling storage, mixed event meanings, negation and obligation, and register and politeness. The [schema 30 round](schema30-parallel-handoff.md) delivered storage of expressions and event bindings, mixed scope, primary speech acts and dictionary access to spelling evidence. The [schema 31 round](schema31-parallel-handoff.md) delivered scope and speech act storage, an optional language alias, reusable usage restrictions, nested families and dictionary expression lookup. The [schema 32 round](schema32-parallel-handoff.md) delivered usage persistence, a public client for two varieties, family splits and reassembly, and dictionary inspection of usage restrictions. The [schema 33 round](schema33-parallel-handoff.md) delivered family storage, the integrated saved usage workflow, performance measurements and automatic access to saved dictionary links. The [stabilization round](stabilization-parallel-handoff.md) delivered schema version validation, two in-memory indexes, and performance and memory measurements before independent acceptance reviews. Compounds have a separate [follow-up](toolkit-implementation-roadmap.md#compounding-follow-up).

| Order | Work | What a supplied example should demonstrate |
| --- | --- | --- |
| 0 | Baseline and contracts | Preserve a Swift client and existing files. Reserve an independent language example. Agree on identity and configuration compatibility. |
| 1 | Grammatical categories | Describe the categories shared by morphology and syntax, including number, case, person, tense, aspect, mood and voice. Apply D28–D32, including [saved grammatical rules](catalog-persistence-proposal.md). Use the [approved inventory](catalog-research.md) and demonstrate a documented category outside it. Preserve local IDs and rules. Compare English *we* with [Lavukaleve](https://wals.info/chapter/39) to distinguish number from inclusion of the listener. |
| 2 | Morphology | Apply D27 and D33–D36. Test *cats*, *mice*, unchanged plural *sheep*, and *went*. Preserve the distinct past and participle uses of *read*. Contrast inflection with derivation, retain the Welsh and Chintang phonology checks, and test a pattern outside English. |
| 3 | Whole forms in readings | Use *went* in a clause and reopen its spelling without inventing internal structure. Preserve full ownership checks for detailed readings. |
| 4 | Syntax | Describe how phrases and clauses constrain order, argument roles and agreement. Use *she runs* and *they run* to connect agreement to word forms, then retest the existing Hindi construction. |
| 5 | Expressions and meaning | Apply R33 to word senses and sentence meaning. Link *give up* to *gave it up*. Preserve the same event across active and passive clauses. Distinguish *must not leave* from *does not have to leave*. |
| 6 | Pragmatics | Apply R34. Describe how a language expresses respect and how a question such as *Could you close the door?* can serve as a request. Preserve unknown context. |
| 7 | Letter-based writing | Review existing writing support against R32. Check several letters representing one sound, silent letters and alternative spellings. Retain the linked Arabic and English examples. |
| 8 | Dictionary inspection | Bring entries, senses, forms and usage together as the language's dictionary. Keep the language's own entries distinct from the postponed M3 concept list. |
| 9 | Integrated validation | Author, save, reopen, inspect and validate linked descriptions across these areas. Check invalid references and unresolved choices. Include an independent language example, document coverage limits and present the results for Product Manager acceptance under R29. |

**Open design question.** Which lexical relationships are needed before generation? The [borrowing proposal](#borrowing-provenance) remains a candidate for later work alongside language history.

The first [generation steps](#language-generation) cover dialect geography and family placement. The English interpreter, vocabulary generation and transformations remain postponed.

## Borrowing provenance

**Deferred proposal.** Let an author record and inspect the origin of a loanword or a specific borrowed sense or form. This describes the word's history independently of the translator and of transformations that produce new varieties. Sound and grammar borrowing can be considered separately.

1. **Define the record.** Attach each claim to the recipient variety's local word entry, with a sense or form reference when the claim is that specific. Distinguish the immediate donor from earlier sources. Keep the citation and locator for a documented claim, and identify an authored assertion for a fictional history. Preserve uncertainty, competing accounts, and unknown donors. Use scoped IDs for a donor stored in LingvaKit or a cited description for an external donor. [World Loanword Database terminology](https://wold.clld.org/terms)
2. **Load, save, and inspect it.** Add optional borrowing records to the recipient's language description. Validate recipient references against its word structure and resolve in-configuration donor references against the loaded collection. Report invalid IDs at their file fields. Support querying the claims for a word by its local ID. Preserve older configuration loading and use the minimum writable schema for files without borrowing records.
3. **Verify the distinctions.** Use the documented Indonesian *presidén* example to preserve Dutch *president* as the direct source and Latin *praesidens* as an earlier origin. Use the documented Bezhta chili-pepper example to keep a proposed earlier source while the immediate donor stays unknown. Save and reopen both cases. Add checks for a dangling donor reference, a cited external donor, and an unrelated word with the same spelling. [Haspelmath and Tadmor, §6.1](https://api.pageplace.de/preview/DT0400.9783110218442_A15268471/preview-9783110218442_A15268471.pdf#page=38)

## Language generation

The author is creating a particular spoken variety. Begin with its surroundings and family. Later, generate only the ancestral material needed to explain the descendants in scope. Earlier history can remain unspecified. The following example uses the Product Manager’s simplified game setting.

### Step 1 · Dialect geography

**Approved for design, 30 December 2026.** [R38–R39](requirements.md#approved-scope-from-the-project-owner) and [D72](architecture.md#decision-register) define the scope and reproducibility contract. No implementation has started.

1. The author supplies the spatial layout, such as a north–south sequence, an east–west sequence or islands. The engine can fill in unspecified groups, population shares and counts within that layout.
2. Subdivide groups recursively to varying depths. Each percentage describes the share of speakers in the immediate parent group. For example, a subgroup with 60% of a group containing 30% of the target population has 18% of the total. These are illustrative figures. Population affects the likelihood of subdivision. It does not fix a dialect count.
3. Identify neighbouring varieties across internal boundaries and generate immediate external neighbours. In the example, Low, Central and Upper German divide the target speaker population. Frisian and Low Franconian are external neighbours with separate populations. Stop at the immediate neighbours.
4. Present the result for review. The author can add, remove, rename or reorganize groups and dialects, change shares or geography, edit neighbours and regenerate selected subdivisions. Validate the edits before advancing. Preserve the accepted result when revisiting an earlier step until the author accepts the revision.

**Proposed checks.** Replaying the same version, seed, inputs and edits reproduces the accepted map. Regenerating a subdivision of Upper German leaves unrelated Low German dialects unchanged. Flag a set of sibling shares that fails to account for the parent population. Flag links to a removed neighbour. Step 1 needs no vocabulary, grammar or phonology.

### Step 2 · Language families and branches

**Approved for design, 30 December 2026.** [R40](requirements.md#approved-scope-from-the-project-owner) and [D73](architecture.md#decision-register) cover family placement. The Step 1 boundary on immediate neighbours limits the geographic map only. The genealogy may extend well beyond it.

1. Place every mapped variety in a family branch, including external neighbours. Preserve each variety’s identity, population and geographic links.
2. Generate enough of the family trees to show shared ancestry or separate families. Leave other branches named but unexplored for as long as the author wishes. No phonology, grammar or vocabulary is needed at either step.
3. Let the author review, edit and selectively expand the tree. Before accepting it, check that every Step 1 variety still has a placement.

One possible result in the simplified game example places Frisian alongside Low German.

```text
Germanic
├── West Germanic
│   ├── North Sea Germanic
│   │   ├── Frisian
│   │   └── Low German
│   ├── Low Franconian
│   └── High German
│       ├── Upper German
│       └── Central German
└── North Germanic (author may expand later)
```

Low German shares the target geography with Central and Upper German, yet only the latter two are grouped under High German. Low Franconian remains outside the target population while sharing the West Germanic branch. North Germanic exists with its contents deferred. The example omits the extinct East Germanic branch at this step. Frisian also remains outside the target population despite sharing a branch with Low German.

**Proposed checks.** An unplaced external neighbour fails validation. A neighbour assigned to a separate family passes. Expanding North Germanic preserves the West Germanic placements, population shares and neighbourhoods. An unexpanded branch remains valid even if the author never returns to it.

### Later generation and translation

Design the links to the translation profile alongside the format returned by the pretrained English interpreter. [Translation roadmap](#english-to-lingvakit-translation)

- Use the same sense identifiers and participant roles that the English interpreter can return. Agree on how its output represents distinctions such as past time and negation before implementing generation.
- Generate the translation profile alongside the language. When creating a word for a meaning, record the link to the new entry and sense IDs. When creating a construction, record how its slots and local grammatical features express the participants and distinctions in the English reading. Reuse these mappings across entries that use the same construction. A profile builder collects and validates the links.
- Let the target description define its own grammar and spelling. Keep the pretrained model behind the English interpretation interface so the generator and profile work from structured data.
- Verify that the translator can load a generated language and its profile, apply a representative English reading to them, and express the intended meaning using the target's rules.

## Pronunciation from generated forms

Postponed under R29. Revisit how generated forms will use the existing pronunciation interface when deciding the generation design.

## English to LingvaKit translation

The proposed implementation has three stages. Keep the model and integration adapters outside the core Swift language models.

1. **Interpret the English.** Use a pretrained model to produce the structured reading that the translation profile expects. [English automatic analysis](#english-automatic-analysis)
2. **Connect that reading to the target.** A translation profile for the loaded variety maps English senses and constructions to target-local vocabulary and clause patterns. Each mapping says how participants fill the target pattern and which features it needs. For example, map the event in *The child opened the door* and the two participants to the target's words and its pattern for a past event. If the target distinguishes singular and plural *you*, use scene context or return a focused question. [WALS on second-person distinctions](https://wals.info/chapter/45)
3. **Produce and check the target sentence in Swift.** Apply the target pattern, choose the word forms it calls for, and render its word order, agreement, and spelling. Use the toolkit to validate the resulting target reading. Return the text or a diagnostic identifying a missing mapping, missing form, or unresolved choice. The accepted grammar already checks supplied readings. Building the target reading and rendering it are downstream translation work. [M2 grammar handoff](grammar-developer-handoff.md)

The [language generator](#language-generation) supplies the profile for a new language. For an existing description, reuse compatible links and let an authoring agent propose mappings for gaps. Surface uncertain matches for review.

After toolkit acceptance, specify the English reading format, the translation profile, and how the translator handles unresolved choices. Use real project lines and reviewed translations as acceptance cases for the first implementation. Start by testing the Swift stages with hand-written English readings. Then connect the pretrained interpreter and check that the full pipeline preserves meaning and uses the target grammar. Projects can call the same operation through a script or an MCP adapter. [MCP tools specification](https://modelcontextprotocol.io/specification/2026-07-28/server/tools)

## English automatic analysis

**First implementation scope.** Select and integrate a small pretrained model for the translator's English input after toolkit acceptance under R29. The interpreter, translation profile, and language generator use the same sense and role identifiers. This roadmap covers the English side of translation.

1. **Define and test the reading format.** Use real project lines to agree what the profile needs. Start with the predicate sense, participants and roles, and distinctions such as time, negation, and whether a line is a statement or command. Include source spans and ways to represent unresolved alternatives and meanings outside the available catalog. Write expected readings for a small evaluation set and reserve some lines for a final check.
2. **Select the model on those examples.** Start with a small pretrained model that supports structured output. Score word senses, participant roles, time and negation, and whether it asks for clarification when needed. Check elapsed time and deployment fit for the first project. Include a same-syntax sense ambiguity such as *seal*, and test *you* with and without context when the target requires a number choice. An on-device Swift adapter and a hosted schema-constrained adapter are options to compare if deployment requires it. [Apple guided generation](https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation) · [Hosted structured output example](https://developers.openai.com/api/docs/guides/structured-outputs)
3. **Integrate and verify the adapter.** Validate the output shape, sense IDs, and source spans before handing a reading to the translation profile. Report malformed responses, unresolved readings, and missing target mappings as distinct outcomes. Use saved readings for deterministic Swift tests. Record the model version and settings for live evaluation, then run the held-out English lines through the translator and check preserved meaning and the target grammar.

## Agent authoring through MCP

The planned authoring integration connects a predefined questionnaire to LingvaKit through MCP. Its delivery date is open. Framework work can prepare for it as each model is implemented.

- Use the framework's versioned configuration loader and saver, stable language-local IDs, and field-level validation in the adapter. Keep questionnaire prompts and MCP transport outside the linguistic models.
- Define the first questionnaire and expose the model operations needed to read the current answers, validate proposed changes, and save and reopen the resulting configuration.
- Verify that an agent session can create a language from answers, return a diagnostic for an invalid reference, accept a corrected answer, and reopen the saved configuration with its references intact. The participant works entirely through the questionnaire.

## M3 common concepts

**Postponed.** The concept list, selection rationale, sources, and validation are preserved. Revisit their usefulness after toolkit acceptance. [M3 data and verification](../../data/common-concepts/README.md)

## Other design work

The five M1 cross-constituent phonotactics review findings are resolved. [Verification](phonology-v16-review.md#resolution) · [Spoken phonology roadmap, batch 11](phonology-roadmap.md#11-add-cross-constituent-phonotactics)

All 18 spoken phonology batches are verified, including cross-word segment and syllable changes in connected speech. Richer prosody and broader phonotactics remain postponed. [Project Manager handoff](project-manager-handoff.md) · [Follow-up roadmap](phonology-follow-up-roadmap.md)
