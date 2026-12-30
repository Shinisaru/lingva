# Review of the uncommitted gesture-timing contribution

**No actionable findings.** Reviewed the working tree against `e5808a5`, including the new gesture-timing tests. All 142 macOS XCTest cases passed under Swift 6.4.4.

| Independent check | Result |
| --- | --- |
| Gesture matching and realization | Tested all 64 possible timing maps for a consonant, plus a vowel, against all nine gesture-and-timing predicates. All 585 direct matches and all 585 class-conditioned realizations agreed with the expected results. |
| Editing an inventory | Moving nasal airflow from initial to final kept the phoneme ID, changed language equality, and changed the number of licensed parses of the same input from one to zero. Both configurations reopened with the expected behavior. |
| Schema compatibility and diagnostics | Tested gesture timing, unspecified nasality, and unspecified phonation separately against each of schemas 1–9. All 27 cases rejected the value at the expected field and identified the owning variety. Each v10 case saved and reopened successfully. |
| Persistence | Nine timing profiles produced byte-identical output after save, reload, and save. Direct Swift `Codable` round trips with Foundation’s snake-case strategies also preserved the gestures and predicates. |

The Fijian *vudi* fixture checks segmentation and the authored surface phone [ⁿd]. The synthetic fixtures separately check that the inventory distinguishes initial from sustained nasal airflow and initial from final glottal constriction. [Acceptance tests](../../Tests/LingvaKitTests/GestureTimingTests.swift) · [Riehl, example 1.2](https://conf.ling.cornell.edu/pdfs/Riehl-2008.pdf#page=25)

The previous consonant initializer still produces an empty timing map. Swift clients with exhaustive switches over `Consonant.Test`, `Phoneme.Nasality`, or `Phoneme.Phonation` need to handle the added cases. The contribution documents this source-compatibility impact. [v10 model and compatibility notes](swift-model-proposal.md#consonant-gesture-timing-in-version-10)
