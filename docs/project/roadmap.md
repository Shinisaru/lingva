# Product roadmap and design backlog

The Product Manager prioritized the comprehensive modeling toolkit under R29. Detailed model boundaries, milestone acceptance criteria, and public APIs remain subject to design review. [Approved scope](requirements.md#approved-scope-from-the-project-owner)

| Milestone | Workstream | Scope |
| --- | --- | --- |
| M1 | General linguistic modeling framework | Design and build Swift representations capable of describing linguistic structure across spoken languages and their written forms. Use documented analyses of diverse languages to drive the model and its tests. |
| M2 | Grammatical model | Build the grammar model on the framework. Define how it represents and relates grammatical units, patterns, features, and exceptions. |
| M3 | Common-word dictionary · postponed | Preserve the shared concept list and its verification as reference material. Revisit vocabulary sourcing after the modeling toolkit is accepted. |
| M4 | Language inheritance and dialects · transformations postponed | Describing related varieties and their relationships belongs to the toolkit. Revisit transformations that produce derived varieties after toolkit acceptance. |
| M5 | Generation · postponed | Decide how generation will use the completed modeling toolkit. |
| M6 | Native macOS configuration UI · cancelled | The Product Manager cancelled the app. Its build and integration tasks are retired. |

Aldisch's status as the first reference language remains open. See [requirements](requirements.md).

## Modeling toolkit roadmap

This is the proposed sequence after consultation with the linguistics specialist. LingvaKit already stores an authored variety, describes its sounds, and validates supplied grammatical readings. The next steps add descriptions of reusable word forms, sentence structure and meaning, and writing. Each step uses supplied examples and rules authored for the variety. A few word records serve as fixtures for the models. [Current baseline](status.md) · [Conceptual foundation](core-linguistic-model.md)

1. **Resume M2 with word forms and word structure.** Sketch how a variety records a reusable word entry and its senses, known forms, and grammatical values such as number or case. Describe how a known form fits a stated pattern, how an exception is recorded, and how an occurrence links back to the reusable description. This is the basis for recording inflection patterns and relationships between derived words. Use the existing Welsh and Chintang examples to preserve the grammar-to-phonology contract. Add a Turkish example where the declared pattern places the plural before the possessive. Test the supplied form and a reversed order under the same reading. The Chintang case checks that a model can also represent a stem whose parts are separated. [M2 handoff](grammar-developer-handoff.md) · [Chintang examples](core-linguistic-model.md#independent-check-on-chintang) · [Turkish example, §3](https://dh-abstracts.library.virginia.edu/works/7737)
2. **Describe clauses and their meaning.** Model how words form phrases and clauses, how grammatical relations and agreement work, and who or what participates in an event. Keep grammatical relations, semantic roles, and the order of the supplied words distinct. Use cases where agreement depends on the construction and where meaning includes a participant with no spoken or written word. [Hindi agreement, example 43](https://people.umass.edu/bhatt/papers/mit-nov2007-handout.pdf#page=14) · [Japanese predicate and argument example, Figure 1](https://aclanthology.org/P17-1146.pdf)
3. **Describe writing alongside speech.** Represent spellings and written units independently of sounds. Link supplied written forms to spoken forms and grammatical readings where the description provides a link. Use cases with variant spellings and with multiple readings of one spelling. [Arabic examples, Table 1](https://eoa.umontreal.ca/wp-content/uploads/sites/32/publicationsBelandR_dyslexiaArabicMimouni.pdf#page=7)
4. **Bring the models together in a language configuration.** Save and reopen an authored description with linked examples across sounds, words, clauses, meaning, and writing. Start with the existing variety relationships and extend their descriptive scope where a fixture needs it. For example, an author can record a documented correspondence or borrowing with its source and scope.

**First deliverable.** The Product Manager approved implementing the word-structure description in D23. Authors describe how words can be formed for future generation. Supplied examples verify fits, conflicts, unresolved information and rules outside the example's scope. Preserve variants, explicit zero and inapplicable values, and allow authors to say whether an exception adds or replaces a form. [Design decision D23](architecture.md#decision-register)

**Proposed acceptance.** Author, save, reopen, inspect, and validate an integrated language description. Use documented examples from different languages and an independently chosen example to check the model's coverage. Keep the existing accepted tests green and record the coverage limits. The Product Manager confirms the depth required in each domain and accepts the toolkit against that scope.

## Pronunciation from generated forms

Postponed under R29. Revisit how generated forms will use the existing pronunciation interface when deciding the generation design.

## English to LingvaKit translation

This is a future use of the toolkit under R30. The proposed first pilot translates a small set of real project lines into one selected target variety after toolkit acceptance. Use a target description with the vocabulary, grammar, and spelling rules those lines require. Check against reviewed translations, including valid alternatives, and check that the tool reports missing words or unresolved choices.

Separate interpreting the English from expressing it in the target language. An agent or a small model could help identify what the English text means. The target description supplies the vocabulary and rules for forming words and sentences. For example, if the language uses different words for one or several addressees, the tool can use project context to resolve English *you*, or surface the choice to the author.

Offer a callable translation operation to other projects. A command-line tool can support project scripts, and an MCP adapter can expose the same operation to an agent. Start the pilot with the interface its first consumer needs. Consider a dedicated small model if tested cases identify a clear need for one. [MCP tools specification](https://modelcontextprotocol.io/specification/2026-07-28/server/tools)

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
