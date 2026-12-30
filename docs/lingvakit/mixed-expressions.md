# Resolve explicit expressions with whole-form coverage

In *she gave it up*, supply a whole-form claim for *gave* at position 1 and detailed morpheme spans for the other words. An explicit GIVE UP use selects the sense ‘abandon an effort’ and binds *gave* and *up* as components. *Gave* keeps its selected past form of GIVE, and *it* supplies the separately bound object. [Runnable Swift example](examples/MixedExpressions.swift)

```swift
let coverage: [WordStructure.WholeFormCoverage] = [
    .init(grammaticalWordID: "gave", spokenPositions: [
        .init(readingID: reading.grammarReading.id, wordIndex: 1)
    ])
]
let resolved = try clauses.resolveExpressionUsesWithCoverage(
    [selection], declarations: [giveUp], in: reading, language: language, wholeForms: coverage
)
```

The resolver validates [whole-form coverage](whole-form-coverage.md) and clause evidence before checking the supplied declarations and uses. It identifies components by grammatical word occurrence ID, including words in nested phrases. Two occurrences can have the same spoken and lexical form IDs while supplying different components. Each component must be overt and belong to the selected clause. The separate argument bindings use clause-local argument IDs.

The result retains the selected sense, bound word records and arguments. These records keep their lexical references, selected cells and grammatical relations. Each invocation resolves uses against one supplied clause interpretation. Separate interpretations can share a prepared reading, spoken claims and local IDs. Supply each interpretation’s own uses. Passing an empty use list yields no expression selection.

Order and agreement remain separate checks. In the example, the supplied object-before-particle pattern fits, and the selected past construction has no agreement rule. Use the same reading and claims with [mixed construction and agreement checks](mixed-agreement.md) to inspect those results independently.

For a reopened schema 27 description, pass the desired interpretation and the claims from `wholeFormsByReadingID[reading.grammarReading.id]`. The saved coverage is available for reuse. Supply the expression declarations and uses at the call site. Version 30 can also [store the declarations and selections](saved-meanings.md). The original [detailed expression resolver](multiword-expressions.md) remains available for detailed readings. [Saved whole-form readings](saved-whole-forms.md)
