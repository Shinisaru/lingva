# Product roadmap and design backlog

The Product Manager prioritized the comprehensive modeling toolkit under R29. Detailed model boundaries, milestone acceptance criteria, and public APIs remain subject to design review. [Approved scope](requirements.md#approved-scope-from-the-project-owner)

| Order | Milestone | Outcome |
| --- | --- | --- |
| M1 | General linguistic modeling framework | Design and build Swift representations capable of describing linguistic structure across spoken languages and their written forms. Use documented analyses of diverse languages to drive the model and its tests. |
| M2 | Grammatical model | Build the grammar model on the framework. Define how it represents and relates grammatical units, patterns, features, and exceptions. |
| M3 | Common-word dictionary · postponed | Preserve the shared concept list and its verification as reference material. Revisit vocabulary sourcing after the modeling toolkit is accepted. |
| M4 | Language inheritance and dialects · transformations postponed | Describing related varieties and their relationships belongs to the toolkit. Revisit transformations that produce derived varieties after toolkit acceptance. |
| M5 | Generation · postponed | Decide how generation will use the completed modeling toolkit. |
| M6 | Native macOS configuration UI · cancelled | The Product Manager cancelled the app. Its build and integration tasks are retired. |

Aldisch and English-to-Aldisch translation remain product decisions. See [requirements](requirements.md).

## Pronunciation from generated forms

Postponed under R29. Revisit how generated forms will use the existing pronunciation interface when deciding the generation design.

## Agent authoring through MCP

The planned authoring integration connects a predefined questionnaire to LingvaKit through MCP. Its delivery date is open. Framework work can prepare for it as each model is implemented.

- Use the framework's versioned configuration loader and saver, stable language-local IDs, and field-level validation in the adapter. Keep questionnaire prompts and MCP transport outside the linguistic models.
- Define the first questionnaire and expose the model operations needed to read the current answers, validate proposed changes, and save and reopen the resulting configuration.
- Verify that an agent session can create a language from answers, return a diagnostic for an invalid reference, accept a corrected answer, and reopen the saved configuration with its references intact. The participant works entirely through the questionnaire.

## M3 common concepts

**Postponed.** The curated list, sources, and validation are preserved as a checkpoint. Review its usefulness after toolkit acceptance. The selection approach below records the basis for the preserved data. [M3 data and verification](../../data/common-concepts/README.md)

For each candidate, identify the intended meaning and an everyday use, such as finding water, locating someone, or asking for help. Check coverage across people and relationships, basic needs and actions, place and time, and everyday interaction. Concepts tied to a particular technology, institution, or world can go into a later setting-specific list.

| Source | Use |
| --- | --- |
| [Leipzig–Jakarta list](https://concepticon.clld.org/contributions/Tadmor-2009-100) | Start with this compact pool of basic meanings. Its ranking reflects historical and cross-language criteria, including resistance to borrowing. Apply our everyday-use criterion to each candidate. [Study](https://benjamins.com/catalog/dia.27.2.04tad) |
| [Intercontinental Dictionary Series](https://ids.clld.org/) | Draw from its thematic inventory when the seed leaves a gap. For instance, asking for assistance gives a reason to consider its entry for *help*. IDS also informed the research behind Leipzig–Jakarta, so overlap provides a cross-reference. [IDS entry for HELP](https://ids.clld.org/parameters/19-580) · [Relationship between the sources](https://concepticon.clld.org/contributions/Key-2016-1310) |
| [Concepticon](https://concepticon.clld.org/) | Use linked concept IDs to match senses across the two sources. Write short English glosses to label meanings for the project. Record the source entry and release for each selection and retain attribution when reusing data. [Concepticon releases and license](https://concepticon.clld.org/download) · [IDS citation and license](https://ids.clld.org/) |

Use everyday scenarios to choose entries. Swadesh is a historical comparison list, and subtitle counts measure forms in a particular language and corpus. Each concept can be expressed by a word, a phrase, or a grammatical construction. For example, some languages use one word for both *hand* and *arm*. The shared list can keep the meanings addressable and leave the choice of forms to each language. [Swadesh source](https://concepticon.clld.org/sources/Swadesh1955) · [Subtitle frequency study](https://www.cambridge.org/core/journals/applied-psycholinguistics/article/abs/use-of-film-subtitles-to-estimate-word-frequencies/12CECAD298CF0875EAA5EEB69B470E8B) · [WALS on hand and arm](https://wals.info/chapter/129)

The developer hand-curated a sample, checked for duplicate meanings and gaps, and expanded it into the preserved list.

## Other design work

Language-specific dictionaries will eventually need reusable word classes and inherent features, plus links to known forms and their features. The broader grammar model still needs productive inflection and derivation, phrase and clause structure, agreement and argument structure, and treatment of competing readings and exceptions. Schedule each when another feature needs it.

The five M1 cross-constituent phonotactics review findings are resolved. [Verification](phonology-v16-review.md#resolution) · [Spoken phonology roadmap, batch 11](phonology-roadmap.md#11-add-cross-constituent-phonotactics)

All 18 spoken phonology batches are verified, including cross-word segment and syllable changes in connected speech. Richer prosody and broader phonotactics are postponed at low priority. [Project Manager handoff](project-manager-handoff.md) · [Follow-up roadmap](phonology-follow-up-roadmap.md)

- Map the phenomena the framework must be able to represent and their relationships across linguistic domains. Use the resulting coverage map to choose an initial set of attested examples with documented analyses. Include cases that would expose assumptions inherited from one language.
- Identify what belongs in shared Swift abstractions, what belongs in a language-specific description, and what belongs in the later grammar model. Review the existing phonology and orthography types as candidates for reuse. Review public API compatibility before implementation.
- Draft acceptance tests alongside each representation. State the linguistic analysis and expected behavior independently of the code. Review supported cases, unsupported cases, and competing analyses before treating a milestone as complete.
