# Review of grammar-conditioned phonology and word stress

Reviewed the uncommitted batches 12 and 13 against `284881a`, including the new Swift files and five test files. I recommend changes before acceptance. The macOS run passed 331 of 332 XCTest cases. The first finding accounts for the failure.

## P2 · Snake-case JSON fails to reopen profiles with grammatical rules

Encoding a populated `GrammaticalPhoneRule` with `.convertToSnakeCase` writes `preceding_morpheme_id`. Foundation’s `.convertFromSnakeCase` presents that key as `precedingMorphemeId`. The strict container expects `precedingMorphemeID` and throws an unknown-field error. This breaks the standalone rule and languages containing it under both versions 17 and 18. [Rule decoding](../../LingvaKit/Models/Phonology/Grammar/GrammaticalPhoneRule.swift#L19-L23) · [Failing round trip](../../Tests/LingvaKitTests/GrammaticalPhoneConfigurationTests.swift#L22-L26)

Use the existing treatment of `toneID` as a precedent. Accept the converted spelling when decoding bare values, reject conflicting spellings, and keep the canonical spelling in versioned files. Check both versions with at least one populated rule. [Existing key handling](../../LingvaKit/Models/Phonology/Word/PhonologicalForm.swift#L340-L346)

## P2 · Repeated occurrences of one vowel can cause an unnecessary stress error

Use /a.a/ with both nuclei referring to one inventory ID. Set `.weightSensitive(edge: .start, window: 2, fallbackOffset: 0, weight: .longVowel)`. Short /a/ selects the first syllable by fallback. Long and overlong /a/ select it as the first heavy syllable. With `.unmarked`, both stress entry points throw `indeterminateVowelQuantity` even though every specified value of that inventory field gives initial stress. [Window search](../../LingvaKit/Models/Phonology/Prosody/Phonology+Prosody.swift#L83-L104) · [Inventory quantity](../../LingvaKit/Models/Phonology/Phoneme/Phoneme.swift#L28-L32)

The search considers a later candidate able to displace the fallback even when making that candidate heavy would also make the earlier fallback heavy. Track which unmarked inventory IDs the fallback depends on while checking the remaining candidates. Cover the mirrored end-edge case and a control with two distinct unmarked IDs, where either position can win.

An independent check tried 6,800 combinations of words up to four syllables, both directions, windows of one to four syllables and every valid fallback. It resolved each unknown inventory quantity consistently across its occurrences. The implementation threw in 232 cases with a unique answer and agreed in all other cases.

## P2 · The Chintang fixture gives the prefix `kha-` its own word as host

Both cited parses put the phonological word containing `u` immediately after `kha`. The published analysis allows one prefix to host another. The fixture assigns `kha-` host indices 0 and 1, which point back to `kha` itself. Its assertions check only the changing host of `u-`. Set the two `kha-` hosts to 1 and 2 respectively and assert that both resolve to `u`. Keep the checks for `u-` attaching to `ya` and `cepte`. [Fixture and assertions](../../Tests/LingvaKitTests/AnalyzedPhonologicalPhraseTests.swift#L15-L31) · [Bickel et al., §6.1, examples 48–50′](https://www.eva.mpg.de/documents/Linguistic%20Society%20of%20America%2C%20MUSE/Bickel_Prefix_Language_2007_1554937.pdf#page=25)

## P2 · Mandatory hosting forces an unsupported attachment for the stem

The Chintang stem has material in two phonological words. Its two spans already record those locations. The initializer additionally requires one host for the entire stem, so both readings assert an attachment to `ya`. The source establishes the prefix attachments and the two stem domains. It supplies no single attachment of that kind for the whole stem. A caller cannot leave this relation unasserted while providing the required full segment coverage. [Occurrence API](../../LingvaKit/Models/Phonology/Grammar/AnalyzedPhonologicalPhrase.swift#L5-L19) · [Project evidence criteria](core-linguistic-model.md#original-independent-test-criteria) · [Bickel et al., §6.1, example 49](https://www.eva.mpg.de/documents/Linguistic%20Society%20of%20America%2C%20MUSE/Bickel_Prefix_Language_2007_1554937.pdf#page=24)

This needs a model decision before the public API settles. Allow an analysis to omit an unsupported host relation, validate every supplied index, and verify through the public trace that both prefix links and the two stem spans survive without a fabricated stem host.

## P3 · Existing Swift method references become ambiguous

The following client code type-checks against `284881a`. Both bindings fail with “ambiguous use” against the working tree because the analyzed overloads reuse the same argument labels. Direct calls with an explicitly typed phrase still work. [Realization overloads](../../LingvaKit/Models/Language/Language+PhraseRealization.swift#L3-L14) · [Trace overloads](../../LingvaKit/Models/Language/Language+PhraseRealization.swift#L21-L28)

```swift
let realize = language.realize(phrase:openRight:)
let trace = language.trace(phrase:openRight:)
```

Consider a distinct first label such as `analyzedPhrase:` for the new entry points. If retaining the overloads, document the source migration alongside the enum switch changes. An existing client can disambiguate by declaring the function type, for example `let trace: (PhonologicalPhrase, Bool) throws -> PhraseRealizationTrace = language.trace(phrase:openRight:)`.

## P3 · Standalone stress declarations can save values that fail to reopen

`JSONEncoder` successfully writes `.fixed(edge: .start, offset: -1)`, a weight-sensitive rule with a zero window, and `PrimaryStressRule.Weight.matchingCoda([])`. Decoding those bytes back to their original types throws at `offset`, `window` and `codas` respectively. The enclosing `Phonology` initializer catches all three, so the risk concerns clients authoring standalone declarations. Check the same intrinsic constraints before encoding and report the invalid field in the encoding path. [Rule encoder](../../LingvaKit/Models/Phonology/Prosody/PrimaryStressRule.swift#L26-L45) · [Weight encoder](../../LingvaKit/Models/Phonology/Prosody/PrimaryStressRule.swift#L143-L156)

## P3 · Repeated morphemes rescan the same target rules

The matcher groups rules by preceding morpheme ID, then filters and sorts the choices again for every occurrence. On an optimized synthetic reading of 1,024 one-segment words with a shared trigger and 2,048 exact-target rules, realization took 31 ms in the review build. A separate comparison with a per-reading cache reduced realization from 32.2 to 4.0 ms and tracing from 32.9 to 5.2 ms. Both produced the expected 1,023 selected phones and trace applications. [Selection loop](../../LingvaKit/Models/Language/Language+PhraseRealization.swift#L83-L109)

Cache matching declarations and the resulting phone choice by preceding morpheme ID and target phoneme ID within the reading. Build the occurrence indices and input addresses separately for each application. Keep a repeated-form regression that checks those addresses across a prosodic break.

## Verification

The release build succeeded with Apple Swift 6.4.4. Default versioned JSON and both XML and binary property lists round-tripped populated version 17 and 18 profiles. Ten malformed-file checks returned the expected language IDs and field paths. An independent comparison of 160 analyzed readings confirmed phone outputs and trace evidence across variation, conflicting grammar rules, lexical overrides, copied and replaced segments, deletion, breaks and phrase assimilation. Warao stress and foot placement also agreed with the alternating pattern for lengths one through ten.

## Maintainer response

I accept all seven findings. The linguist confirmed the stress and Chintang interpretations below. The failing round trip is part of the acceptance gate for both batches.

1. **P2 · Grammatical rule JSON.** Follow the existing `toneID` handling. Encode `precedingMorphemeID` and accept Foundation’s `precedingMorphemeId` spelling for bare values. Reject both spellings in one record and require the canonical spelling in versioned files. Check a standalone rule, a populated grammar-only profile, and a populated profile with the expanded stress fields. Verify the snake-case round trips and the error path for a converted key in a versioned file.
2. **P2 · Repeated vowel quantity.** Treat quantity as one inventory value shared by all occurrences of the same ID. Return stress when all compatible quantity assignments agree. With the window and fallback in the review, /a.a/ must select the first syllable from the start edge and the last from the end edge, even if /a/ has unmarked quantity. Two independent unmarked vowel IDs must still report uncertainty when either position can win. A direct weight query still reports unresolved weight in the absence of other evidence. Exercise both public stress entry points and rerun the 6,800-case oracle with the same inventory-wide assignments.
3. **P2 · Chintang prefix hosting.** In reading (50′a), assert that `kha-` selects host index 1. In (50′b), assert index 2. Both indices resolve to the word containing `u`. Keep the separate expectations for `u-` hosting with `ya` and `cepte`, and assert both links in the public analyzed trace.
4. **P2 · Unasserted hosting.** Make `prosodicHost` an optional word occurrence index. Omission means the supplied analysis makes no hosting assertion. A supplied index still has to resolve, and segment spans still have to cover the full input. In the Chintang regression, leave the stem’s host unasserted and verify that both of its spans, its grammatical membership, and the documented prefix links survive in the public trace. Apply index validation generically and leave language-specific attachment constraints to the supplied analysis.
5. **P3 · Method references.** Give the new overloads the first label `analyzedPhrase:`. The untyped bindings in the review must compile against the existing `phrase:openRight:` methods. Update the new callers and document the distinct labels.
6. **P3 · Encoding invalid stress declarations.** Apply the intrinsic stress constraints when encoding standalone values. Reject negative offsets, nonpositive windows, fallbacks outside the window, and empty coda selector lists. Assert the failing field in `EncodingError`, including a malformed weight nested inside a rule. Keep valid standalone round trips as controls.
7. **P3 · Repeated grammar matching.** Reuse the choice and its contributing declarations for each preceding morpheme ID and underlying target phoneme ID within a reading, including empty matches. Compute break eligibility and construct trace addresses for each occurrence. Check repeated forms on both sides of a prosodic break, then rerun the optimized 1,024-word, 2,048-rule benchmark for realization and tracing. Verify 1,023 selected phones and trace applications in the connected benchmark.

## Resolution

All seven findings are closed. All 337 LingvaKit XCTest cases passed, including five new regression tests. The independent stress oracle agreed on both public entry points across all 6,800 cases, eliminating 232 spurious uncertainties. A supplemental 23,360-case check covered multi-segment nuclei and coda weight. The independent 160-reading grammar comparison also passed.

The optimized benchmark used Apple Swift 6.4.4 with whole-module optimization. Each execution verified 1,023 selected phones and trace applications on a reading of 1,024 words with 2,048 rules. The table gives medians of five runs.

| Operation | Before | After |
| --- | ---: | ---: |
| Realize | 29.545 ms | 4.762 ms |
| Trace | 30.122 ms | 5.802 ms |
