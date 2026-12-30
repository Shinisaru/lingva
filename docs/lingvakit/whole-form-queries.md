# Query grammatical evidence on whole forms

Use `inspectParadigmWithCoverage` and `checkFeaturesWithCoverage` on a prepared reading that uses [whole-form coverage](whole-form-coverage.md). Supply the owning language and the claims for that reading. Both calls validate the entire reading, including detailed spans and exact spoken coverage, before answering the query. Invalid claims, lexical references and other reading errors retain their validation paths. [Runnable Swift example](examples/WholeFormQueries.swift)

```swift
let candidates = try words.inspectParadigmWithCoverage(
    on: wordID, in: reading, language: language, wholeForms: claims
)
let number = try words.checkFeaturesWithCoverage(
    .init(id: "has-number", require: "number"),
    on: wordID, in: reading, language: language, wholeForms: claims
)
```

The example links one whole lexical form to two synthetic cells, singular with case A and plural with case B.

| Occurrence evidence | Compatible cells | Number check | Case check |
| --- | --- | --- | --- |
| Number and case omitted | Both | Insufficient information | Insufficient information |
| Number explicitly unknown, case omitted | Both | Insufficient information | Insufficient information |
| Plural supplied, case omitted | Plural with case B | Fits | Insufficient information |

The selected cell is nil in all three rows. Candidate cells describe possibilities. An explicit cell selection can supply values for a check. The result retains separate evidence for the occurrence, selected form and selected cell. An omitted feature has a nil assertion, while an explicitly unknown feature retains its `.unknown` value. Whole-form claims identify spoken positions and leave feature expression as authored.

To compare features on a mixed reading, pass the same `FeatureComparison` used for a detailed reading. For example, an author can compare a nominal's selected number with the number on a selected auxiliary form. The comparison keeps each endpoint's evidence and its original path. Use separate comparisons for subject and object when their evidence comes from distinct local categories.

For [saved readings](saved-whole-forms.md), reopen the configuration, take the reading and word structure from its description, and use `description.wholeFormsByReadingID[reading.id] ?? []` with the entry's language. Supply the rule and any comparison again. Detailed readings can use the existing `inspectParadigm` and `checkFeatures` methods. Detailed projection still requires segmentation for every spoken position.
