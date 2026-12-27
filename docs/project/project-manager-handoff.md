# Project Manager handoff

The approved spoken-phonology roadmap is complete through batch 18. The latest implementation baseline is commit `c503a43`. LingvaKit can validate and pronounce supplied word and phrase analyses using an authored variety, including connected speech that changes syllable structure across words. The next modeling milestone is M2, the grammatical model. [Project status](status.md) · [Product roadmap](roadmap.md)

## What is available

| Area | Delivered capability |
| --- | --- |
| Language descriptions | One record per variety, typed relation IDs, derived families, and versioned Swift-backed configuration files. |
| Word analysis and realization | Phoneme features and classes, phonotactic validation and syllabification, stress and lexical tone, fixed and variable allophony, ordered feature and sequence rules, and occurrence-level traces. |
| Phrase analysis and realization | Authored prosodic groupings and intonation, cross-word phone rules, categorical voicing and tone sandhi, and supplied morpheme analyses for grammatical conditioning. |
| Connected speech | Cross-word coda movement, realization of a latent onset, and final nucleus elision with onset transfer. The trace records segment origin and what happens to prosodic bearers. |

Start with the [user guide](../lingvakit/README.md), then run its four Swift examples. `QuickStart` shows how two varieties and their family membership survive a save and reload. It also shows how a single underlying /p/ receives [pʰ] in *pin* and [p] in *spin*. `AnalyzedPhrase` shows the contract a future grammar engine can use to hand an already analyzed phrase to phonology.

The batch 18 acceptance run passed all 431 XCTest cases. The structural eligibility oracle found no discrepancies in 5,488 readings, and the open-edge comparison passed 192 scenarios. The optimized benchmark verified the speedup for large restricted connected-speech rule sets and checked insertion provenance. [Batch 18 review resolution](phonology-v23-review.md#resolution)

## Next milestone

M2 design should specify the grammatical units and their relations, patterns, features, and exceptions. Review the model with the linguist using documented analyses and examples that exercise competing representations. The [grammar developer handoff](grammar-developer-handoff.md) describes the input contracts available now, including the distinction between grammatical membership, the segments a morpheme contributes, and the word that hosts it.

Keep the pronunciation of generated forms after M2. That task joins grammar’s selected allomorphs and word grouping to the existing phonology APIs. Its roadmap acceptance example is a generated form in a reference variety traced through word and connected-speech processes. [Pronunciation from generated forms](roadmap.md#pronunciation-from-generated-forms)

Two phonology extensions are postponed at low priority. Richer prosody covers additional stress, footing, grouping, accents, and productive tone systems. Broader phonotactics covers wider domains and constraints involving more than two occurrences. Revisit them when a reference variety requires the extra coverage. [Follow-up roadmap](phonology-follow-up-roadmap.md)

## Product decisions to carry forward

- The authoring plan is for the user to answer a predefined questionnaire and for an agent to apply the answers through MCP. The native macOS app milestone was cancelled, and direct JSON editing is exceptional. The questionnaire and MCP adapter are separate implementation work. The library already supplies versioned persistence and location-aware diagnostics for the adapter. [Authoring roadmap](roadmap.md#agent-authoring-through-mcp)
- Aldisch as the first reference language and the priority of English-to-Aldisch translation are open. Settle them before committing to language-specific content or a translation deliverable. [Product questions](requirements.md#product-questions)
- The delivered scope above is the spoken-phonology workstream. The written-language foundation, dictionary, inheritance transformations, and generation remain in the broader product roadmap. Typed language relations already provide references between descriptions. [Product roadmap](roadmap.md)
