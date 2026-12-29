# F03 preparation · Clause coverage baseline

The public API tests record behavior at `cd1ac7076eee8ab846eec484150d624754aea614`. In *she runs*, the subject selects the singular cell and its linked lexical form. The lexical record leaves both morpheme membership and phonological form IDs unrecorded. These omissions let clause validation run even when the subject has no morpheme spans. The F01 baseline records the earlier lexical failure when a selected form explicitly requires a spoken form and has no span to identify its position. The supplied phrase always contains the same two spoken forms. Only the subject contribution changes across the controls. The predicate retains its complete stem and ending spans. The phoneme IDs illustrate the segments and the shared phoneme fixture supplies placeholder features. [Public API tests](../../Tests/LingvaKitTests/ClauseCoverageBaselineTests.swift) · [F01 baseline](whole-form-coverage-baseline.md) · [M02 assignments](toolkit-implementation-roadmap.md#independent-assignments-during-m02)

| Subject contribution | Clause evidence | Detailed projection |
| --- | --- | --- |
| Full span `0..<2` | The subject is a phrase member and an overt word argument. The supplied subject–predicate order validates, and agreement uses singular from the selected cell. | Projection preserves the subject and both predicate contributions. Integrated description construction succeeds with the detailed clause. |
| Partial span `0..<1` | Both direct-word and phrase realizations of the subject argument validate with the same order. Agreement for the direct-word argument still fits. | Projection reports the first unowned segment at `forms/0/segments/1`. Integrated description construction fails before checking the clause at `description/readings/0/phrase/forms/0` and identifies segment 1 in the reason. |
| No subject contribution | Lexical validation succeeds with the selected cell and form. The known subject can still be a structural member and the head of the subject phrase. With argument realization left unknown the structure validates. Treating the word or its subject-only phrase as overt fails at `clauses/0/arguments/0/realization`. | Projection reports `forms/0/segments/0`. The phrase’s spoken-form ID and the selected cell supply no segment ownership. |

The cell supplies singular in all three readings at `entries/0/paradigm/0/values/number`. Form and occurrence feature assertions remain absent. Clause validation derives overt words from the owners of supplied morpheme occurrences. A phrase qualifies as overt when it contains an overt word through its structural members. Structural membership and head checks can succeed with a subject that has no contribution. [M01 selection and evidence](paradigm-cells-proposal.md#selection-and-evidence) · [Clause validation](../../LingvaKit/Models/Grammar/ClauseStructure+Validation.swift) · [Phrase graph](../../LingvaKit/Models/Grammar/ClausePhraseGraph.swift)

| Supplied order | Full or partial subject span | No subject contribution |
| --- | --- | --- |
| Subject, predicate | Valid. | Fails at `wordOrder/0` because the subject has no extent. |
| Predicate only | Fails at `wordOrder` because the order omits the contributing subject. | Valid as an order of the words with contributions. |

With full or partial coverage, reversing the supplied order fails at `wordOrder/1` because the second item contradicts the supplied segment order.

F01 still needs to specify how a selected whole lexical form identifies its spoken occurrences. F02 needs validation of whole-form and detailed coverage together, with strict detailed projection. F03 needs that evidence in overt membership, order checks, writing links, integrated construction, and decoding. The detailed control verifies in-memory construction. Existing M05 save protection still applies to paradigms and explicit cell selections. [Whole-form roadmap](toolkit-implementation-roadmap.md#3-whole-forms-in-readings) · [Save protection tests](../../Tests/LingvaKitTests/ParadigmSaveProtectionTests.swift)

## Verification

Apple Swift 6.4.4 passed 47 focused XCTest cases and all 652 package XCTest cases. The public Swift examples `AnalyzedPhrase`, `FeatureChecks`, `GrammarConfiguration`, `GrammaticalReading`, and `ParadigmCells` compiled and ran. The assignment checkout keeps the commands, logs, and SHA-256 manifest under `.build/f03-clauses/`, with separate `focused/` and `full/` SwiftPM scratch paths.
