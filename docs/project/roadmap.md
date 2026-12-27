# Product roadmap and design backlog

The Product Manager set the sequence below. Detailed model boundaries, milestone acceptance criteria, and public APIs remain subject to design review.

| Order | Milestone | Outcome |
| --- | --- | --- |
| M1 | General linguistic modeling framework | Design and build Swift representations capable of describing linguistic structure across spoken languages and their written forms. Use documented analyses of diverse languages to drive the model and its tests. |
| M2 | Grammatical model | Build the grammar model on the framework. Define how it represents and relates grammatical units, patterns, features, and exceptions. |
| M3 | Common-word dictionary | Compile a dictionary of common words to supply lexical data for later generation. Decide coverage and sourcing before data collection. |
| M4 | Language inheritance and dialects | Extend the framework with transformations that model inherited changes and variation across related languages and dialects. |
| M5 | Generation | Build generative functionality on the framework, grammar model, dictionary, and transformation functions. |
| M6 | Native macOS configuration UI · cancelled | The Product Manager cancelled the app. Its build and integration tasks are retired. |

Aldisch and English-to-Aldisch translation remain product decisions. See [requirements](requirements.md).

## Pronunciation from generated forms

- [ ] After the grammar model layer (M2) is complete, connect generated grammatical forms to pronunciation. Have grammar supply the selected forms and allomorphs, morpheme spans, and phonological word membership. Trace one generated form through the existing word and connected-speech processes in a reference variety.

## Agent authoring through MCP

The planned authoring integration connects a predefined questionnaire to LingvaKit through MCP. Its delivery date is open. Framework work can prepare for it as each model is implemented.

- Use the framework's versioned configuration loader and saver, stable language-local IDs, and field-level validation in the adapter. Keep questionnaire prompts and MCP transport outside the linguistic models.
- Define the first questionnaire and expose the model operations needed to read the current answers, validate proposed changes, and save and reopen the resulting configuration.
- Verify that an agent session can create a language from answers, return a diagnostic for an invalid reference, accept a corrected answer, and reopen the saved configuration with its references intact. The participant works entirely through the questionnaire.

## Current design work

The first M2 slice is approved. The [batched grammar roadmap](grammar-roadmap.md) starts by reconciling the prepared-reading draft, then sequences grammar validation, the phonology regression, and milestone acceptance.

The five M1 cross-constituent phonotactics review findings are resolved. [Verification](phonology-v16-review.md#resolution) · [Spoken phonology roadmap, batch 11](phonology-roadmap.md#11-add-cross-constituent-phonotactics)

All 18 spoken phonology batches are verified, including cross-word segment and syllable changes in connected speech. Richer prosody and broader phonotactics are postponed at low priority. [Project Manager handoff](project-manager-handoff.md) · [Follow-up roadmap](phonology-follow-up-roadmap.md)

- Map the phenomena the framework must be able to represent and their relationships across linguistic domains. Use the resulting coverage map to choose an initial set of attested examples with documented analyses. Include cases that would expose assumptions inherited from one language.
- Identify what belongs in shared Swift abstractions, what belongs in a language-specific description, and what belongs in the later grammar model. Review the existing phonology and orthography types as candidates for reuse. Review public API compatibility before implementation.
- Draft acceptance tests alongside each representation. State the linguistic analysis and expected behavior independently of the code. Review supported cases, unsupported cases, and competing analyses before treating a milestone as complete.
