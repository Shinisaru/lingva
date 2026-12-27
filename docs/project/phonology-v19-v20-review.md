# Review of nested phrasing and cross-word voicing

Reviewed the uncommitted batches 14 and 15 against `c111fa6`, including the new voicing implementation and four test files. I recommend changes before acceptance. All 357 macOS XCTest cases passed. Independent checks reproduced the following issues.

## P2 · An omitted tier can hide a result shared by every reading

Give the first word licensed final alternatives [g, k] and the second licensed initial alternatives [a, b]. Within an accentual phrase, change [a] to [b] after [g] and [b] to [a] after [k]. Joined and split readings both return `.variants([a, b])`. Omitting the tier incorrectly returns `.undetermined`.

Let the preceding word end in a fixed-rule conflict between [k] and [g]. In a shared intonational phrase, give initial [p] the output [x] after [k] and [y] after [g]. Add an accentual-phrase rule that also writes [z] after [k]. Both public phrase APIs give the following results.

| Accentual grouping | Observed output for [p] |
| --- | --- |
| Split | `.ambiguous([x, y])` |
| Joined | `.ambiguous([x, y, z])` |
| Omitted | `.undetermined` |

The omitted reading should retain `.ambiguous([x, y])`. The evaluator summarizes the [k] branch before combining it with [g], losing [x]. Across 256 combinations of these two tiers, two competing donors and four rule choices per context, 84 omitted-tier results lost a conflict shared by both concrete readings. [Donor evaluation](../../LingvaKit/Models/Phonology/Phrase/Phonology+PhrasePhones.swift#L122-L140) · [Conflict contract](../../LingvaKit/Models/Phonology/Syllable/SyllableRealization.swift#L23-L31)

The same ordering problem occurs across directions. Use just the two intonational rules above on a one-phone middle word. Let the following word trigger [b] under primary stress and [c] otherwise. The concrete outputs are conflicts containing [x, y, b] or [x, y, c]. Unannotated stress returns `.undetermined`. Combine the competing writes for each complete reading before finding the phones guaranteed across readings. Cover both examples through `realize` and `trace`. [Two-direction evaluation](../../LingvaKit/Models/Phonology/Phrase/Phonology+PhrasePhones.swift#L339-L355)

## P2 · An unspecified donor can erase licensed variants or a guaranteed phone

Give final [p] the counterpart [b]. License three onset alternatives, one voiced, one voiceless and one of unspecified voicing. The first two already supply both [b] and [p]. Assigning the third donor either voice yields `.variants([b, p])`. Leaving it unspecified returns `.undetermined` through both phrase APIs.

A conflict also loses evidence. Give the target competing [p] and [s], with counterparts [b] and [z]. Give the onset competing [n] and [u], classify [n] as voiced, and add an exact rule preserving [p] before [u]. A voiced [u] yields a conflict over [b, p, z], and a voiceless [u] yields [b, p, s, z]. An unspecified [u] returns only [b, z], dropping the exact override that applies in both cases.

The evaluator reduces the unspecified donor to a summary in isolation. Combine all donor alternatives under each compatible voicing assignment before checking agreement. An independent table of 576 fully classified cases agreed with the implementation. Comparing the corresponding 288 unspecified cases with the two concrete assignments exposed 57 discrepancies, 33 with licensed donor variants and 24 with conflicting donors. [Scenario reduction](../../LingvaKit/Models/Phonology/Phrase/Phonology+PhrasePhones.swift#L122-L148) · [Voicing alternatives](../../LingvaKit/Models/Phonology/Phrase/Phonology+PhrasePhones.swift#L256-L274)

## P2 · Open right edges miss exact rules before a nucleus

License coda variants [b, p], classify [n] as a voiced donor, and declare an exact [b] → [p] rule before [n]. Before onset [n], voicing sends [p] to [b] and the exact rule sends [b] to [p], preserving the set. Before nuclear [n], only the exact rule applies, producing [p] alone. Both continuations are legal in the probe.

An open singleton phrase returns `.variants([b, p])` through both APIs. The standalone form and isolated syllable give the same answer. They should return `.undetermined` because the two continuations differ. For an open right edge, evaluate the exact-only possibility as well as an onset eligible to donate voicing and the absence of a following word. [Word and fragment handling](../../LingvaKit/Models/Phonology/Phrase/Phonology+PhrasePhones.swift#L2-L17) · [Open and known phrase edges](../../LingvaKit/Models/Phonology/Phrase/Phonology+PhrasePhones.swift#L52-L60)

## P2 · Decoding a truncated phonology can silently disable secondary stress

Encode a bare `Phonology` with `.initial`, `alternatingSecondaryStress: true`, and either a scoped rule or voicing assimilation. Remove just `alternatingSecondaryStress`. The new phrase declarations establish a minimum schema of 19 or 20, yet `JSONDecoder` accepts the object and sets the missing Boolean to `false`. On three syllables with preserved final primary stress, the first syllable loses secondary stress and the foot at `0..<2` disappears. Versioned file loading correctly rejects the omission.

Use the decoded phrase profile’s minimum schema when checking the required fields of a bare phonology. Extend the existing guard for expanded stress rules and retain a pre-18 control. [Schema inference](../../LingvaKit/Models/Phonology/Phonology.swift#L413-L440) · [Existing guard](../../LingvaKit/Models/Phonology/Phonology.swift#L520-L524)

## P3 · Unrelated progressive rules multiply the cost of evaluating unknown neighbours

Use three one-phone words with unmapped outer phones and [p] in the middle. Give each of N distinct following donors a regressive [p] → [b] rule. Add N scoped rules for distinct preceding donors, all targeting a phone absent from the reading. With 1,024 rules in each direction the optimized call took 673 ms. Removing the irrelevant scoped rules reduced it to 0.58 ms with the same `.undetermined` result. With 256 and 512 rules in each direction the corresponding times were 47 and 169 ms.

The progressive process considers every indexed donor before filtering by target. For a one-phone word, each such donor repeats the entire right-side evaluation. Index candidates by target and preceding phone, skip empty processes and reuse equivalent sets of writes. [Progressive candidates](../../LingvaKit/Models/Phonology/Phrase/Phonology+PhrasePhones.swift#L191-L214) · [Nested evaluation](../../LingvaKit/Models/Phonology/Phrase/Phonology+PhrasePhones.swift#L339-L352)

## P3 · Invalid tier breaks lose their array position

In a four-word reading with ID `03`, supply `breaks: [3, 9, 1]` on tier zero. The loader names the invalid value but ends its path at `/data/phonologicalPhrases/03/phrasing/0/breaks`. A broader tier crossing a finer group also loses the offending value. Preserve authored array indices until bounds and nesting have been checked. The first example should end in `/breaks/1`, with `03` retained as a literal key. Duplicate breaks already receive an indexed error. [Tier validation](../../LingvaKit/Models/Phonology/Phrase/PhonologicalPhrase.swift#L174-L191) · [Set decoding](../../LingvaKit/Models/Phonology/Phrase/PhonologicalPhrase.swift#L252-L257)

## P3 · An invalid standalone scoped rule can be saved but cannot be reopened

`ScopedSegmentRule(level: "", target: Phone("a"), preceding: Phone("k"), output: Phone("aa"))` encodes successfully. Decoding the result fails at `level`. The enclosing `PhrasePhonology` already rejects the rule. Enforce the intrinsic constraint on standalone encoding or construction and check the field path. [Initializer](../../LingvaKit/Models/Phonology/Phrase/PhrasePhonology.swift#L4-L15) · [Decoder](../../LingvaKit/Models/Phonology/Phrase/PhrasePhonology.swift#L197-L206)

## P3 · The English ToBI fixture leaves the second intermediate phrase unaccented

The break at word index 1 creates two intermediate phrases. Only word 0 receives a pitch accent. A complete English ToBI reading needs at least one pitch accent in each intermediate phrase. Add an accent to word 1, syllable 0, and assert that it keeps its address while the first accent moves after deletion. This belongs in the English acceptance fixture. Other varieties and partially annotated readings can use the general API. [Fixture](../../Tests/LingvaKitTests/ProsodicPhrasingTests.swift#L9-L16) · [RuCCS English ToBI tutorial, meeting 4, slide 2](https://www.cs.columbia.edu/~jjv/pubs/class4_slides.pdf#page=2)

## Verification

The macOS release build succeeded with Apple Swift 6.4.4. Both new schemas round-tripped valid versioned JSON, snake-case JSON and XML and binary property lists. The earlier phrase and profile initializer references and the plain and analyzed phrase method references still type-check. An independent check of 1,024 three-level readings passed for simultaneous phone changes, lexical tone and projection of accents and level-specific edges after deletion.

## Maintainer response

I accept all eight findings. The linguist confirmed the interpretations of shared readings, unspecified donors, open edges, and the English ToBI fixture.

1. **P2 · Shared outcomes across omitted tiers and stress.** Use the same grouping decision at a juncture for every phone alternative in one compatible reading. Combine licensed alternatives or competing outputs and any writes from the opposite direction before comparing complete readings. The omitted accentual tier must preserve `.variants([a, b])` in the first case and `.ambiguous([x, y])` in the second. The one-phone word with missing following stress must also retain `.ambiguous([x, y])`. Exercise both phrase APIs, verify the concrete joined and split readings, and rerun the 256-case comparison. Keep a control in which the complete readings give different licensed sets and the result is `.undetermined`.
2. **P2 · Unspecified donor voicing.** Evaluate both compatible voices for an explicitly unspecified eligible donor. Apply each interpretation across the relevant phone alternatives and keep exact overrides active within it. Only then compare the aggregated results. The three licensed donors must preserve `.variants([b, p])`. The competing-donor example must preserve the conflict over [b, p, z], including the guaranteed [p] from the exact rule. Test both entry points and rerun all 576 classified cases and 288 unspecified cases. Include a control in which supplying the voice really does change the licensed outputs.
3. **P2 · Open right edge.** Consider phrase end, a following onset eligible to donate voicing, and a following nuclear phone eligible only for exact rules. Check the same [n] as an onset and as a nucleus in two complete readings. The open singleton phrase must return `.undetermined` through realization and tracing. Check the standalone form and isolated syllable as well. This keeps the open result consistent with the legal continuations.
4. **P2 · Bare configuration inference.** Use the decoded phrase profile's minimum schema to enforce required fields before falling back to defaults. Reject a missing `alternatingSecondaryStress` field for populated v19 and v20 profiles even with the legacy `.initial` rule. Verify that a complete profile still produces secondary stress and the expected foot when the lexical primary is final. Retain the pre-v18 bare-profile control and the existing versioned-file validation.
5. **P3 · Repeated rule evaluation.** Build the progressive lookup around the target phone and preceding donor. Skip absent targets and reuse equivalent sets of writes so irrelevant rules do not repeat the opposite direction's evaluation. Rerun the optimized benchmark at 256, 512 and 1,024 rules per direction, checking the same `.undetermined` result. Add a control where a relevant progressive rule changes the output.
6. **P3 · Tier break locations.** Validate bounds and nesting while the decoder still has the authored break order. Keep the public set representation if useful for evaluation. Assert `/data/phonologicalPhrases/03/phrasing/0/breaks/1` for `[3, 9, 1]`, retaining the literal ID and the typed array index. Cover an out-of-order broader tier that crosses its finer tier and retain the duplicate-break control.
7. **P3 · Standalone scoped-rule encoding.** Reject an empty level during encoding with an `EncodingError` path that ends in `level`. This preserves the initializer signature. Test both the rejected declaration and a standalone round trip for a valid rule.
8. **P3 · English ToBI fixture.** Give the second intermediate phrase its own accent. After reopening and deleting the first syllable of word 0, assert that the first accent moves to syllable 0 and the second stays at word 1, syllable 0. Keep this requirement in the English fixture and preserve the general API for other varieties and partial annotations.

## Resolution

All eight findings are closed. All 367 LingvaKit XCTest cases passed, including ten new regression tests. The phrase oracles agreed on 256 tier decisions, 576 classified and 288 unspecified voicing cases, 1,024 three-level readings and 584 legacy readings. Open-right checks passed through phrase realization and tracing, standalone forms and isolated syllables.

The optimized Apple Swift 6.4.4 benchmark verified the same `.undetermined` result at every size. The regressive-only control retained that result and took 1.041 ms after the fix, up from 0.587 ms. The relevant progressive rule control produced [x] in 0.165 ms. The table gives medians of five run medians.

| Rules per direction | Before | After |
| ---: | ---: | ---: |
| 256 | 43.577 ms | 0.298 ms |
| 512 | 171.852 ms | 0.584 ms |
| 1,024 | 677.168 ms | 1.064 ms |
