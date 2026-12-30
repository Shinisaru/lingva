# M02 realization evidence baseline

This baseline uses the public APIs at `f1d6e3f`. It connects word-form order, named feature checks, and segment ownership on the same supplied examples. [M02 roadmap](toolkit-implementation-roadmap.md#2-lexemes-and-word-forms) · [Executable tests](../../Tests/LingvaKitTests/RealizationEvidenceBaselineTests.swift)

## Supplied examples

- The illustrative English profile records *cat* and *hat* as singular and *cats* and *hats* as plural. The regular ending in both plurals is `s` after the stem-final `t`. The two entries have different stem morpheme IDs and share a plural suffix declaration. The test substitutes `z` after `t` as a deliberately contrary input for these two words. [Wiltshire, English Sounds in Context](https://slam.lin.ufl.edu/wp-content/uploads/sites/106/2020/01/2019English-Sounds-in-Context_-The-Pronunciation-of-Phonemes-and-Morphemes.pdf#page=12)
- The supplied Lavukaleve examples pair exclusive *e* with *el* and inclusive *me* with *mel*. The number contrast is more than two versus exactly two. Each dual has `-l`, and its clusivity agrees with the corresponding more-than-two form. The local form groupings are fixture addresses. The segment IDs follow the published forms and the test substitutes `n` for `l` as a deliberately contrary input. [Cysouw, WALS chapter 39, §1.5, example 4, citing Terrill (2003), p. 170](https://wals.info/chapter/39)

The phonological fixtures use placeholder phoneme features to inspect the supplied segment IDs. The contrary inputs change only the segment owned by the suffix in the marked forms. The inventory, form ID, morpheme IDs, order, value assertions, and spans are identical across each comparison.

## What the public checks establish

| Evidence | Public result |
| --- | --- |
| The stem precedes the declared suffix | `WordStructure.check` returns `.fits` for the supplied order in *cats*, *hats*, *el*, and *mel*. Each pattern names its stem and suffix morpheme IDs. |
| The stored form has no order annotation, and the reading for *cats* supplies suffix ownership | The order check returns `.insufficientInformation`. The plural-value check fits and the projected suffix span still identifies `s`. |
| The known form and reading supply the target number | `checkFeatures` returns `.fits` for the English plural requirement and the Lavukaleve dual-scoped clusivity requirement. The stored form links number to `ending` and the reading links it to `ending-token`. Each source retains its own link. |
| The projected suffix occurrence owns the expected or the contrary segment | Both copies project successfully. Resolving the supplied suffix span against the corresponding spoken form returns `s` versus `z` or `l` versus `n`. The order and feature results use the same inputs for both copies. |
| A declared Lavukaleve dual suffix is linked to the more-than-two value, or the dual claim is linked to the stem | The exact licensed bundle rejects the contrary claim before returning a feature check. The error identifies `words/0/features/number/value` or `words/0/features/number/realization`. |
| A declared Lavukaleve dual suffix has a known dual value with no expression link, or its value is unknown or omitted on the reading | Exact-bundle validation requires an explicit linked value even when the selected form records one. It locates the missing link at the realization and the unknown or omitted value at the value field. |
| The form is ordinary singular *cat* or *hat*, or more-than-two *e* or *me* | The marker order check is `.notApplicable`. English singular conflicts with the explicit plural-value requirement. The dual-scoped clusivity check on *e* and *me* is `.notApplicable` and still reports the supplied clusivity. The base pronoun projections have only a stem owner. |

The following synthetic controls use the spoken form `cat` and one overt stem occurrence. Their feature assignments probe the model. They make no linguistic claim about a plural of CAT.

| Stored form evidence | Order check | Plural-value check |
| --- | --- | --- |
| Known plural with unasserted expression and unrecorded morpheme membership | `.insufficientInformation` | `.fits` |
| Known plural with unasserted expression and a complete stem-only membership list | `.notApplicable` | `.fits` |
| Known plural with explicit zero and a complete stem-only membership list | `.notApplicable` | `.fits` |
| Explicitly unknown number with unrecorded morpheme membership | `.insufficientInformation` | `.insufficientInformation`, retaining the unknown claim |
| Omitted number with unrecorded morpheme membership | `.insufficientInformation` | `.insufficientInformation`, with no claim |

Projection preserves each authored feature record. Explicit zero and an unasserted expression both leave the synthetic stem as the only segment owner. Their different meanings remain visible in the reading. The stem supports detailed projection even when the selected form leaves morpheme membership unrecorded.

## What M02 still needs to check

- A named realization rule needs to evaluate the expected exponent on a supplied form independently of morpheme order. The existing order patterns refer to concrete morpheme IDs, and the named feature rules read values. The realization comparison in this baseline lives in the test, where it inspects an authored suffix span and compares its material to a literal expectation.
- A realization result needs to distinguish an applicable form with a contrary exponent, an applicable form with unresolved expression, and a form outside the rule's scope. An order pattern also returns `.notApplicable` when a complete morpheme list lacks one of its two IDs. A named feature rule can fit when either zero or unasserted expression accompanies the required value.
- A reusable check needs an explicit basis for which representation supplies the evidence. This baseline compares underlying segment IDs in the supplied spoken form. Phonetic output, spelling, and an unsegmented whole form call for evidence appropriate to each representation. A valid exact bundle constrains the feature values linked to a declared morpheme. Projection identifies the material it owns.
- The cases use selected forms and supplied readings available at this baseline. Paradigm cells and their contribution to applicability belong to the separate M01 work. [M01 evidence contract](paradigm-cells-proposal.md#selection-and-evidence)
