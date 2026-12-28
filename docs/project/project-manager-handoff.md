# Project Manager handoff

The approved spoken-phonology roadmap is complete through batch 18 at `c503a43`. LingvaKit can validate and pronounce supplied word and phrase analyses using an authored variety, including connected speech that changes syllable structure across words. The first M2 grammar slice, which validates supplied grammatical readings, is accepted at `07ad988`. [Project status](status.md) · [Product roadmap](roadmap.md)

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

Resume M2 with a design sketch for reusable word descriptions and word-form patterns. The [modeling toolkit roadmap](roadmap.md#modeling-toolkit-roadmap) lays out the proposed sequence. The [grammar developer handoff](grammar-developer-handoff.md) describes the accepted contracts for grammatical membership, the segments a morpheme contributes, and the word that hosts it.

Pronunciation from generated forms is postponed until the modeling toolkit is accepted and the generation design is agreed. The existing phonology APIs accept selected forms and their grammatical grouping. [Pronunciation from generated forms](roadmap.md#pronunciation-from-generated-forms)

Two phonology extensions are postponed at low priority. Richer prosody covers additional stress, footing, grouping, accents, and productive tone systems. Broader phonotactics covers wider domains and constraints involving more than two occurrences. Revisit them when a reference variety requires the extra coverage. [Follow-up roadmap](phonology-follow-up-roadmap.md)

## Product decisions to carry forward

- The authoring plan is for the user to answer a predefined questionnaire and for an agent to apply the answers through MCP. The native macOS app milestone was cancelled, and direct JSON editing is exceptional. The questionnaire and MCP adapter are separate implementation work. The library already supplies versioned persistence and location-aware diagnostics for the adapter. [Authoring roadmap](roadmap.md#agent-authoring-through-mcp)
- Aldisch as the first reference language remains open. Future translation takes English as input and uses a selected LingvaKit language as the target. [Product questions](requirements.md#product-questions) · [Translation roadmap](roadmap.md#english-to-lingvakit-translation)
- The modeling toolkit takes priority. The M3 checkpoint is preserved, and all generation work is postponed pending toolkit acceptance. Typed language relations already provide references between descriptions. [Product roadmap](roadmap.md)
