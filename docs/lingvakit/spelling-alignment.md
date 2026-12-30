# Align written units to a direct speech link

Use `WritingDescription.validateAlignment(_:in:)` to check an authored correspondence for an existing writing link. The spelling must have an explicit `unitIDs` sequence, and the link must have explicit `spokenFormIDs`. A joint link can use this explicit speech sequence. Alignment is a separate Swift value supplied to the check. Saving the language description preserves its existing spelling and link records. [Writing guide](README.md#describe-writing-alongside-speech) · [Runnable Swift example](examples/SpellingAlignment.swift)

Written positions are zero-based offsets into `unitIDs` in logical storage order. A position can address a multigraph, a letter, or a separately supplied Unicode mark. Unit IDs can repeat at different positions. A spoken span names the link, the zero-based occurrence index in its `spokenFormIDs` array, and a half-open range of underlying segment offsets within that occurrence. Offsets count onset, nucleus, and coda for each syllable in sequence. Repeated spoken-form IDs still have different occurrence indices.

In a spelling of *ship* segmented into separate letters, positions 0 and 1 jointly align to the first underlying segment:

```swift
let alignment = WritingDescription.SpellingAlignment(
    languageID: language.id,
    linkID: "letters",
    groups: [
        .init(unitPositions: [0, 1], target: .segments([
            .init(linkID: "letters", formIndex: 0, segments: 0..<1)
        ]))
    ]
)
try writing.validateAlignment(alignment, in: language)
```

A group with `.silent` explicitly assigns no underlying segment to its written positions. Leaving a position out of all groups leaves its correspondence unspecified. A spoken target needs at least one nonempty span. The group may contain several positions or spans, including spans in different occurrences of the same spoken form. Supply a position or segment at most once in the alignment. Use one group for positions that jointly correspond to the same segment. The check allows partial coverage and preserves the caller’s grouping without imposing a written-to-spoken order.

An invalid alignment throws `WritingDescription.ValidationError`. The path identifies the affected input, such as `groups/0/unitPositions/1` or `groups/0/target/spans/0/segments`. A foreign span reports the span’s `linkID` field. A missing spoken form in a revised language reports its explicit link field, `links/<index>/spokenFormIDs/<position>`.

Run the example by setting `example=SpellingAlignment` in the guide’s Swift build commands. [Run the examples](README.md#run-the-examples)

## Direct speech audit

| Authored control | Existing lookup or validation | Alignment and remaining work |
| --- | --- | --- |
| *ship* /ʃɪp/ with `[sh, i, p]` or `[s, h, i, p]` | Text lookup preserves both supplied segmentations and their links to the same spoken form. | Position 0 for ⟨sh⟩ or positions 0 and 1 for ⟨s⟩ and ⟨h⟩ can align to form 0, segment 0. |
| *knee* /niː/ with `[k, n, e, e]` | The two occurrences of the `e` unit have distinct positions. | Mark position 0 silent. In the example, positions 2 and 3 jointly align to form 0, segment 1. Position 1 is left unspecified to show partial alignment. |
| *gray* and *grey* /ɡreɪ/ with `[g, r, a, y]` or `[g, r, e, y]` | Text lookup distinguishes the spellings, and speech lookup returns both links. | Each alternative can carry its own supplied alignment. The supplied analysis aligns positions 2 and 3, ⟨ay⟩ or ⟨ey⟩, to form 0, segment 2 /eɪ/. W03 covers where a variant or correspondence is licensed. |
| Writing-only *knee* | The spelling and its units remain available without speech. | Direct alignment needs a speech link. |
| *read* with `[r, ea, d]` and several readings | One spelling can have several links, including reading-only, joint, and direct speech links. | Position 1, ⟨ea⟩, can align to form 0, segment 1 on each explicit speech link. The base and past links target /iː/ and /ɛ/ respectively. A reading-only link can be [validated with coverage](whole-form-readings.md). Use [reading alignment](reading-spelling.md) to select a word and resolve its sounds through the reading alone. |

The controls validate authored occurrence coordinates and grouping. [Spelling conventions](spelling-conventions.md) check a direct link in context. To retain the evidence after reopening, [attach it to the writing description](saved-spelling.md). The direct alignment check uses the existing Unicode and writing system behavior. [W01 baseline](../project/spelling-coverage-baseline.md) · [W01–W03 roadmap](../project/toolkit-implementation-roadmap.md#7-letter-based-writing) · [Alignment tests](../../Tests/LingvaKitTests/SpellingAlignmentTests.swift)
