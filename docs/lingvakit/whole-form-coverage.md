# Validate whole lexical forms in a reading

Use `WordStructure.validateCoverage(of:in:wholeForms:)` when the selected form is known but its morpheme segmentation is unrecorded. In *she went*, a detailed span can cover *she* at spoken position 0 while a whole-form claim covers *went* at position 1. The selected lexical form can supply the past-tense value while leaving its realization unasserted. [Runnable Swift example](examples/WholeFormCoverage.swift)

```swift
let coverage: [WordStructure.WholeFormCoverage] = [
    .init(grammaticalWordID: "predicate", spokenPositions: [
        .init(readingID: reading.id, wordIndex: 1)
    ])
]
try words.validateCoverage(of: reading, in: language, wholeForms: coverage)
```

The language, word grammar and reading must share a variety ID. The language supplies the inventory used to resolve the phrase’s spoken forms.

A claim names a grammatical word in that reading and supplies one or more spoken addresses. Each address uses the reading ID and a zero-based index into `reading.phrase.forms`. Use distinct reading IDs when handling addresses from different readings. The claim’s positions must be strictly increasing and their form IDs must match the selected lexical form’s entire recorded sequence, including repeats. For example, *go, go* can have two claims using the same lexical form at positions 0 and 1. The reading’s grammatical word array and the array of claims may be supplied in either order. The order of spoken addresses within each claim follows the phrase.

Supply a lexical entry and an explicit form on the grammatical word. Any selected paradigm cell must link that form, and its values must agree with the known form and occurrence evidence. Select the variant explicitly even when a cell links only one form. For a whole-form claim the dictionary form must omit morpheme membership and record its spoken form IDs. An explicitly empty morpheme list declares empty membership. Omitted spoken IDs leave the sequence unknown. An empty list records an empty sequence.

Each spoken position claimed as a whole supplies all its underlying segments. Other spoken positions require detailed spans that cover every segment once. Use a single coverage mode per grammatical word. Positions can be separated by material owned by other words, provided the selected form’s ordered sequence matches and that intervening material is fully covered. Segment ownership follows the span’s coordinates even when an occurrence supplies a separate prosodic host.

| Supplied case | Outcome |
| --- | --- |
| *Went* at position 0 | Whole-form coverage validates with no morpheme occurrences. |
| Detailed *she* at 0 and whole *went* at 1 | Coverage validates. A detailed projection reports unrecorded segmentation at `forms/1`. |
| Two uses of *go* at positions 0 and 1 | Both claims validate. Moving the second claim to position 0 reports the duplicate. |
| Plural *sheep* cell with a singular assertion | Validation reports the conflicting word feature. |
| One segment of the detailed *she* left unowned | Validation reports the first unowned input segment. The valid *went* claim cannot cover it. |

Call `projectDetailed(_:in:wholeForms:)` to request a morpheme overlay while supplying the same coverage. With valid coverage it names the earliest whole-form position if segmentation is missing. A wholly detailed reading can still return the existing projection. Whole-form claims establish word coverage and leave the expression of tense as authored. These operations consume the claims in memory. Use [whole forms in clauses and writing](whole-form-readings.md) for additional checks with the same claims. [Save whole-form claims](saved-whole-forms.md) on the prepared reading to reuse them after reopening.

[Prepared readings and detailed projection](grammar.md) · [Baseline and regression controls](../project/whole-form-coverage-baseline.md)
