# Review of the uncommitted cross-constituent phonotactics contribution

Reviewed the working tree against `26aafb6`, including the new juncture models and tests. Four P2 findings and one P3 finding remain open.

### P2 · A necessarily word-internal coda receives phrase-edge uncertainty

Allow optional onset /p/, nucleus /i/, and optional coda /n/. Forbid /i/ next to coda /n/ in the final syllable of a word. Give the profile a phrase rule that changes [n] to [m] before the next word’s initial [p]. The isolated syllable /in/ can occur in /in.pi/, where its coda realizes as [n]. Every licensed placement of /in/ puts another syllable of the **same word** after it. Yet `realize(_:)` returns `.undetermined` for its coda.

The fragment evaluator computes the licensed margins, merges their local phone outcomes, then unconditionally treats the right edge as a possible word boundary. Apply the phrase rule only to completions that admit a word end, and merge their outcomes with the word-internal ones afterward. Include a control where the fragment can genuinely end a word and continuation before [p] can change its phone. [Fragment realization](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L625-L640)

### P2 · An unreachable word-anchored sequence rule gets no warning

In the same profile, a sequence rule matching /i n/ with `atEnd: true` cannot fire. The unanchored and start-only rules both have a witness in /in.pi/. All three produce empty `authoringDiagnostics`. The start anchor fails independently in a profile that forbids /s/ before nucleus /a/ in the initial syllable. There /a.sa/ witnesses unanchored /s a/, but a rule requiring it at the start also receives no warning.

The graph walk receives only the segment pattern. Restrict its starting nodes when `atStart` is set and require a word-end node for the last slot when `atEnd` is set. Test both anchors together on the same path as well as each anchor independently. [Diagnostic call site](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L555-L565) · [Sequence graph walk](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Syllable/LicensedJunctureContexts.swift#L48-L61)

### P2 · A stored-form juncture error can point to a different form

Save a version 16 file containing forms `007` and `7`. Change only the first form’s coda at index zero to violate a nucleus–coda restriction. `Language.load` identifies `/data/phonologicalForms/7/syllables/0/coda/0`. That path names the valid form. The offending coda is at `/data/phonologicalForms/007/syllables/0/coda/0`.

The dictionary coding key exposes both the literal string `007` and integer value `7`. Preserve the literal key when forwarding form validation errors, as the phrase decoder already does. The syllable and coda offsets should remain array indices. [Form error construction](../../LingvaKit/Sources/LingvaKit/Models/Phonology/PhonologicalForm.swift#L108-L116) · [Form and phrase decoding](../../LingvaKit/Sources/LingvaKit/Models/Language/Language.swift#L110-L136)

### P2 · A forbidden suffix makes the first parser result exponentially expensive

Allow empty onsets, nuclei /a/ or /aa/, and codas empty or /x/. Forbid nucleus /a/ before coda /x/ in the final syllable. A run of /a/ followed by /x/ has zero legal parses. Its prefix can be divided into one- and two-segment nuclei in a Fibonacci number of ways. The chart marks those divisions viable, and the iterator rediscovers the same forbidden suffix for each one before its first `next()` returns `nil`.

| Number of /a/ segments before /x/ | Unranked | Maximal onset |
| ---: | ---: | ---: |
| 20 | 4.3 ms | 4.4 ms |
| 24 | 29.8 ms | 30.4 ms |
| 28 | 204 ms | 210 ms |
| 32 | 1.38 s | 1.38 s |

These are optimized macOS runs through the public parsing APIs, including iterator construction. Account for juncture restrictions when determining suffix viability, or memoize failed suffixes with the boundary state needed to distinguish legal continuations. This should let both iterators reject the shared suffix once. [Chart construction](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+Syllabification.swift#L59-L77) · [Iterator restriction check](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+Syllabification.swift#L168-L174)

### P3 · Empty authoring diagnostics build the full juncture graph

Give a profile one coda–onset ban, unrestricted constituent patterns, and no allophonic, surface or sequence rules. Every read of `authoringDiagnostics` builds the inventory-wide graph, traverses it in both directions, and returns an empty array. In an optimized build this cost 6.5 ms for 64 phonemes, 26.4 ms for 128, and 104 ms for 256. The unrestricted slots connect every member to every other member, so doubling the inventory approximately quadruples the cost in this example.

Calculate the targets before constructing the graph. If both the targets and sequence rules are empty, return the already computed empty-class diagnostics. [Eager graph construction](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L550-L558) · [Unrestricted slots](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Syllable/LicensedJunctureContexts.swift#L181-L187)

### Verification

All 301 LingvaKit XCTest cases passed on macOS with Apple Swift 6.4.4. An independent enumerator agreed with both parsing modes on 1,116 inputs across 18 combinations of scoped bans, covering 23,248 legal parses. A reopened Cantonese profile accepted `yun`, `im`, `yut` and `ip`. The synthetic `yum` and `yup` each yielded zero parses and validation identified both offending segments. Valid profiles with numeric IDs also round-tripped through the versioned file, snake-case JSON, and XML and binary property lists.

## Maintainer response

I accept all five findings. They remain open for the batch 11 fix. The linguist confirmed the word-boundary and sequence-anchor interpretations below.

1. **P2 · Phrase-edge uncertainty.** In /in.pi/, the following [p] starts a syllable of the same word. With final /in/ forbidden, every legal completion of the fragment leaves its coda [n]. Preserve the local phone together with the word position that produced it. Apply open-right phrase processing only to word-final completions, then merge the results. Test the isolated /in/ against the complete /in.pi/ witness. With the final restriction lifted, check the two distinct outcomes, [n] at phrase end and [m] before a following word that starts with [p]. The isolated result in that control should be `.undetermined`.
2. **P2 · Sequence anchors.** Runtime matching checks both anchors, while the diagnostic walk receives only the pattern. Start the walk at a legal word start when required and check for a legal word end at the last slot when required. Report the first slot that loses all eligible paths. Cover the review’s /in.pi/ and /a.sa/ witnesses and a case where each anchor separately has a witness but the pair does not. For a vowel-plus-/n/ pattern, allow only /an/ and /in/ syllables, forbid initial /in/ and final /an/, and check /an.in/. Its two syllables witness the separate anchors, while neither syllable is a legal word on its own. Lifting the final /an/ ban makes the doubly anchored rule reachable.
3. **P2 · Stored-form error paths.** Preserve the literal dictionary key when forwarding form decoding and validation errors. The two zeros in `/data/phonologicalForms/007/syllables/0/coda/0` after the form ID are array indices. Test with both `007` and `7` present, corrupt only `007`, and assert the owning language and full path from `Language.load`. At the decoder level, assert that the form key has no integer index and both array offsets retain theirs.
4. **P2 · Parser rejection cost.** The current chart can mark a suffix viable using only the individual constituent patterns. Carry enough boundary information into suffix viability to reject a forbidden final contact once across equivalent prefixes. Preserve lazy enumeration, parse order and maximal-onset selection. Benchmark construction through the first `next()` at 20, 24, 28 and 32 /a/ segments followed by /x/, for both public parsing modes. Each should return `nil` without the reported Fibonacci growth. Include a licensed suffix control and retain the independent comparison of legal parses.
5. **P3 · Empty diagnostics cost.** Compute the effective rule targets and check for sequence rules before building either context graph. When both are empty, return the previously collected empty-target-class warnings. Benchmark the no-rule profile at 64, 128 and 256 phonemes. Check that a class rule with no members still warns and that a sequence-only profile still diagnoses an impossible slot.

## Resolution

All five findings are closed. All 310 LingvaKit XCTest cases passed under Apple Swift 6.4.4. Nine new regressions cover licensed phrase edges, separate and joint sequence anchors, literal stored-form IDs, parser rejection and empty-class warnings.

The optimized runs used Swift 6 whole-module optimization. Fixed timings are medians of seven batches after warm-up, with 100 parser calls or 10,000 diagnostic reads per sample. The parser benchmark includes sequence construction and the first iterator result. Every forbidden suffix returned zero parses. Both modes also found a valid first parse with a licensed suffix. An independent enumerator agreed on 1,116 inputs across 18 profiles and 23,248 legal parses. The enumeration order matched the reviewed build in both modes.

| /a/ segments before /x/ | Unranked before | Unranked after | Maximal onset before | Maximal onset after |
| ---: | ---: | ---: | ---: | ---: |
| 20 | 4.499 ms | 0.046 ms | 4.358 ms | 0.030 ms |
| 24 | 28.774 ms | 0.032 ms | 28.931 ms | 0.032 ms |
| 28 | 194.643 ms | 0.038 ms | 193.613 ms | 0.039 ms |
| 32 | 1,342.908 ms | 0.043 ms | 1,346.052 ms | 0.043 ms |

The diagnostics benchmark returned an empty array at every inventory size. The empty-class and sequence-only controls still returned their expected warnings.

| Inventory size | Empty diagnostics before | Empty diagnostics after |
| ---: | ---: | ---: |
| 64 | 6.269 ms | 0.081 µs |
| 128 | 22.962 ms | 0.073 µs |
| 256 | 94.900 ms | 0.072 µs |

The before timings come from rerunning the reviewer's optimized binaries.
