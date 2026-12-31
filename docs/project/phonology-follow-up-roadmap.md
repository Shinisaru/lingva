# Spoken phonology follow-up roadmap

The original eleven batches and follow-up batches 12–17 are delivered. Batch 18 adds structural changes across word boundaries. Pronunciation from generated forms is scheduled after completion of the grammar model layer. [Delivered roadmap](phonology-roadmap.md) · [Batches 16–17 verification](phonology-v21-v22-review.md#resolution) · [Grammar dependency](roadmap.md#pronunciation-from-generated-forms)

## Proposed sequence

| Batch | Scope | When to start |
| --- | --- | --- |
| 12 | Grammar-conditioned phonology | Implemented for supplied analyses. [Review fixes verified](phonology-v17-v18-review.md#resolution) |
| 13 | General word stress | Implemented for supplied syllabifications. [Review fixes verified](phonology-v17-v18-review.md#resolution) |
| 14 | Prosodic phrasing and intonation | Implemented for supplied groupings. [Review fixes verified](phonology-v19-v20-review.md#resolution) |
| 15 | More feature-based realization | Implemented for cross-word categorical voicing. [Review fixes verified](phonology-v19-v20-review.md#resolution) |
| 16 | Richer tone associations and processes | Implemented for authored associations, word-local docking and cyclic sandhi. [Review fixes verified](phonology-v21-v22-review.md#resolution) |
| 17 | Longer-range phonotactics | Implemented for nonlocal pairs in words and supplied roots. [Review fixes verified](phonology-v21-v22-review.md#resolution) |
| 18 | Connected speech across word boundaries | Implemented and verified. [Review resolution](phonology-v23-review.md#resolution) |

### 12. Give phonological rules grammatical context

- [x] Keep morpheme identity, boundary, and prosodic hosting addressable as pronunciation is derived. Keep grammatical membership distinct from the phonological word that hosts a form. Reuse existing form IDs where they identify the intended pronunciation.
- [x] Define how the phonology receives an already analyzed form, selects the applicable rule, and reports what it used. Specify the behavior when grammatical context is unavailable. Use the same rule across eligible forms. Leave parsing and selecting grammatical analyses to the grammar workstream.
- **Acceptance.** Given the same phonological form of Welsh `ei`, preserve the supplied possessor distinction and derive `ei gath` and `ei chath` from the same noun. Preserve `cath` in the citation control and keep the initial consonant of `beic` in `ei beic` ‘her bike’. Use the two published Chintang parses to check that a prefix can have a different phonological host while remaining in the same grammatical word. [Welsh mutation](https://api.pageplace.de/preview/DT0400.9781134969333_A24758916/preview-9781134969333_A24758916.pdf#page=16) · [Welsh non-alternating control](https://www.cambridge.org/core/books/abs/syntax-of-welsh/syntax-and-mutation/B574BA4A16E49E9F3776B2AB40C95AA7) · [Chintang foundation example](core-linguistic-model.md#independent-check-on-chintang)

### 13. Extend regular word-stress assignment

- [x] Define how varieties specify primary stress from either word edge and within a bounded window. Keep weight and lexical overrides explicit. Preserve the existing initial and weight-sensitive Hopi strategies.
- [x] Add metrical feet and regular secondary stress when the reference analysis requires them. Keep authored secondary stress and rules for deriving it independently testable.
- **Acceptance.** Derive regular Polish penultimate stress on supplied words of two, three, and four syllables. Use an explicitly authored exception to check preservation and replacement. In Inga, derive final stress for `yaˈwar` and penultimate stress for `ˈkančis`, where the two final codas differ in weight. Use Warao words of different lengths to check the direction and parity of alternating secondary stress. [WALS fixed stress, table 2](https://wals.info/chapter/14) · [Inga coda weight, example 7](https://wals.info/chapter/16#4.3) · [Warao rhythm, Kager Appendix A.2](https://roa.rutgers.edu/files/514-0402/514-0402-KAGER-0-0.PDF#page=15)

### 14. Represent prosodic phrasing and intonation

- [x] Let a reading supply more than one level of phrasing when its analysis calls for it. Identify accents, phrase-edge events, and the domain that a rule consults. Retain the current phrase-reading and alignment behavior for earlier profiles.
- [x] Keep categorical intonational annotation available to tonal and non-tonal varieties. Develop automatic accent placement or phrasing only against a documented contrast that requires derivation.
- **Acceptance.** Round-trip an English ToBI reading with an intermediate phrase edge inside an intonational phrase. Preserve distinct annotations at the two edge levels and keep their anchors after a controlled segmental change. Compare two supplied Seoul Korean groupings of the same words and check that post-obstruent tensing can consult the accentual phrase that contains the segments. Use a documented tensing contrast to test domain selection, with an explicit phone output if feature composition is unavailable. [ToBI phrasing guidelines](https://ocw.mit.edu/courses/6-911-transcribing-prosodic-structure-of-spoken-utterances-with-tobi-january-iap-2006/c928e56df120f4dad5060f66eb2ffde4_chap2_8.pdf#page=1) · [Jun, Korean accentual phrase, §3.1](https://linguistics.ucla.edu/people/jun/papers%20in%20pdf/Jun-Phonology1998.pdf#page=20)

### 15. Extend feature-based realization

- [x] Use a documented process to select the next writable feature and its target and donor classes. Specify the read stage, transcribe the changed feature, and preserve the other features. Define how a feature-based rule interacts with exact-phone rules and open context before adding either kind of overlap to a profile.
- [x] Apply class-based rules across a word edge when the process requires it. Keep categorical results and explicit transcription overrides usable. Treat measurement or synthesis of gradient timing and pitch as separate work.
- **Acceptance.** Model the Catalan voicing assimilation pattern with a reusable rule across word junctures. Exercise multiple target places or manners and both voiced and voiceless environments. Use a blocked juncture as a control and verify that only the licensed feature changes. [Catalan phonology, examples 13](https://www.upf.edu/documents/2843750/248422803/Catalan/f7490f0b-fe5e-bb4e-44ed-2d42cd7bbe6c#page=16)

### 16. Extend tone association and derivation

- [x] Introduce explicit tone occurrences and their associations, including floating tones, shared associations and ordered contours. Preserve lexical and derived links and distinguish missing annotation from explicit tonelessness.
- [x] Define word-local docking and ordered categorical sandhi using supplied groupings. Keep intonation readable alongside lexical and derived tone. [Version 21 model](swift-model-proposal.md#tone-association-and-cyclic-sandhi-in-version-21)
- **Acceptance.** Derive the tonal projection of the Kalabari imperative by docking grammatical HL on attested verb forms. Retain the base reading and lexical provenance. Exercise domain-sensitive sandhi on longer Mandarin T3 strings under different supplied groupings. [Kalabari imperative, table 2](https://www.phondata.org/index.php/pda/article/download/82/67#page=5) · [Mandarin phrasing and sandhi](https://journals.linguisticsociety.org/proceedings/index.php/amphonology/article/view/4881)

### 17. Model nonlocal phonotactic restrictions and preferences

- [x] Evaluate nonlocal pairs in the word or in a supplied radical sequence. Keep categorical validation, graded plausibility and pronunciation changes independent.
- [x] Expose both source positions for matches and violations. Give future root generation a scoring API that preserves the eligibility of attested roots. [Version 22 model](swift-model-proposal.md#nonlocal-phonotactics-in-version-22)
- **Acceptance.** Use a controlled categorical profile to compare nonadjacent segments inside a domain and across a domain boundary. Use an illustrative Arabic labial preference to rank controlled candidates and verify that the independently attested root `b-s-m` remains eligible. A broader coverage claim still requires held-out root data and calibrated weights. [Arabic root similarity and co-occurrence](https://www.phon.ox.ac.uk/jpierrehumbert/publications/similarity_OCP.pdf#page=1) · [Lane's lexicon, بسم](https://lisanulquran.net/lane/explorer/roots/0108-bsm)

### 18. Realize structural changes across word boundaries

- [x] Apply declared edits at adjacent word junctures. Support moving an existing final coda into the next onset, realizing a latent onset, and eliding a final single nucleus while transferring its onset. Select the eligible readings by lexical form and supplied phrasing.
- [x] Preserve segment provenance and surviving prosodic anchors across edits. Make hard breaks, unresolved structural choices and conflicting declarations explicit. Match every edit against one snapshot of the phrase before structural changes.
- **Acceptance.** Model the supplied French readings of `sept amis`, `les amis` and `l’ami`. Contrast each with the corresponding reading before `Hongrois`. Use `l’homme` and `le onze` as holdouts for lexical eligibility, and verify that a hard break blocks structural edits. [French liaison, enchaînement and elision](https://roa.rutgers.edu/article/view/719.html)

## Postponed tasks

- [ ] **Low priority · Richer prosody.** Extend stress and footing, automatic grouping or accent assignment, and productive tone association when a reference variety requires a pattern beyond the current model.
- [ ] **Low priority · Broader phonotactics.** Extend constraints to additional domains or patterns involving more than two occurrences when a reference variety requires them. Use the existing scoring API for root ranking and calibrate any language-specific profile against held-out data.
- [ ] **Nice to have · Automatic word-level pitch accent.** Generate a system like [Tokyo Japanese](stress-tone-research.md#what-requires-more-than-a-label) where a pitch drop can appear on a following particle. Distinguish final accent, no accent and missing information. Check an isolated word, an attached particle, a break that blocks the change and an unknown following context. Deferred under [D95](architecture.md#decision-register).
- [ ] **Very low priority · Nice to have · Three-way vowel length generation.** Revisit generating short, long and overlong contrasts only if a future authoring use case warrants it. The toolkit already represents overlong vowels. The current [generation plan](roadmap.md#step-6--ancestral-phonology) covers short–long contrasts.

## Review before implementation

For each batch, agree on the reference analysis and the expected result of a positive example and a control. Keep an independently selected case outside the design fixture. Review the Swift model, compatibility, and ownership of data before selecting a schema version. For persisted additions, require a configuration round trip and a diagnostic that identifies the offending field or occurrence. Use existing language files as compatibility fixtures.

The questionnaire and MCP adapter stay on their own workstream. Keep data and diagnostics usable by that adapter while maintaining LingvaKit’s independence from its transport. [Project roadmap](roadmap.md#agent-authoring-through-mcp)
