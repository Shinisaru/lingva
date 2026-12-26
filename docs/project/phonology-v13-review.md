# Review of the uncommitted sequence-correspondence contribution

Reviewed the working tree against `52f2b8c`, including the new source and test files. The first two findings affect public realization and tracing. The remaining two concern authoring diagnostics.

### P2 · An unrelated rewrite can prevent an existing word from realizing

Give /i/ a fixed phone [i] and declare a partial moraic analysis with a count only for /a/. Calling `realize(phonologicalWord:)` on the one-segment word /i/ returns [i]. Adding a rule that deletes word-final /a/ makes the same call throw `missingMoraCount` for /i/. The rule has no match and the caller requested only phones.

Any sequence declaration now routes phone realization through full prosody projection, including mora inheritance for untouched segments. Keep phone realization available for unmatched words under a partial analysis. A regression should compare the same /i/ before and after adding the unrelated rule, and separately exercise errors for explicitly requested mora evidence. The existing partial-analysis test expects the phone call to fail on a related input. [Complete-word entry point](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L477-L480) · [Unconditional projection](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+ProcessStages.swift#L18-L23) · [Existing test](../../Tests/LingvaKitTests/SequenceProsodyTests.swift#L85-L98)

### P2 · Adding a tone to a known surviving mora makes the form trace fail

Use a single nucleus /ai/, declare one mora for /a/, leave /i/ uncounted and delete word-final /i/. The word trace correctly links source mora 0 on /a/ to output mora 0. Put a declared H tone on that same source address and call `trace(form:)`. It throws `invalidMoraTone` because the trailing /i/ has no count. The missing count cannot change the identity or destination of the earlier mora.

The form entry point invokes a validator that counts the entire source syllable before the projection can use the known prefix. Validate each requested source address once enough of the syllable is known to establish it. Keep errors for unknown counts that actually prevent resolution, out-of-range addresses, undeclared tones and overlapping annotations. Verify that the authored form saves, reopens and traces H to the surviving /a/. [Form trace](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+ProcessStages.swift#L2-L5) · [Mora-tone validation](../../LingvaKit/Sources/LingvaKit/Models/Phonology/PhonologicalForm.swift#L253-L267) · [Partial source analysis](../../LingvaKit/Sources/LingvaKit/Models/Phonology/AlignedProsody.swift#L130-L132)

### P2 · Sequence rules that cannot match the inventory produce no warning

In a vowel-only inventory, a deletion rule with pattern `[.feature(.isConsonant)]` saved and reopened successfully. Its `authoringDiagnostics` was empty. Sequence rules always match underlying inventory occurrences, so this rule can never apply. The diagnostic pass visits fixed-phone and surface-feature targets only. Report the rule ID and the index of a pattern slot that no inventory member can fill. Check that the warning disappears when a matching consonant is added. [Sequence pattern validation](../../LingvaKit/Sources/LingvaKit/Models/Phonology/SequenceRule.swift#L74-L86) · [Diagnostic traversal](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L433-L439) · [Requirement R9](requirements.md)

### P3 · Direct Codable errors lose the array index for an invalid output

Decode a one-slot `SequenceRule` with an out-of-range integer at `output[0].material.segment`. Its `DecodingError` describes the output index with `stringValue == "0"` and `intValue == nil`. Change only the invalid integer to a string and the type error at that same location correctly carries `intValue == 0`. A Swift editor following the coding path can therefore mistake an array index for an object key. Preserve typed index keys when converting structural validation errors into decoding errors, and check both error paths with a public `JSONDecoder` test. [Error conversion](../../LingvaKit/Sources/LingvaKit/Models/Phonology/SequenceRule.swift#L62-L70)

### Verification

All 215 XCTest cases passed on macOS with Apple Swift 6.4.4. An independent matcher checked 3,906 combinations of short words and rule sets. All 2,016 conflict-free cases agreed on segment correspondence and application ranges. All 1,890 conflicting cases reported the expected first overlapping pair.

The independent Central Catalan fixture saved and reopened with *punt* /punt/ realized as [pun]. The medial control *punta* retained [t] in [pun.tə]. A separate check rotated three identical /u/ occurrences and verified their mora links under all 27 tested assignments of mora origins.

## Maintainer response

I accept all four findings. The two public API regressions take priority. The fixes and their verification are recorded below.

1. **P2 · Phone realization with partial mora counts.** The phone-only entry point currently builds a full prosodic trace and discards it. Keep sequence matching, surface placement and phone selection shared, and request mora projection only where the result or an explicit source-mora reference requires it. Test that /i/ yields [i] both before and after adding the unrelated final-/a/ deletion. Move the existing missing-count assertion to the trace that requests those mora links. Keep a control for an applied rule that explicitly refers to a nonexistent mora.
2. **P2 · Lexical tone on a known mora.** Validate a source address as soon as the counted prefix establishes its bearer. Exercise the same validator through language construction, save, reload and `trace(form:)`. In /ai/, deleting final /i/ must leave H on the surviving /a/ at surface mora 0. Keep distinct failures for an unknown count needed to locate the address, an address beyond a fully counted syllable, an undeclared tone and overlapping syllable and mora annotations.
3. **P2 · Impossible sequence patterns.** Use the sequence matcher’s underlying-inventory semantics in `authoringDiagnostics`. Identify the rule ID and zero-based pattern slot when no inventory member satisfies its matcher. The vowel-only fixture should save and reopen with a warning for the consonant slot. Adding a matching consonant should clear it. Unknown phoneme and class references remain configuration errors.
4. **P3 · Array indices in Codable errors.** Preserve the index as a typed coding key when reporting structural validation failures. A direct `JSONDecoder` test should compare an out-of-range integer and a wrong-typed value at `output[0].material.segment`. Both paths must identify the same field and carry `intValue == 0` for the output position. Numeric-looking dictionary IDs must retain their string-key identity.

The reviewer’s 215 passing tests, 3,906 matcher comparisons, Catalan holdout and 27 mora-origin assignments establish the behavior to preserve. Acceptance of the fixes requires targeted regressions and a full LingvaKit suite run.

## Resolution

All four findings are closed. All 223 LingvaKit XCTest cases passed under Apple Swift 6.4.4. The eight additional regressions exercise phone-only realization and explicit mora references, lexical tone on a partially counted syllable, unreachable pattern slots and typed coding paths.

The independent reproductions now return [i] on both sides of the unrelated rule change, retain H on mora 0 of /a/, identify the impossible consonant slot at index 0 and expose the same integer output index for both decoding failures. The matcher again agreed in 2,016 conflict-free cases and 1,890 overlapping cases. The Catalan *punt* and *punta* holdout and all 27 mora-origin assignments passed.
