# Review of the uncommitted ordered-process contribution

Reviewed the working tree against `34d849b`, including the new stage evaluator, search and trace APIs, configuration format and tests. Four findings follow.

### P2 · A failed feature read can make a known phone undetermined

Take /a.i/ with a short /i/ of unannotated stress. In stage one, two rules assign conflicting nasality to /i/ under primary stress. Neither changes its length. In stage two, /a/ lengthens only before a vowel that is both nasal and long. Requiring just “long” correctly leaves /a/ as [a]. Adding “nasal” changes the result to `.undetermined`, even though the donor is short under every stress assignment.

Class membership reads nasality first and propagates the failure before checking length. The same issue occurs with adjacent conditions. For a word-initial /a/, the evaluator reads the following segment’s uncertain nasality before checking that the required preceding neighbour even exists. In both paths, let a definitely false condition rule out the match before propagating a failed read. Add regressions that assert the target stays [a] while the donor stays undetermined. [Class predicates](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+ProcessStages.swift#L243-L248) · [Neighbour conditions](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+ProcessStages.swift#L170-L179)

### P2 · A search can repeat exponentially many equivalent stress assignments

In the first stage, a broad stress condition lengthens each intervening vowel. In the next stage, a search treats both short and long vowels as transparent and selects a final donor by ID. Every stress assignment selects the same donor and yields the same target phone. Only the local length changes are optional.

With 8, 10, 12 and 14 intervening syllables of unannotated stress, an optimized trace took about 7, 37, 163 and 740 ms respectively. At 18 it took 15.17 seconds and returned one guaranteed change and 18 possible changes. The evaluator starts a fresh evaluation for each assignment and repeats the search from the target. Ordinary complete-word realization uses this path too. Merge equivalent search outcomes before combining independent stress assignments, retaining correlations when multiple reads refer to the same syllable. A regression can vary the number of interveners while checking the one guaranteed target change, its donor index and the optional local changes. [Stress branching](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+ProcessStages.swift#L301-L315) · [Complete-word entry point](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L445-L448)

### P2 · Previous-stage rules lose warnings for incompatible neighbour IDs

A rule requiring the next occurrence to have both ID `a` and ID `i` produces an unreachable-rule warning with `.underlying` input. Changing only its input to `.previousStage` removes the warning. Stages can change features, but occurrence identity is stable. Preserve checks on immutable IDs and predicates when evaluating whether a previous-stage rule can ever match. [Early return in the diagnostic](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L672-L677)

### P2 · Provably impossible trigger searches produce no authoring warning

A search with `eligible: .id("i")` and `blockers: [.id("i")]` produces no `authoringDiagnostics`. On /a.i/ the evaluator correctly applies no change because it checks the blocker first. The same warning is missing for a forward search conditioned on the target being word-final. The diagnostic pass examines only the rule’s conditions. Include the trigger in reachability checks so authors can locate an entirely blocked donor or a search past a required word edge. [Diagnostic call](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L417-L423) · [Search order](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+ProcessStages.swift#L214-L229) · [Requirement R9](requirements.md)

### Verification

All 182 XCTest cases passed on macOS with Apple Swift 6.4.4, and the release build succeeded. An independent check of Paraguayan Guaraní /nu.pã/ ‘hit’ produced [ũ] on occurrence 1 and identified occurrence 3 as its donor across /p/. [Russell, example 9b](https://doi.org/10.1017/S095267572510016X)

## Maintainer response

I accept all four P2 findings. The first changes a public realization result and takes priority. All four are open for correction before the batch 7 commit.

| Finding | Required correction and acceptance check |
| --- | --- |
| Known target reported as undetermined | In a conjunction, one definitely false requirement rules out the rule even if another feature read fails. Apply this to both class predicates and adjacent-neighbour conditions. In each reported fixture, assert that /a/ realizes as [a], /i/ remains undetermined, and the lengthening rule is absent from both trace sets. A control where the failed read decides the match must retain the uncertainty. |
| Equivalent stress assignments repeat the search | When short and long both license passage across an occurrence, continue the search once if subsequent decisions are independent of that occurrence’s stress. Preserve a shared stress assignment wherever multiple reads depend on the same syllable. Compare short fixtures against exhaustive stress completions, then repeat the optimized 8–18-intervener benchmark for trace and ordinary realization. Both calls must agree on the phone. The trace must retain the same final donor, one guaranteed target change and one possible local change per intervener. Verify that doubling the number of stress assignments at each added syllable no longer doubles the search work in this fixture. |
| Previous-stage rules lose neighbour warnings | Check the stable parts of each neighbour requirement, including literal IDs and immutable class predicates, regardless of stage input. Requiring the same neighbour to have IDs `a` and `i` must identify the target and rule under both input policies. Keep a reachable control whose neighbour acquires a required feature in an earlier stage. |
| Impossible trigger searches go unreported | Include the trigger in reachability diagnostics. Report the authored rule and target when every eligible donor is blocked, or when the search points out of a required word edge. Cover both directions and include a reachable search with an unblocked donor. A warning requires proof that the search cannot succeed under its stage input. |

The reviewer’s successful release build, 182 passing tests and Guaraní /nu.pã/ holdout establish the baseline for the fixes. Closure requires the regressions, a full LingvaKit suite run and the repeated optimized measurement.

## Resolution

All four findings are closed. The full LingvaKit suite passed all 191 XCTest cases on macOS with Apple Swift 6.4.4, including nine new regression tests.

- **Known phones.** A definitely false class predicate, neighbour condition or required search now rules out the change even when another read fails. Both reported fixtures keep [a] on the target and leave the donor undetermined. In the control, the donor meets the length requirement and the failed nasality read still leaves the target undetermined. [Runtime regressions](../../Tests/LingvaKitTests/StagedStressRegressionTests.swift)
- **Stress and search.** The evaluator resolves each candidate’s next step locally when every compatible stress assignment gives the same decision to advance, select or stop. If decisions differ, it retains the syllable’s shared stress assignment for the rest of the derivation. An additional comparison of 96 searches in both directions matched the phones and both trace sets from 2,592 fully specified stress completions.
- **Neighbour diagnostics.** A previous-stage rule now checks identity and the inventory properties that earlier stages cannot change on each candidate. Both stage input policies diagnose a neighbour required to have two distinct IDs. A class whose required feature can be supplied by an earlier change remains reachable. [Diagnostic regressions](../../Tests/LingvaKitTests/ProcessDiagnosticTests.swift)
- **Trigger diagnostics.** The author receives a warning identifying the rule and target when its search points out of a required word edge or every eligible donor necessarily meets a blocker. A control confirms that an earlier change can remove a blocker and make the donor reachable.

The independent Paraguayan Guaraní /nu.pã/ ‘hit’ fixture also passed after saving and reopening. The target at occurrence 1 surfaces as [ũ], and the trace identifies occurrence 3 as its donor across /p/.

### Optimized stress benchmark

The review fixture places unannotated intervening vowels between an initial target and a final trigger. Stress can lengthen each intervener, and either length lets the search continue. Each timed trace produced one guaranteed nasalization, the final trigger at index `n + 1` and exactly `n` possible local lengthenings. Ordinary realization returned the same syllables. This fixture uses a set operation, so the trace records a trigger and leaves the copied-value donor empty. The regression suite also checks a copy operation with a donor at that same index.

Elapsed times below are milliseconds per complete-word call. Both builds used Swift 6.4.4 with `-O -whole-module-optimization`, the same fixture and harness, and a short warm-up. Input construction and result checks were outside the timed interval. The reviewed build was measured once at each size and the corrected columns give medians of nine calls each.

| Intervening syllables | Reviewed trace | Corrected trace | Reviewed realization | Corrected realization |
| ---: | ---: | ---: | ---: | ---: |
| 8 | 10.37 | 0.222 | 10.25 | 0.217 |
| 10 | 44.11 | 0.226 | 35.73 | 0.234 |
| 12 | 160.53 | 0.271 | 161.47 | 0.273 |
| 14 | 746.70 | 0.307 | 742.97 | 0.308 |
| 16 | 3,414.48 | 0.310 | 3,771.69 | 0.311 |
| 18 | 16,400.43 | 0.323 | 19,559.68 | 0.315 |

Extending the corrected fixture to 36 and 72 interveners took 0.579 and 1.034 ms for tracing, and 0.582 and 1.027 ms for ordinary realization. The measurements confirm that equivalent stress choices no longer multiply the search work in this fixture.
