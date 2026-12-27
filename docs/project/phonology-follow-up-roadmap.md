# Spoken phonology follow-up roadmap

The original eleven batches are delivered. This roadmap proposes follow-up work for deriving pronunciations from grammatical forms and for describing varieties whose patterns exceed the current model. The order reflects likely impact on productive use. A reference variety can bring a later batch forward when its acceptance case requires it. [Delivered roadmap](phonology-roadmap.md) · [Batch 11 verification](phonology-v16-review.md#resolution)

## Proposed sequence

| Batch | Scope | When to start |
| --- | --- | --- |
| 12 | Grammar-conditioned phonology | Implemented for supplied analyses. [Review fixes verified](phonology-v17-v18-review.md#resolution) |
| 13 | General word stress | Implemented for supplied syllabifications. [Review fixes verified](phonology-v17-v18-review.md#resolution) |
| 14 | Prosodic phrasing and intonation | Implemented for supplied groupings. [Review findings and response](phonology-v19-v20-review.md#maintainer-response) |
| 15 | More feature-based realization | Implemented for cross-word categorical voicing. [Review findings and response](phonology-v19-v20-review.md#maintainer-response) |
| 16 | Richer tone associations and processes | Start when a tonal reference variety needs it. Use batch 12 for grammatical tone and batch 14 for grouping-sensitive sandhi. |
| 17 | Longer-range phonotactics | Start when a reference variety needs nonlocal validation or when generation needs to rank plausible roots. Root-scoped checks need root addresses from grammar or an explicitly supplied root analysis. |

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

- [ ] Introduce explicit tone occurrences and their associations when a variety requires a tone with no initial bearer, a tone linked to several bearers, or a contour formed from several tonal targets. Preserve lexical versus derived association and distinguish missing annotation from explicit tonelessness.
- [ ] Define the domain and order of each supported spreading, docking, or sandhi process. Use authored grouping first where grammar-derived phrasing is unavailable. Keep intonation readable alongside lexical and derived tone.
- **Acceptance.** Derive the documented Kalabari imperative by associating a grammatical HL melody with the attested verb forms while preserving their segments. Retain the base reading as a control. Use documented longer Mandarin T3 strings with different groupings to exercise domain-sensitive sandhi separately from grammatical tone association. [Kalabari grammatical tone](https://www.cambridge.org/core/journals/phonology/article/theoretical-approaches-to-grammatical-tone/B7296E6D5AE8335821CF1C7A802D5B8D) · [Mandarin phrasing and sandhi](https://journals.linguisticsociety.org/proceedings/index.php/amphonology/article/view/4881)

### 17. Model nonlocal phonotactic restrictions and preferences

- [ ] Identify the domain, participating occurrences, and intervening material a variety can consult. Keep categorical validation separate from graded plausibility and from rules that change a pronunciation.
- [ ] Define how the author identifies the participating occurrences and how diagnostics point back to them. Preserve valid lexical exceptions. Give root generation access to graded preferences when the generation workstream needs candidate ranking.
- **Acceptance.** Use a controlled categorical profile to compare nonadjacent segments and test that the same combination remains possible across a domain boundary. For the Arabic verbal-root case, require a graded result: a similarity-based preference ranks controlled candidates as expected while leaving attested exceptions eligible. Check the pattern against held-out root data before making any coverage claim. [Arabic root similarity and co-occurrence](https://www.phon.ox.ac.uk/jpierrehumbert/publications/similarity_OCP.pdf#page=1)

## Review before implementation

For each batch, agree on the reference analysis and the expected result of a positive example and a control. Keep an independently selected case outside the design fixture. Review the Swift model, compatibility, and ownership of data before selecting a schema version. For persisted additions, require a configuration round trip and a diagnostic that identifies the offending field or occurrence. Use existing language files as compatibility fixtures.

The questionnaire and MCP adapter stay on their own workstream. Keep data and diagnostics usable by that adapter while maintaining LingvaKit’s independence from its transport. [Project roadmap](roadmap.md#agent-authoring-through-mcp)
