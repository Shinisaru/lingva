# Review of connected speech across word boundaries

Reviewed uncommitted batch 18 against `5fff565`, including four new model files and three new test files. **I recommend changes before acceptance.** The 416 macOS tests passed. Independent Swift clients reproduced the following issues against the fresh package build.

## P2 · Exact phone conditions can hide a possible edit or reject a safe reading

Before an onsetless word, give a coda conflicting outputs [p] and [t] at every stress level and add [s] under primary stress. Request `moveCoda(Phone("s"))`. Primary stress reports structural ambiguity. Secondary and unstressed readings retain the coda. With stress unannotated, both phrase APIs silently retain the coda. The [conflict summary](../../LingvaKit/Models/Phonology/Syllable/SyllableRealization.swift#L23-L31) contains only the guaranteed [p] and [t], so the [structural matcher](../../LingvaKit/Models/Phonology/Phrase/Phonology+ConnectedSpeech.swift#L132-L141) incorrectly rules out [s].

The reverse also occurs. Give the coda [t] under primary stress and [d] otherwise. A move restricted to [g] cannot apply. Missing stress still raises `.unresolved`. The shape is determined even though the phone is uncertain.

The same problem arises after phrase rules. In `/at # a # a/`, change the middle [a] to [e] after [t] within a named group. Restrict elision of the middle word to [i]. All four placements of the two group breaks keep the syllable. Omitting the tier throws at boundary 2. Changing the condition to [e] is a positive control with two genuine elisions.

Keep the possible edge readings through the [handoff to connected speech](../../LingvaKit/Models/Language/Language+PhraseRealization.swift#L135-L140). Evaluate the edit against each compatible post-phrase reading before summarizing. Preserve a shared shape even if the remaining phones differ.

## P2 · An open edge reports uncertainty when no following form can receive a coda

Store `/at/`, `/ta/` and `/a/`. Allow movement from `/at/` only before `/ta/`. Its occupied onset blocks the move and the other forms are excluded. All three complete readings preserve [t]. An open singleton `/at/` throws `.unresolved(boundary: 1, ruleID: "move")`. Excluding all three forms reproduces the error.

The [open-edge check](../../LingvaKit/Models/Phonology/Phrase/Phonology+ConnectedSpeech.swift#L105-L115) checks only the preceding selector and left phone. Require a possible continuation satisfying the following selector, receiving onset and phone condition together. For example, if [t] changes to [d] only before [n], moving [d] only before a stored vowel-initial form is impossible. Keep the error for a move of [t] before an eligible onsetless form.

## P2 · Lexical mora tones lack a final projection unless the caller adds a tone analysis

Give `/at/` lexical H on the vowel mora and L on the coda mora, and give the following `/a/` lexical H. Use a word rule that changes [t] to [d] while inheriting its mora, then move [d] to the next onset. With `toneAnalysis: .init()`, the pre-edit associations are H, L, H and the two surviving vowel moras retain H, H.

Omit that empty analysis and the same segments move. Both phrase-level tone traces are now nil. The word traces retain the original tones, but callers must reconstruct which links survived from the segment origins. The [early return](../../LingvaKit/Models/Phonology/Phrase/PhraseProsody+ConnectedSpeech.swift#L18-L23) skips all mora projection in this case. Expose the surviving lexical associations for edited phrases even without authored phrase occurrences. Test parity with the empty analysis and leave the original word evidence intact. [Version 23 projection contract](swift-model-proposal.md#connected-speech-in-version-23)

## P2 · Bare decoding can overlook a required field in a version 23 profile

Start with a v23 profile containing `phrasePhonology.connectedSpeechRules: []` and a word ban on adjacent `/a a/`. The file loads and reports one violation. Delete `nonlocalRules`. The versioned loader rejects the missing field at `/data/phonology/nonlocalRules`. Decoding the same phonology directly with `JSONDecoder` succeeds and the pair is legal. A nonempty connected-speech array correctly requires the field in both paths.

[Bare decoding](../../LingvaKit/Models/Phonology/Phonology.swift#L437-L447) relies on the [minimum writable version](../../LingvaKit/Models/Phonology/Phrase/PhrasePhonology.swift#L161-L166), which discards the presence of the empty array. Use the presence of the v23 key to enforce prior mandatory fields on input. Keep minimum-version selection for export. Extend the [existing missing-field test](../../Tests/LingvaKitTests/ConnectedSpeechConfigurationTests.swift#L5-L21) with this case.

## P3 · Standalone form realization disagrees with an open singleton

With movement of [t] licensed before a stored onsetless form, the eligible two-word reading moves [t] and a blocked reading retains it. The open singleton reports unresolved movement. [Standalone form realization](../../LingvaKit/Models/Language/Language.swift#L218-L230) returns final [t] unconditionally, although the [standalone contract](swift-model-proposal.md#phrase-phonology-in-version-15) leaves following context open. Apply the same visible-edge check to stored forms, or explicitly document and test an exception if structural edits are intended to require phrase calls.

## P3 · A configuration can be constructed with dangling form references

Use a rule restricted to form `007`. [Language construction](../../LingvaKit/Models/Language/Language.swift#L30-L66) with an explicit empty forms dictionary rejects the reference. Omitting that dictionary accepts it. The throwing [configuration initializer](../../LingvaKit/Models/Language/Configuration/LanguageConfiguration.swift#L27-L45) succeeds as well. Only saving then raises `EncodingError`. Keep the existing nonthrowing initializer source-compatible and validate references at the throwing configuration boundary with the language ID and selector path.

## P3 · Unknown forms lose their source location

Store forms `007` and `008`. Decode `following.forms` as `["008", "009", "007"]`. The error names `009` but the path ends at `following/forms`. [Reference validation](../../LingvaKit/Models/Phonology/Phrase/PhrasePhonology.swift#L168-L177) selects a missing ID from a set. Preserve the input order through validation so the path ends at `following/forms/1`, as it already does for duplicate elements. Test both selector roles with unsorted IDs.

## P3 · Selectors exclude an existing category of form IDs

A form whose literal ID is the empty string saves and reopens successfully. Both `.only([form.id])` and `.excluding([form.id])` fail before lookup. The [decoder](../../LingvaKit/Models/Phonology/Phrase/ConnectedSpeechRule.swift#L90-L101) and [programmatic validation](../../LingvaKit/Models/Phonology/Phrase/ConnectedSpeechRule.swift#L160-L167) reject the ID itself. Keep restricted selections nonempty and resolve their members using the stored form ID rules.

## P3 · Every eligible boundary scans every lexical rule

Use 1,024 distinct onsetless words and one insertion rule per preceding form. Each of the 1,023 boundaries receives [z]. The [candidate search](../../LingvaKit/Models/Phonology/Phrase/Phonology+ConnectedSpeech.swift#L64-L79) checks all 1,024 rules at each boundary. Release medians over five runs were 57.35 ms for realization and 58.06 ms for tracing. One unrestricted rule producing the same phones took 7.04 ms and 6.21 ms respectively.

Index positive lexical selectors once per reading and combine candidates with unrestricted and exclusion rules in declaration order. Retain the current conflict order and verify each inserted segment's rule ID.

## Verification

- Apple Swift 6.4.4 on macOS ran 416 XCTest cases with zero failures, including the 15 new cases. The Release build succeeded.
- An independent client assigned each of three stress levels one of the seven nonempty subsets of [t, d, s], then tested exact movement for each of [t, d, s, g]. Both phrase APIs agreed on all structural outcomes. All 4,116 explicit-stress cases matched expectations. Of 1,372 unannotated cases, 390 raised unnecessary errors and 18 silently missed ambiguity.
- Versioned JSON, snake-case JSON, XML and binary property lists round-tripped with literal numeric IDs. An importing Swift 6 client type-checked the prior trace initializer, scoped profile initializer and four plain and analyzed phrase method references.

## Maintainer response

I accept all nine findings. The linguist confirmed the expected structural readings, the scope of open continuation checks, and the treatment of lexical mora tones.

1. **P2 · Exact guards need the compatible post-phrase readings.** Capture edge evidence for structural rules with exact guards, even in profiles without phrase phone substitutions. Carry the word-local alternatives and the phrase rule outcomes through to structural matching. Evaluate each edit in a compatible reading with its stress, donor choices and phrasing decisions held consistent. Keep the shared structure when only the phones differ. A conflict summary that guarantees [p] and [t] can still admit [s] in some readings. Keep genuinely missing evidence distinguishable from disagreement among known phones. Test the missed [s] movement, the impossible [g] movement, and the [i] versus [e] elision controls under supplied and omitted grouping. Rerun the 4,116 explicit-stress and 1,372 missing-stress cases through both phrase APIs.
2. **P2 · An open edge needs a plausible successor.** Check eligible stored forms against their realized receiving onsets and the preceding phone outcome that the same successor permits. The caller's supplied analysis continues to govern the visible prefix. Unseen successors use their stored forms. Use that search to determine the visible structure and preserve the existing open phone summary when the shape is fixed. Test that an overt-onset selection and a selection excluding every stored form both preserve the visible coda. Check that [d] induced only before [n] cannot license movement before a vowel-initial form. Keep an eligible onsetless continuation that genuinely leaves movement unresolved.
3. **P2 · Project lexical mora tones on edited phrases.** Use the same projection path with an absent or empty phrase tone analysis whenever structural edits affect the lexical tier. Retain the original H, L, H associations as pre-edit evidence and expose the surviving H, H on their correct final moras. Preserve the word traces and the distinction between lexical annotations and authored phrase tone occurrences.
4. **P2 · Infer mandatory input fields from the key that was read.** Recognize `connectedSpeechRules: []` as a v23 input declaration when determining which predecessor fields are mandatory. Keep the minimum writable version based on the model's content. Test empty and populated arrays in bare and versioned decoding, with a retained word-ban control after a successful decode.
5. **P3 · Stored forms share the open-edge contract.** Route stored-form realization and tracing through the same structural eligibility check as an open singleton. Keep the complete singleton as the citation control. Exercise both stored-form APIs when a continuation can move the coda and when every stored continuation leaves it in place.
6. **P3 · Validate selectors when constructing a configuration.** Keep the existing nonthrowing `Language` initializer and enforce reference validation at the throwing `LanguageConfiguration` boundary. Report the owning language and the selector path before saving. Cover both the entry-based and language-array construction paths.
7. **P3 · Preserve selector array offsets on load.** Retain authored order long enough to validate form references and produce a typed array offset. Keep `Set` membership in the model and deterministic encoding. Verify both selector roles with unsorted numeric-looking IDs and assert that the missing member in the review example ends at `following/forms/1`.
8. **P3 · Accept every supported literal form ID.** Require a nonempty restricted selection and resolve its members under the same ID rules as stored forms. Include an empty-string form ID in both `.only` and `.excluding`, then round-trip the rule and verify that each selection behaves as declared.
9. **P3 · Index lexical candidates.** Index positive form selections and combine them with unrestricted and exclusion declarations in original order. Check that conflicts and insertion provenance continue to identify the same rules. Rerun the five-run optimized benchmark for realization and tracing with 1,024 restricted declarations, verifying every inserted segment's rule ID and the unrestricted-rule control.

## Resolution

All nine findings are closed. All 431 LingvaKit XCTest cases passed, including 15 new regressions. The independent structural eligibility oracle agreed on all 4,116 explicit-stress readings and 1,372 readings with missing stress through both phrase APIs. Its 390 unnecessary errors and 18 missed ambiguities are gone. A supplemental oracle agreed in 192 open-edge scenarios by comparing both phrase and stored-form APIs against explicit complete readings. The Release build succeeded, and an importing Swift 6 client type-checked the earlier initializers and phrase method references.

The optimized benchmark used Apple Swift 6.4.4 and a 1,024-word reading. Each execution checked the full phone output and the rule ID of each inserted segment in the trace. The table gives milliseconds as medians of five interleaved before and after runs, with each run reporting the median of five calls.

| Rules | Realize before | Realize after | Trace before | Trace after |
| ---: | ---: | ---: | ---: | ---: |
| 1 unrestricted | 4.293 | 4.497 | 4.775 | 4.905 |
| 64 restricted | 7.120 | 3.786 | 7.532 | 4.245 |
| 256 restricted | 17.248 | 3.977 | 17.692 | 4.386 |
| 1,024 restricted | 55.913 | 4.702 | 56.103 | 5.076 |
