# Check construction order and agreement on a mixed reading

Pass the same [whole-form coverage](whole-form-coverage.md) to the construction and agreement checks. Both validate the spoken coverage before using the clause. Supply an empty claim array to use these checks with a fully detailed reading. [Runnable Swift example](examples/MixedAgreement.swift)

```swift
let syntax = try clauses.checkConstructionWithCoverage(
    pattern, assignment: assignment, in: reading, language: language, wholeForms: coverage
)
let agreement = try clauses.checkAgreementWithCoverage(
    in: reading, clauseID: assignment.clauseID, language: language, wholeForms: coverage
)
```

The [construction result](construction-checks.md) includes the supplied assignment, its clause and phrase findings, and the result for each order alternative. Overt words count through nested phrase membership. The check uses the reading’s explicit word order. Omitting that order can leave precedence unresolved even with complete spoken coverage. An argument ID and a direct word or phrase ID can refer to the same material while retaining their separate identities.

The agreement check uses the construction explicitly selected on the clause. For a direct word argument, it reconciles the selected form and cell with contextual values on the word and arguments. A phrase argument supplies its own values. Inspect the agreement outcome, selected source argument or default, and expected values. Incomplete candidate lists and unresolved higher-priority controllers can leave agreement unresolved. A default is available when the declaration requires no controller or all candidates are known to be ineligible.

| Supplied reading | Subject-first order | Present-tense number agreement |
| --- | --- | --- |
| *She runs* | Fits | Fits |
| *They run* (plural) | Fits | Fits |
| *She run* | Fits | Conflicts |
| *They runs* (plural) | Fits | Conflicts |
| *Runs she*, with that spoken order supplied | Conflicts | Fits |

The example limits the rule to its supplied present-tense construction. The pronoun’s selected cell supplies its number, and the selected verb form supplies the predicate number. The spoken forms use opaque segment IDs to keep the example focused on the grammatical evidence.

Broken references, invalid spans, or contradictory values on the same word throw a validation error. Order and agreement violations on a well-formed reading are returned as separate check results. For a [saved sentence pattern](saved-constructions.md), the reopened description supplies the coverage and selected assignment when you call `checkSavedConstructions(in:language:)`.
