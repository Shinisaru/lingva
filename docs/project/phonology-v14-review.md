# Review of the uncommitted variation and lexical-exception contribution

Reviewed the working tree against `95af190`, including the new source and test files.

### P2 · The realization API cannot return a saved lexical exception with partial mora counts

A variety gives /i/ its usual phone [i] and declares a mora count only for /a/. A one-segment form overrides /i/ to [ɪ] and has no lexical tones or sequence rules. The form saves and reopens. Bare-word realization returns the general [i]. Both form-aware entry points request a full prosody trace and throw `missingMoraCount` for /i/. No public realization call returns the authored [ɪ].

Provide a phone-only realization path that accepts the form or its stable ID and passes its exceptions through to the existing evaluator. Keep the full trace’s checks for requested mora evidence and the phone path’s validation of explicit mora references. A regression should save and reopen the example and check both the form-specific [ɪ] and the general [i]. [Form lookup](../../LingvaKit/Sources/LingvaKit/Models/Language/Language.swift#L135-L138) · [Realization paths](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+ProcessStages.swift#L3-L29)

### P2 · An unreachable variation gets no warning when its target is licensed elsewhere

License only single-vowel nuclei and empty onsets and codas. Give a vowel a variation conditioned on `.inConstituent(.coda)`. The vowel is licensed as a nucleus, but the variation cannot apply anywhere in the variety. The public `authoringDiagnostics` result is empty.

The diagnostic pass computes the target’s licensed occurrences, then checks the variation’s conditions without using them. Check for an occurrence satisfying the conditions before treating the variation as reachable. Test that enabling a coda slot for this vowel removes the warning. [Variation diagnostic](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L485-L500) · [Existing licensed-context check](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+AllophonicDiagnostics.swift#L70-L83)

### P2 · Conflict diagnostics spend seconds comparing mutually exclusive rules

Give one target a fixed rule for each possible following phoneme ID, with a different output per rule. No two rules can apply to the same occurrence. With 64, 128, 256 and 384 rules and the same number of inventory members, an optimized `authoringDiagnostics` call took approximately 37 ms, 228 ms, 1.50 s and 4.62 s respectively. Each run returned zero warnings. This cost also affects existing fixed-rule varieties.

Each unequal-output pair triggers an inventory search even when the pair requires two different IDs on the same neighbour. Reject that contradiction before enumerating contexts. At 384 rules, a scratch build with this check returned the same result in 33 ms. Keep a positive control with two declarations that share a realizable context. [Pair comparison](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+AllophonicDiagnostics.swift#L13-L28) · [Inventory search](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+AllophonicDiagnostics.swift#L81-L83)

### P3 · Swift construction loses the location of invalid variation conditions

Construct two variation groups and give one a next-neighbour condition referring to an unknown class. The initializer throws only `unknownPhonemeClass(id: "ghost")`. The file loader locates the same error at `variationRules/<target>/0/conditions/0/matches/value`. A programmatic authoring client needs the target, rule and condition to identify the answer to correct. Use the canonical encoding order to attach the location during construction, as the surface-profile validator already does. [Variation validation](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L220-L224)

### Verification

All 245 XCTest cases passed on macOS with Apple Swift 6.4.4, and the release build succeeded. An independent check of 512 profiles agreed with the evaluator on 1,536 fully specified stress cases, 512 unannotated words and 512 isolated syllables. The Mojeño Trinitario forms *vich’o* and *wich’o* retained their distinct initial phones after saving and reopening. The former licensed [v] and [β], and the latter selected [w].

Swift clients with exhaustive switches over `Phonology.Diagnostic` also need cases for `.conflictingOutputs` and `.unreachableVariation`, alongside the documented `.variants` addition to `PhoneRealization`. [Public diagnostic cases](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L3-L12)

**Open semantic question.** Two unconditional fixed rules yield conflicting [a] and [e]. A primary-stress rule adds [i]. With unknown stress, the result is `.ambiguous([a, e])`. Adding an unconditional variation licensing exactly [a, e] changes that result to `.undetermined`, although every concrete stress grade still produces the same conflict as before. The v14 model specifies the shared-phone guarantee for fixed-only profiles. Clarify whether authors should retain that guarantee when every completion of a mixed profile also conflicts. [Partial-context selection](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L865-L889)

## Maintainer response

I accept all four findings. They remain open for the batch 9 fix. The 245 passing tests and the Mojeño Trinitario round trip establish behavior to preserve.

1. **P2 · Form-specific phone realization.** Add `Phonology.realize(form:)` and `Language.realize(formID:)` returning surface syllables. Share the existing evaluator and pass the form’s exceptions through its phone-only path. After save and reload, both calls should return [ɪ] for the exceptional form and bare-word realization should return [i]. A full trace should still report the missing count on /i/. An applied sequence rule with an invalid explicit mora reference must still fail during phone-only realization.
2. **P2 · Unreachable variation.** Check whether the target has a licensed occurrence satisfying all of the variation’s conditions together. For a vowel licensed only in nuclei, report `.unreachableVariation` with the original coda-conditioned declaration. Adding a coda slot for that vowel should clear the warning. Keep the existing target-level diagnostic for a phoneme with no licensed occurrence anywhere.
3. **P2 · Conflict-check cost.** Two different exact IDs required on the same adjacent occurrence are mutually exclusive. Recognize that contradiction before searching the inventory. Different IDs on *opposite* sides can co-occur and still need the contextual check. Rerun the optimized benchmark at 64, 128, 256 and 384 rules, verify zero conflicts throughout, and include a positive control that identifies both competing declarations. The reviewer measured 4.62 seconds at 384 rules and 33 ms with the proposed shortcut.
4. **P3 · In-memory validation paths.** Report the literal target ID, rule index, condition index and failing reference for unknown neighbour classes and phonemes. Use canonical encoding order for Swift sets and retain authored array order when loading a file. A regression with multiple declarations should compare the initializer’s path with the path from loading the same canonically ordered data.

**Mixed rules and unknown stress.** After consulting the linguist, I recommend extending the existing shared-phone guarantee to mixed profiles. In the review example, every stress grade gives conflicting outputs including [a] and [e]. Only primary stress adds [i]. Unknown stress should therefore yield `.ambiguous([a, e])` both before and after the unconditional variation is added. This is a proposed change to the current evaluator.

| Outcomes across all compatible completions | Proposed result |
| --- | --- |
| Every completion conflicts, with at least two phones common to all conflicts | `.ambiguous` with those shared phones in deterministic order |
| Every completion conflicts, with fewer than two shared phones | `.undetermined` |
| Every completion licenses the same complete set of variants | `.variants` with that set |
| Some completions license variants and others conflict, even over identical phones | `.undetermined` |
| Every completion licenses variants, but their sets differ | `.undetermined` |

**Swift compatibility.** The version 14 model now lists all three new cases relevant to exhaustive switches. [Compatibility note](swift-model-proposal.md#variation-and-lexical-exceptions-in-version-14)

## Resolution

All four findings are closed. All 253 LingvaKit XCTest cases passed under Swift 6.4.4. Reopened form-specific and general realizations now work with partial mora counts. Diagnostics check all conditions on the same licensed occurrence and give in-memory neighbour reference errors their canonical rule and condition paths.

The conflict benchmark used the reviewer's same following-neighbour rule for each inventory ID, compiled with Swift 6 whole-module optimization. Each row returned zero warnings before and after the change. The opposite-side neighbour control still reports the two conflicting declarations.

| Rules and inventory members | Before | After |
| ---: | ---: | ---: |
| 64 | 51.87 ms | 2.33 ms |
| 128 | 254.03 ms | 6.83 ms |
| 256 | 1,474.12 ms | 19.68 ms |
| 384 | 4,509.34 ms | 38.96 ms |

The evaluator now returns the shared-phone intersection when all completions conflict and at least two phones survive. The revised 512-profile oracle agreed on all 1,536 specified stress cases, 512 partial words and 512 fragments. The Mojeño Trinitario pair passed after reopening, including form-specific [w] with a partial mora analysis.
