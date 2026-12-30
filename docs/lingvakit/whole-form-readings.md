# Use whole forms in clauses and writing links

A reading can combine detailed morpheme spans with explicit whole-form coverage. In *she went*, a detailed span can cover *she* at spoken position 0 and the selected whole lexical form can cover *went* at position 1. The same coverage can validate the clause and a spelling linked to that reading. [Runnable Swift example](examples/WholeFormReadings.swift)

```swift
let reading = clauseReading.grammarReading
let wholeForms: [WordStructure.WholeFormCoverage] = [
    .init(grammaticalWordID: "predicate", spokenPositions: [
        .init(readingID: reading.id, wordIndex: 1)
    ])
]
try clauses.validateCoverage(of: clauseReading, in: language, wholeForms: wholeForms)
try WritingDescription.validateReadingLinks(
    links, to: reading, in: language, words: clauses.words, systems: systems, wholeForms: wholeForms
)
```

Whole-form positions follow the [coverage contract](whole-form-coverage.md). Each spoken occurrence has exact coverage before either operation uses it. Gaps, overlaps, invalid spans, and conflicting lexical or cell evidence fail at their source. A coverage claim contributes spoken material while leaving the expression of grammatical features as authored.

The clause validator counts words with valid whole-form claims as overt alongside words that supply spans. This also applies through nested phrase membership. When a reading supplies `wordOrder`, it must list each overt word once and respect the extents of the supplied spoken material. The order of the grammatical word array or a phrase’s member array carries no precedence.

Each supplied writing link selects the specified reading. A link can use the reading alone, or also supply its spoken form IDs. When it supplies both, the IDs match the full phrase sequence in order, including repeated positions such as *go, go*. The spelling must belong to the selected writing system. The check validates the association as authored. Reading errors are under `readings/0`, and link errors use their index in `links`.

| Supplied case | Outcome |
| --- | --- |
| Detailed *she* followed by whole *went* | The clause and the spelling link validate. A detailed projection still reports missing segmentation at `forms/1`. |
| Whole *she* inside a subject phrase | The word and its containing phrases can serve as overt arguments. |
| Two uses of *go* in one reading | Separate positions establish their order. A link listing only one *go* fails at `links/0/spokenFormIDs`. |
| Missing segment in detailed *she* | The coverage operation rejects the reading before using its clause or spelling link. |

These calls validate claims in memory. The writing check returns validation only. Keep the claim input alongside its reading for subsequent checks. Use [saved coverage](saved-whole-forms.md) to reopen these claims. Supply them to [construction and agreement checks](mixed-agreement.md) or to [spelling checks on a selected word](reading-spelling.md).

[Grammatical descriptions](grammar.md) · [Earlier clause controls](../project/clause-coverage-baseline.md)
