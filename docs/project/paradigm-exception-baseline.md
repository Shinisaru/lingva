# M03 exception evidence baseline

This baseline uses the public word-order and M01 paradigm APIs at `cd1ac70`. It checks how a selected cell and the order-exception result can describe the same supplied form. [M03 roadmap](toolkit-implementation-roadmap.md#2-lexemes-and-word-forms) · [Executable tests](../../Tests/LingvaKitTests/ParadigmExceptionBaselineTests.swift)

## Synthetic entries and readings

Two entries each record an ordinary stem-before-marker form and an alternate marker-before-stem form. Both forms record the same plural value. Each entry reuses the same local form, morpheme contribution, and cell IDs. Cell A links both forms and cell B links only the ordinary form. The cells differ in a synthetic `series` value that the forms leave unasserted. Only the first entry has an order exception for the alternate.

Each reading selects an entry and a form, and can explicitly select a cell. It supplies the morpheme order through spans and explicitly links the plural value to the marker. In the comparison of exception effects, the forms and readings stay fixed and the exception changes between additional and replacement.

## Order results

Here an applicable pattern reports its base result as `patternOutcome`, its effective result as `outcome`, and the contributing exception declarations as `exceptionIDs`.

| Supplied case | Base result | Effective result | Exception IDs |
| --- | --- | --- | --- |
| First entry, shared ordinary form, additional exception | `.fits` | `.fits` | None |
| First entry, shared ordinary form, resolved replacement | `.fits` | `.conflicts` | `alternate-exception` |
| First entry, alternate, additional or resolved replacement | `.conflicts` | `.licensedByException` | `alternate-exception` |
| Second entry, ordinary, with the same local IDs | `.fits` | `.fits` | None |
| Second entry, alternate, with the same local IDs | `.conflicts` | `.conflicts` | None |
| First entry, alternate replacement with known stored value and complete linked bundle, missing stored order | `.insufficientInformation` | `.licensedByException` | `alternate-exception` |
| First entry, ordinary peer of that replacement | `.fits` | `.conflicts` | `alternate-exception` |
| First entry, alternate replacement with a known stored value and unasserted expression for its required marker bundle | `.conflicts` | `.insufficientInformation` | `alternate-exception` |
| First entry, ordinary peer of that incomplete replacement | `.fits` | `.fits` | None |

The order check addresses the entry, form, and pattern. Replacement suppression compares the stored forms' value maps and requires resolved stored evidence. An absent order can leave the base result unresolved while the replacement still suppresses its peer. An incomplete required bundle on the replacement leaves the peer's result intact, even when a supplied reading explicitly selects the replacement's cell and supplies the overt link.

## What cell selection affects

- Inspection reports both compatible cells for the shared ordinary form before a cell is selected. Selecting A or B resolves that cell and supplies `series` to the reading-based feature check. The feature check fits for A and falls outside its scope for B. It keeps the cell evidence in its own source.
- The form-only order check returns the same result for the shared form in either reading. With replacement, it conflicts even when cell B links only to the ordinary form. Explicitly pairing alternate with B separately fails lexical validation at `words/0/lexicalReference/formID`.
- A second order pattern scoped to stored `series: a` is insufficiently evidenced on the shared form with either reading. The form leaves `series` open. The cell supplies it to the feature check.
- Reusing IDs in the second entry still gives cell evidence from that entry's own paradigm. The first entry's exception affects only its own forms.

## Remaining M03 gaps

The roadmap calls for evaluating additional and replacement forms in the resolved lexeme, cell and realization rule. The current order check exposes a base result, effective result and contributing IDs for its own form-level check. Its scope has no reading or cell input, so it cannot distinguish the two grammatical uses of the shared form or use their evidence to resolve the replacement. The selected-cell and order results remain separate observations.

The existing [Turkish ordering regression](../../Tests/LingvaKitTests/WordStructureTests.swift) checks ordinary plural-before-possessive order and a contrary order. The baseline uses that regression alongside the synthetic cases. [Order and exception guide](../lingvakit/grammar.md#describe-reusable-word-forms) · [Cell selection guide](../lingvakit/grammar.md#link-inflection-cells-to-forms)
