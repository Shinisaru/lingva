# Spoken phonology implementation roadmap

**Batch 10 review findings are closed. Batch 11 review fixes are verified.** [Batch 10 findings](phonology-v15-review.md) · [Batch 11 resolution](phonology-v16-review.md#resolution) · [Batch 11 scope](#11-add-cross-constituent-phonotactics)

The proposed extensions are tracked on the [spoken phonology follow-up roadmap](phonology-follow-up-roadmap.md).

The baseline is `a39247c`, configuration schema v5, and 82 passing LingvaKit tests. Given syllables with inventory IDs, the engine can already select phones using unordered individual and class rules, including local neighbours, stress, word edges and elsewhere phones. The checklist tracks the spoken phonology work for M1. Numbers indicate delivery preference. Prerequisites are stated where one batch consumes another's output. [Current model and fixtures](phonology-handoff.md) · [Project roadmap](roadmap.md)

**Dependencies.** Batches 1, 2 and 5 can start from v5. Stress assignment in batch 3 can use supplied parses while batch 4 builds on batch 2. Batches 6–8 share the surface representation and occurrence identity decisions. Batch 9 can begin conflict diagnostics on the current rule engine. Its lexical exceptions need a form identity. Batch 10 brings the tone and process work together across word boundaries.

### 1. Represent lexical tone on occurrences

- [x] Describe a variety's tone inventory and associate a tone with a particular syllable occurrence in an authored form. Embed each form and its syllable associations in the owning language configuration. Compare two occurrences with the same segment IDs independently. [Swift model and file format](swift-model-proposal.md#lexical-tone-in-version-6)
- [x] Define how the author records an unannotated bearer and, where the analysis requires it, an explicitly toneless bearer. Keep a specified mid tone distinguishable from either. Review the first API against a contour tone and a mora-bearing analysis before settling its ownership and cardinality.
- **Acceptance.** Round-trip Yoruba /bí/ ‘give birth’, /bī/ ‘ask’, and /bì/ ‘vomit’ using the same two phoneme IDs. Retrieve three different tone associations. In a synthetic repeated-syllable form, moving a tone changes only the selected occurrence. Reject a dangling tone or bearer reference at its source field. [Maddieson, *Tone*, §1](https://wals.info/chapter/13)

### 2. Validate language-specific phonotactics

- [x] Let a variety describe legal onset, nucleus and coda sequences with phoneme IDs and reusable classes. Support restrictions on combinations as well as constituent length. Keep syllabic consonants available to varieties that license them.
- [x] Validate an already parsed word and report the syllable, constituent and offending position. Distinguish an unknown inventory ID from a known phoneme used in an illegal sequence.
- **Acceptance.** The Darai example /bwak/ passes. A synthetic mutation replacing /w/ with an inventory stop fails at the second onset position under the documented Darai restriction. A variety without that restriction can accept the same sequence. [Maddieson, *Syllable Structure*, §2](https://wals.info/chapter/12)

### 3. Model syllable weight and stress on supplied parses

- [x] Expose primary, secondary and explicitly unstressed contexts to rule authors. Preserve the existing broad stressed condition and its behavior with unannotated input.
- [x] Describe weight criteria per variety. Represent mora occurrences where the selected analysis uses them, and extend tone association from batch 1 for a mora-bearing fixture. Add a stress assignment operation with an explicit policy for lexically supplied stress.
- **Acceptance.** A synthetic primary-only rule distinguishes primary and secondary stress and reports uncertainty for missing stress. Derive the documented stress for the Hopi examples with a light first syllable, an initially closed syllable, and an initially long vowel. Test the same closed-syllable shape under a long-vowel-only weight criterion. [Goedemans and van der Hulst, *Weight Factors in Weight-Sensitive Stress Systems*](https://wals.info/chapter/16)

### 4. Syllabify a sequence of inventory IDs

- [x] Use batch 2 to find legal parses. Define results for zero, one and several analyses, and expose any variety-specific preference separately. Preserve segment order and repeated occurrences.
- **Acceptance.** Under an English profile licensing both analyses of *pastry*, return both syllable divisions. Reject a synthetic sequence with no legal nucleus under its profile. Flattening each returned parse must recover the exact input IDs, and each parse must pass the batch 2 validator. Stress assignment can run afterward. [Maddieson, *Syllable Structure*, §1](https://wals.info/chapter/12)

### 5. Represent timing within complex segments

- [x] Describe the timing of nasal airflow, oral closure and laryngeal gestures within one inventory segment. Preserve simultaneous primary places and the existing ordered vowel qualities. Define feature tests for the timed distinctions the fixtures require.
- [x] Review which inventory features need an explicit unspecified value. Specify how those values participate in class tests, starting from the existing English and Hindi aspiration fixtures.
- **Acceptance.** In a synthetic comparison, a single prenasalized stop /ⁿd/ and a two-phoneme sequence /nd/ retain different occurrence counts after loading. A timed feature test distinguishes early nasal airflow from a fully nasal stop. A second fixture distinguishes glottalization timing while retaining oral place and manner.

### 6. Compose changes to surface features

- [x] Define a structured surface description and its relationship to the existing transcribed `Phone`. Specify the source of a target's initial features, how output transcription is obtained, and what happens if a required feature is unspecified.
- [x] Implement setting a feature and copying one from a selected neighbour. Specify how compatible changes combine and how incompatible writes are reported. Keep v5 fixed-phone rules and their overlap semantics available to existing configurations.
- **Acceptance.** In a synthetic profile, stress-conditioned lengthening and pre-nasal nasalization together produce [ãː]. Removing either trigger removes only its effect. A single place-copy process produces different nasal places before bilabial and velar stops and preserves unrelated target features.

### 7. Evaluate nonlocal contexts and process interaction

The [version 12 model](swift-model-proposal.md#nonlocal-selection-and-ordered-stages-in-version-12) specifies search, stage inputs, and the complete-word requirement for varieties with these processes.

- [x] Extend context selection to an eligible segment beyond the adjacent position, with a direction, domain, transparent material and blockers. Use batch 6 for feature spreading. Specify which occurrence supplies a value when several qualify.
- [x] For derived inputs, define explicit process stages and whether each stage reads the original form or the preceding result. Specify termination and expose the contributing rule and trigger occurrence. Preserve unordered evaluation for existing rule sets.
- **Acceptance.** A synthetic harmony fixture copies a vowel feature across a transparent consonant, stops at a blocker, and respects a word edge. A feeding fixture produces a second change only when the second stage can inspect the first stage's output.

### 8. Align inputs and outputs for sequence changes

- [x] Give a derived surface sequence an explicit correspondence to the input occurrences. Implement insertion and deletion first, followed by coalescence, splitting and reordering as separate tasks. Specify how syllable and tone associations follow surviving or newly created bearers.
- **Acceptance.** In synthetic examples, an inserted vowel has an output position and no source segment, an explicitly deleted input has no output segment, and an input lacking a realization rule still reports `.unmapped`. Trace two inputs to one coalesced output, one input to two outputs, and reordered repeated segments to their original occurrences.

### 9. Distinguish variation, conflicts and lexical exceptions

- [x] Represent explicitly licensed alternatives. Give editors a diagnostic for conflicting authored outputs, with the rules and targets involved. Keep uncertainty caused by missing context distinguishable from either outcome.
- [x] Specify an exception lookup using a stable form or lexical-entry identity. Coordinate that interface with the future lexicon. Use two fixture form IDs to exercise it independently of dictionary implementation.
- **Acceptance.** Two forms with identical phoneme IDs can differ because one has an exception. For one fully specified occurrence, show separately an intentional pair of variants and an accidental conflict. Loading a v5 overlap preserves its existing ambiguous result.

### 10. Add phrase-level phonology

- [x] Represent an ordered phrase with explicit phonological-word boundaries. Implement a profile-defined cross-word process using the context and alignment work above. Specify how an isolated word behaves when the necessary external context is missing.
- [x] Associate intonational events with occurrences and phrase boundaries. Extend lexical tone processing to a sourced case of spreading or tone sandhi, retaining the underlying associations alongside derived forms.
- **Acceptance.** A synthetic cross-word assimilation operates inside its phrase and stops at a specified boundary. The same word presented alone reports uncertainty where the following context matters. Two intonational readings of the same words preserve their lexical tone associations.

### 11. Add cross-constituent phonotactics

- [x] Let a variety forbid a pair of underlying phoneme occurrences at a named juncture within one phonological word. Within a syllable, check onset–nucleus or nucleus–coda. Between consecutive syllables, check coda–onset. Match the last phoneme on the left and the first on the right, using the existing inventory ID, feature or class matchers. An empty constituent supplies no match. A word boundary ends the check.
- [x] Specify how a declaration can be restricted to a word edge. Distinguish the position of a syllable in its word from the position of a segment inside its constituent. Test the same juncture at an edge and word-internally. A complete one-syllable word is both initial and final. An isolated fragment leaves its word position open.
- [x] Apply the same restrictions to supplied parses, stored forms and syllabification candidates after checking the individual constituent patterns. Maximal-onset preference must retain a shorter legal onset when a longer one would violate a constraint. Use only jointly licensed contexts when checking rule reachability, conflicts and possible neighbours of an isolated syllable.
- [x] Identify the violated declaration and both offending occurrences by syllable, constituent and position. Round-trip the declarations, locate invalid inventory or class references in configuration errors, and preserve earlier profiles with no cross-constituent restrictions.
- **Synthetic acceptance.** License coda /s/ and onset /t/ separately, then forbid /s.t/ across a syllable boundary. Reject /as.ta/ and accept /as.ka/ and /an.ta/. For the same input /asta/, retain /a.sta/ when /st/ is a licensed onset. With only /as.ta/ licensed by the individual patterns, the contact restriction leaves zero parses. The two words /as/ and /ta/ remain legal next to each other.
- **Documented nucleus–coda example.** For a profile of the published Cantonese finals chart, accept the Jyutping finals `yun` and `im`. Both constituent choices are independently available, but the chart has no `yum` entry. Use that combination as the synthetic negative control for this profile. [Linguistic Society of Hong Kong, Jyutping finals chart](https://lshk.org/jyutping-scheme/)

### Delivery and review

For each batch, the linguist specifies the analysis, a positive example and a counterexample. The Swift engineer proposes the affected public entry points, configuration shape and migration behavior before implementation. For later batches illustrated with synthetic examples, select a documented variety example with the linguist before declaring linguistic coverage. Reserve a second example outside the design fixtures for independent review.

Each persisted feature needs a round trip, malformed-input diagnostics with source paths, and compatibility checks for previously supported configuration versions. Run the LingvaKit suite for implementation acceptance and record the result in project status. The Product Manager reviews consequential API and schema decisions, particularly tone ownership, surface-feature composition and the alignment result for sequence changes.
