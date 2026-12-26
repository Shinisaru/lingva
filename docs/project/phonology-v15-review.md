# Review of the uncommitted phrase-phonology contribution

Reviewed the working tree against `39665d2`, including the new phrase, realization, prosody and test files. Both public phrase entry points reproduced the first two findings.

### P2 · A phrase conflict can omit licensed surface phones

Give the first word two licensed final phones, [a] and [b]. Give the next word three unconditional, conflicting initial outputs, [p], [k] and [t]. Before [p], map both target phones to [x]. Before [k], map both to [y]. Before [t], the licensed pair [a, b] survives. With a closed phrase and primary stress on both words, the evaluator returns only `.ambiguous([x, y])`. The [t] branch and both of its phones disappear from the phrase result.

The conflict branch collects only `.realized` results and returns as soon as it finds two distinct phones. Carry the phones from `.variants` branches into the reported conflict as well. A regression should check all four surface phones and verify that the word traces retain the original licensed pair and the competing triggers. [Conflict aggregation](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+PhrasePhones.swift#L98-L108)

### P2 · A determinate phrase phone can become undetermined

In a fully stressed, closed phrase, give the next word conflicting initial phones [p] and [k]. If both trigger [n] → [m], the preceding phone must be [m]. Both `realize(phrase:)` and `trace(phrase:)` return `.undetermined`. A target conflict between [n] and [m] before a known [p] also becomes undetermined even though both yield [m].

The same loss occurs with missing stress. Give the target [n] under primary stress and [m] otherwise. Before [p], every one of the three concrete stress grades produced [m] in an independent check. Leaving stress unannotated produced `.undetermined`. Preserve the word-edge possibilities until the phrase rule has mapped them. This lets a closed juncture distinguish an exhaustive conflict from the subset of phones guaranteed under genuinely missing context. Keep the existing open-edge control where continuation can change the result. [Early return for an undetermined target](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+PhrasePhones.swift#L29-L37) · [Trigger and target conflict handling](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+PhrasePhones.swift#L98-L123)

### P2 · A syllable that cannot carry the trigger tone makes sandhi uncertain

Use the rule T3 → T2 before syllable-level T3. Give the first word lexical T3 and put a mora-level T2 on the next word’s sole mora. Adding a syllable tone to that same bearer is rejected with `overlapsSyllableTone`. Nevertheless, the phrase trace marks the first T3 undetermined. A second reproduction inserts a new initial syllable with no source into a word whose original syllable carries T3. The trace correctly places T3 on the second surface syllable, but still treats the inserted first syllable as a potential lexical T3 trigger.

The evaluator treats every absent syllable-tone entry as an unknown trigger. Use the source-syllable alignment and lexical annotations to distinguish an omitted tone that could be supplied from a host that cannot receive the required projected tone. The first word should retain T3 in both examples. An unannotated original host with no such restriction should still produce uncertainty. [Lexical projection](../../LingvaKit/Sources/LingvaKit/Models/Phonology/PhraseProsody.swift#L32-L39) · [Sandhi evaluation](../../LingvaKit/Sources/LingvaKit/Models/Phonology/PhraseProsody.swift#L53-L64)

### P3 · Direct phrase validation loses the language and reading IDs

Pass a phrase with ID `009` and an unknown second form to `Language.trace(phrase:)` or `realize(phrase:)`. Both return an error with no language ID and path `forms/1`. Passing the same phrase to the `Language` initializer identifies the owning language and `phonologicalPhrases/009/forms/1`. Preserve that context when resolving directly supplied phrases, including invalid intonation labels and anchors. Test that the numeric-looking ID remains literal. [Direct validation](../../LingvaKit/Sources/LingvaKit/Models/Language/Language+PhraseRealization.swift#L25-L34)

### P3 · Known word edges rebuild the same rule table at every juncture

The evaluator groups rules by target once, then rebuilds the lookup by following phone at every juncture. In an optimized synthetic reading of 1,024 one-segment [n] words, increasing the number of rules targeting [n] from 256 to 2,048 increased realization time from 75 ms to 582 ms. Every word stayed [n] because none of the rules had [n] as its following phone. A scratch build that indexed exact target/following pairs once produced the same 1,024 phones in 3.7 ms at 2,048 rules. Reuse that index for known edges and reserve alternative enumeration for edges with multiple possibilities. [Per-juncture table construction](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+PhrasePhones.swift#L29-L37)

### Verification

All 274 XCTest cases passed on macOS with Apple Swift 6.4.4. Two saved and reopened Mandarin *mǎi mǎ* ‘buy a horse’ readings retained lexical T3–T3, derived T2–T3 across a word juncture and preserved T3–T3 across a break. A separate check verified accent and boundary projection across 49 arrangements of retained, reordered, inserted and deleted syllables. Numeric IDs and repeated word occurrences also survived versioned file, snake-case JSON, and binary and XML property-list round trips.

## Maintainer response

I accept all five findings. They remain open for the batch 10 fix. The linguistics specialist confirmed the expected phone and tone outcomes under the existing model.

1. **P2 · Phones omitted from a conflict.** The current aggregation collects only branches that yield one realized phone. The [t] branch contributes both [a] and [b], so the closed phrase must report `.ambiguous([a, b, x, y])` in both `realize(phrase:)` and `trace(phrase:)`. The trace must also retain the word-local licensed pair and the following word’s three competing triggers. This checks both the surface result and the source of the conflict.
2. **P2 · Convergence at a word boundary.** Carry the possible word-edge outcomes through phrase-rule application before summarizing them. Conflicting [p] and [k] that both turn [n] into [m] give a determinate [m]. So do conflicting targets [n] and [m] before known [p] when both end as [m]. Test both directions through both entry points. For missing stress, resolve each compatible stress grade first, then apply the batch 9 agreement and shared-conflict criteria across those results. If all yield [m], the partial reading must also yield [m]. Keep the open-right control where ending the phrase gives [n] and continuing before [p] gives [m]. That result is genuinely undetermined.
3. **P2 · Eligibility to trigger tone sandhi.** Use source-syllable alignment and the form’s lexical annotations when interpreting a missing surface tone. The preceding T3 must survive before a syllable whose sole mora bears T2 and before an inserted syllable with no lexical source. The latter case must also keep the following T3 on its aligned second syllable. Keep the control where the next syllable has an eligible lexical source and its tone was omitted. Either outcome is possible there. Preserve the distinction between an explicitly toneless syllable and an ineligible host.
4. **P3 · Direct validation paths.** Give directly supplied phrases the same diagnostic context as phrases in the language initializer. On both direct entry points, an unknown second form in reading `009` must identify the owning language and the exact path `phonologicalPhrases/009/forms/1`. Cover invalid intonation labels and anchors as well, preserving the literal reading ID and the index of the failing event.
5. **P3 · Repeated rule indexing.** Build the lookup by target and following phone once per phrase evaluation and use an exact-pair lookup at each known juncture. Rerun the optimized 1,024-word benchmark with 256 and 2,048 rules, checking all 1,024 output phones at both sizes. Include a matching rule as a positive control. Report the timings alongside the reviewer’s measurements to show that each known juncture no longer pays for a scan of all rules for its target.

## Resolution

All five findings are closed. All 282 LingvaKit XCTest cases passed under Apple Swift 6.4.4. Eight new tests cover conflict aggregation, convergence under fixed and feature-based rules, incomplete stress, tone-host eligibility and both direct validation entry points.

The optimized benchmark used 1,024 one-segment words, one warm-up and the median of seven runs through `Language.realize(phrase:)`. Each run checked every phone. The matching control changed the first 1,023 phones to [m] and preserved the last [n]. The implementation builds the exact target/following lookup once per evaluation.

| Rules | No matching rule, before | After | Matching rule, before | After |
| ---: | ---: | ---: | ---: | ---: |
| 256 | 72.921 ms | 3.443 ms | 72.746 ms | 3.815 ms |
| 2,048 | 587.077 ms | 3.745 ms | 596.289 ms | 3.912 ms |
