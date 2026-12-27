# Review of tone association, cyclic sandhi and nonlocal phonotactics

Reviewed the uncommitted batches 16 and 17 against `ebea311`, including the five new model files and four new test files. **I recommend changes before acceptance.** All 384 macOS XCTest cases passed. Independent public clients reproduced seven correctness issues and two lower-priority issues.

## P2 · Later sandhi cycles reuse a trigger eliminated by an earlier cycle

Use the rule `3 → s before 3` on three one-syllable words `3 ? 3` with ordinary word boundaries. Group them as `[3] [? 3]` in the first cycle and as one group in the second. If the middle tone starts as 3, it becomes s in the first cycle. Starting as s or explicitly toneless also leaves no 3 to trigger the initial word in the second cycle. Every completion preserves initial 3. Leaving the middle unannotated gives initial `.undetermined` with alternatives 3 and s.

The [cycle evaluator](../../LingvaKit/Models/Phonology/Phrase/PhraseToneTrace.swift#L136-L170) skips an unknown target and then admits every trigger when that target becomes a donor. Preserve consistent choices across cycles while keeping the missing annotation visible. A second regression can catch loss of correlation even when the donor never changes. With A and B swapping before X in two identical groups, `A ?` always returns to A. The trace currently allows B as well.

## P2 · Appending to an unknown host can report the wrong final tone

Append a floating H to the first of two words. Give the second word H and apply `H → L before H`. With a toneless first word, the floating occurrence ends as L. With lexical L, the contour L.H is ineligible for categorical sandhi and the floating occurrence stays H.

With the host unannotated, the summary says `.undetermined`, yet `toneTrace.realized` gives the occurrence only H and `toneTrace.undetermined` is empty. The [incomplete category](../../LingvaKit/Models/Phonology/Phrase/PhraseToneTrace.swift#L70-L75) can trigger a rule but [cannot undergo one](../../LingvaKit/Models/Phonology/Phrase/PhraseToneTrace.swift#L142-L165). Carry the single-tone and contour possibilities through sandhi. Preserve the occurrence ID on both outcomes and expose the uncertainty in the [final associations](../../LingvaKit/Models/Phonology/Phrase/PhraseToneTrace.swift#L97-L120).

## P2 · An empty tone analysis changes a preceding word's pronunciation

Start with A followed by `/i.a/`. Mark only the mora of `/a/` with X. Rewrite `/i.a/` to retain the first syllable and segment while inheriting the second segment's mora. Apply `A → B before A`. Annotating the first input syllable of the second word with A gives B on the preceding word. Marking it toneless gives A. Both controls agree with and without a phrase analysis.

Leaving that syllable unannotated correctly gives `.undetermined` without an analysis. Adding just `toneAnalysis: .init()` gives `.specified("A")`. The [surface mora check](../../LingvaKit/Models/Phonology/Phrase/PhraseToneTrace.swift#L61-L81) rules out a syllable tone that could have displaced the incoming mora tone. Use [source eligibility](../../LingvaKit/Models/Phonology/Phrase/PhraseProsody.swift#L69-L74) and add a parity test for an empty analysis.

## P2 · A valid mora address depends on unrelated material later in the syllable

Give `/ai/` one nucleus, specify one mora for `/a/`, leave the count of `/i/` unknown and delete final `/i/` by sequence rule. A form-level H on mora zero survives. Supplying the same H as a lexical phrase occurrence fails both at language construction and during direct phrase tracing with `missingMoraCount` for `/i/` at position 1.

[Phrase validation](../../LingvaKit/Models/Phonology/Phrase/PhraseToneAnalysis.swift#L133-L147) counts the whole syllable. Reuse the [form validator's prefix lookup](../../LingvaKit/Models/Phonology/Word/PhonologicalForm.swift#L379-L394). Keep a negative test for mora one, whose existence actually depends on the unknown count.

## P2 · Phrase projection assigns unresolved mora tones to surface bearers

Give the first source mora lexical H in the form and identify that same H with one phrase occurrence linked to that mora. Two sequence rules expose disagreement within a single trace.

- Split `/a/` into two outputs that both inherit its mora. The word trace keeps H in `unresolvedMoraTones`. The phrase trace assigns H to both output moras, creating a spread that the reading never declared.
- Move the mora of `/a/` into the surviving, explicitly toneless syllable of `/a.i/`. The word trace leaves H unresolved. The phrase trace reports both a toneless syllable and H on its contained mora.

[Projection](../../LingvaKit/Models/Phonology/Phrase/PhraseToneTrace.swift#L232-L254) follows every alignment edge. Apply the [existing unique-destination and overlap rules](swift-model-proposal.md#sequence-correspondence-in-version-13) to each authored source link before combining targets. Keep unresolved links in the original analysis. Retain the positive case where one occurrence explicitly links to several distinct source bearers.

## P2 · A forbidden word fragment still passes validation and weight calculation

Forbid ordered `/a … t/` in a word with exactly one intervening segment. Use a syllable with nucleus `/a/` and coda `/bt/`. Complete-word validation rejects it and syllabification returns no parses. Both `Syllable.validate(in:)` and `weight(of:)` accept it. No surrounding context can repair the internal violation.

[Complete-word validation](../../LingvaKit/Models/Phonology/Phonology.swift#L760-L770) checks the ban. [Fragment validation](../../LingvaKit/Models/Phonology/Phonotactics/Phonology+Junctures.swift#L66-L76) skips it. Check internal hard word violations before accepting a fragment and require a legal placement when edge constraints force surrounding material. Keep finite penalties and rules requiring an explicit root analysis out of this rejection path.

## P2 · Impossible neighbors affect realization and authoring diagnostics

Keep the same ban, use inventory `a b t x` and realize `/b/` as [w] before word-internal `/t/`, [b] elsewhere. The fragment `/ab/` returns `.undetermined`. Ending the word there or following with any of `a b x` gives [b]. Only the forbidden `/ab.t/` would give [w].

Now give `/b/` two explicit rules, [b] after `/a/` and [w] before `/t/`. The only context where they can conflict is forbidden, yet `authoringDiagnostics` reports `.conflictingOutputs`.

Both [fragment realization](../../LingvaKit/Models/Phonology/Phonology.swift#L730-L747) and [diagnostic context selection](../../LingvaKit/Models/Phonology/Phonology.swift#L653-L675) need to consider hard word rules. Check that the fragment and both neighbors can occur together. Converting the ban to a finite penalty should restore both the uncertainty and the conflict.

## P3 · A search with zero matches takes quadratic time

Declare a listed, forbidden word pair `a … b` with gap `0...Int.max`. Put the only b first and follow it with copies of a. The [pair search](../../LingvaKit/Models/Phonology/Phonotactics/Phonology+NonlocalPhonotactics.swift#L70-L96) tests every remaining offset for each a despite having already classified the endpoints.

| Copies of a | Release evaluation | Release word validation |
| ---: | ---: | ---: |
| 1,024 | 65 ms | 66 ms |
| 2,048 | 261 ms | 255 ms |
| 4,096 | 1,016 ms | 1,021 ms |
| 8,192 | 4,093 ms | 4,105 ms |

A scratch implementation indexed matching offsets in domain order and searched the allowed interval. At 8,192 it took 4.22 ms and 5.67 ms respectively and retained the single hit for `/ab/`. Preserve match order, deduplication for overlapping selectors and distance in root positions.

## P3 · New overloads break existing Swift function references

The bindings `let validate = reading.validate` and `let buildProsody = PhraseProsody.init` compile against the baseline. Both are now ambiguous because of the new [validation method](../../LingvaKit/Models/Phonology/Phrase/PhonologicalPhrase.swift#L152-L160) and [initializer](../../LingvaKit/Models/Phonology/Phrase/PhraseProsody.swift#L28-L36). Fully labeled calls still work. Consider a distinct method name and a named factory for the new entry points. If accepting the source break, document the explicit references `reading.validate(forms:profile:)` and `PhraseProsody.init(intonation:tones:)`.

## Verification

- Apple Swift 6.4.4 on macOS ran 384 XCTest cases with zero failures. The Release build succeeded.
- An independent check enumerated 256 four-word inputs over 3, s, toneless and missing, each with 27 nested two-level groupings. It filled each missing tone once per reading and applied simultaneous changes at each level. Of 6,912 readings, 24 disagreed on an annotated word. All fully specified readings agreed.
- Independent pair enumeration agreed on 600 word and root projections against 144 declarations, including both orders, overlapping selectors and extreme gap bounds.
- Versions 21 and 22 passed versioned file, snake-case JSON, XML and binary property-list checks. The literal phrase ID `03` survived and an unknown tone was located at `/data/phonologicalPhrases/03/toneAnalysis/occurrences/0/tone`.

## Maintainer response

I accept all nine findings. The linguist confirmed the expected tone derivations, mora projection and legal word contexts.

1. **P2 · Correlated sandhi cycles.** Bind each missing category once per compatible reading. Let later cycles read the resulting category from the previous snapshot, and compare outcomes after the final cycle. Keep the missing input annotation visible even when the derived result of a neighboring bearer is known. Add both the `3 ? 3` eliminated-trigger case and the twice-applied A/B swap before X. A single swap should still report uncertainty. Rerun the 6,912-reading oracle.
2. **P2 · Sandhi after incomplete docking.** Derive both possibilities for the same grammatical H occurrence. A lexically toneless host gives a single H that can become L. A lexical L gives L.H, whose grammatical target stays H. On the unannotated host, retain the incomplete marker and report H and L as alternative final values with the same occurrence ID. A control without sandhi should retain the known H on an incomplete contour.
3. **P2 · Empty analysis parity.** Determine whether a missing syllable category could supply a trigger from the authored source and its annotations. A mora arriving from another syllable can coexist with uncertainty about a syllable tone that would displace it. Test that an empty `toneAnalysis` gives the same answer as the legacy path for unknown, specified and explicitly toneless hosts. Keep controls for a host with its own mora annotation and for an inserted syllable.
4. **P2 · Prefix-based mora address validation.** Share the form validator's incremental mora lookup with phrase validation. Mora zero of `/ai/` can be validated from the known count of `/a/`. Mora one still depends on the unknown count for `/i/`. Exercise both owning-language construction and direct phrase tracing, with the original field path on failure.
5. **P2 · Unique mora projection.** Apply the word trace's unique-destination and syllable-overlap rules to each authored source mora before combining projected targets, including source annotations supplied only in the phrase. Keep the source link and identity visible when a copied mora has two destinations or its destination overlaps a syllable annotation. Test both cases and retain the positive case of one tone explicitly linked to several distinct, independently projectable source moras.
6. **P2 · Hard bans in fragment validation.** Check pairs internal to the fragment in the common validation path used by `Syllable.validate(in:)` and `weight(of:)`. Preserve both offending locations. When an edge-scoped juncture rule makes the fragment invalid as a whole word, require a legal embedding consistent with the constituent patterns. Test both a legal medial placement and a case where every required continuation violates the hard word rule. Keep finite penalties and root-scoped constraints without a supplied root analysis as controls.
7. **P2 · Joint context for realization and diagnostics.** A neighbor choice or a diagnostic conflict needs one complete word that witnesses the whole context. In the review's fragment, exclude the continuation through `/t/` and return [b]. The two conflicting rules should remain separately reachable in legal words while their impossible conjunction produces no conflict. Converting the ban to a finite penalty must restore both the uncertainty and the conflict. Reuse the constituent and juncture graph with memoized hard-rule state, so cyclic graphs and unbounded gap declarations need no arbitrary word-length cutoff. Include a control where the blocked endpoint lies beyond the immediate margin.
8. **P3 · Range-indexed pair search.** Index matching endpoint offsets in domain order and search only the allowed interval for each left endpoint. Preserve pair order and deduplication for overlapping selectors. Compute gaps in the selected word or radical projection and handle `Int.max` safely. Rerun the 600-projection comparison and the optimized zero-match benchmark at all four sizes, with `/ab/` as a positive control.
9. **P3 · Swift function references.** Preserve both legacy unqualified bindings. Give the new phonology-aware validation a distinct name and expose trace-aware prosody construction through a named factory. Compile a separate Swift client using the original bindings and the new entry points.

## Resolution

All nine findings are closed. All 401 LingvaKit XCTest cases passed, including 17 new regressions. The independent oracles agreed on all 6,912 sandhi readings, all 600 word and root projections against 144 pair declarations, and all 980 fragment outcomes. An importing Swift 6 client type-checked the legacy unqualified function references and the new named entry points. Both configuration versions also passed versioned file, snake-case JSON, and XML and binary property-list checks.

The Release benchmark used Apple Swift 6.4.4. Both versions returned zero matches at every size and found the expected violation on `/ab/`. Evaluation and word validation times are medians of five runs in milliseconds.

| Copies of `a` | Evaluation before | Evaluation after | Validation before | Validation after |
| ---: | ---: | ---: | ---: | ---: |
| 1,024 | 66.337 | 0.638 | 65.480 | 0.851 |
| 2,048 | 257.333 | 1.261 | 257.924 | 1.720 |
| 4,096 | 1,035.930 | 2.374 | 1,034.778 | 3.131 |
| 8,192 | 4,163.036 | 3.864 | 4,123.312 | 5.057 |
