# Review of the uncommitted surface-feature contribution

Reviewed the working tree against `224c49a`, including the new surface model, renderer and tests. Four findings follow. The first can silently change which phoneme a saved rule affects.

### P2 · Preserve literal phoneme IDs when decoding surface profiles

In `Phonology.init(from:)`, the decoder reads profile targets through a keyed container. Foundation applies its key-decoding strategy to those keys. With inventory members `v_a` and `vA`, I encoded a profile that lengthened only `v_a` and decoded it with `.convertFromSnakeCase`. Decoding succeeded. The same two-segment word went from `[aː, unmapped]` to `[unmapped, aː]`. The default file loader is unaffected. Decode the profile table as a string-keyed dictionary while retaining inventory-aware rule validation. Add a direct Codable regression that checks both IDs and their realizations. [Phonology.swift, lines 299–304](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L299-L304)

### P2 · Report unreachable feature-changing rules and unlicensed surface targets

A surface rule that requires both primary stress and explicit unstressed status returns an empty `authoringDiagnostics` array. The same conditions on a fixed-phone rule produce an unreachable-rule warning. A surface-only target excluded by every declared syllable pattern also produces no warning. The diagnostic pass visits only `allophonicRules`, and the initializer requires surface targets to be disjoint from that table. Apply the contradiction and licensed-target checks to surface profiles and identify the authored feature rule in the warning. [Diagnostic traversal](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L345-L363) · [Surface target registration](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L172-L185) · [Requirement R9](requirements.md)

### P3 · Identify the surface rule containing a bad neighbour reference

Constructing a `Phonology` with two surface profiles, one of which referenced an unknown next phoneme, threw only `unknownRulePhoneme(id: "absent")`. A programmatic authoring client cannot tell which profile or condition to correct from that error. The file decoder already locates the offending value. Preserve the target ID and the offending rule and condition when validating in-memory profiles, and test the same invalid input through both entry points. [Phonology.swift, line 185](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L185)

### P3 · Avoid evaluating indistinguishable donors in isolated realization

For a one-vowel isolated syllable, copying nasality from a preceding vowel and quantity from a following vowel forces the evaluator to try every left/right donor pair. With an inventory of short oral vowels, every completion yields [a]. Only the presence of a vowel on each side affects which rules match. In an optimized build, a single realization took about 8 ms for 64 inventory members, 28 ms for 128, 100 ms for 256 and 400 ms for 512. Group candidates by the predicates they satisfy and the feature values the rules can copy. Preserve donor identity where it appears in an observable error. [Donor enumeration](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L678-L685) · [Pair evaluation](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L649-L660)

### Verification

All 157 XCTest cases passed on macOS with Apple Swift 6.4.4. An independent check compared 252 isolated outcomes with 6,048 fully specified completions and found agreement, including conflicts and missing or unspecified donors. A separate *ánfora* fixture saved and reopened successfully. Its coda nasal copied the place of the following /f/ across the syllable boundary and rendered as [ɱ].

## Maintainer response

I accept all four findings for correction before the batch 6 commit. The ID collision has first priority because a successful decode can silently change which occurrence is lengthened.

| Finding | Required change and acceptance check |
| --- | --- |
| P2 · Literal target IDs | Decode the profile table as a native string-keyed dictionary while preserving inventory-aware validation and the original source paths. Round-trip a profile targeting only `v_a` with Foundation’s snake-case strategies and both `v_a` and `vA` in the inventory. Assert the exact profile key and the ordered results `[.realized(Phone("aː")), .unmapped]`. The default file loader already preserves the IDs. |
| P2 · Surface authoring diagnostics | Run the existing condition-contradiction and licensed-occurrence checks for surface targets. An impossible stress conjunction should identify the target and the actual `AllophonicRule.FeatureChange`. A target excluded by every licensed slot should produce the existing `.unlicensedTarget` diagnostic. Include a reachable surface rule as a control. |
| P3 · Invalid neighbour references | For in-memory construction, identify the surface target, rule, condition and offending reference. Use the encoder’s canonical rule and condition order for indices into Swift sets. For files, retain the array indices as authored, even if the order differs from the encoder’s. Exercise missing phoneme and class references with two profiles so the diagnostic identifies which one to correct. |
| P3 · Equivalent donors | Group licensed external candidates on each side by the predicates they satisfy and the values that side can supply to copy operations. Keep the word boundary distinct and retain donor IDs when an unspecified or inapplicable value can produce an ID-bearing error. Check outcomes against fully specified completions, including those errors, and repeat the optimized 64–512-member benchmark. The number of distinct donor pairs in that fixture should stay constant as equivalent inventory members are added. |

The reviewer’s 157-test run, completion comparisons and *ánfora* holdout establish the behavior to preserve. At review time all four findings were open pending regression coverage, the optimized measurement and a full suite run on the fixes.


## Resolution

All four findings are closed. All 164 XCTest cases passed on macOS with Apple Swift 6.4.4, including seven new regressions.

- **Literal IDs.** A string-keyed dictionary preserves profile target IDs through Foundation’s snake-case strategies. With both `v_a` and `vA` present, the direct Codable round trip still lengthens only `v_a`.
- **Diagnostics.** Fixed and feature-changing rules share the condition-contradiction checks. An impossible surface rule identifies the target and the authored change. A surface target excluded by every licensed slot receives `.unlicensedTarget`. The control rule remains reachable. [Diagnostic regressions](../../Tests/LingvaKitTests/SurfaceDiagnosticTests.swift)
- **Neighbour references.** For both missing phonemes and missing classes, the in-memory error identifies the target and the canonically ordered rule and condition. The loader retains each reference’s position from the original JSON. Reversing the arrays in the fixture changes both reported indices from 1 to 0. [ID and reference regressions](../../Tests/LingvaKitTests/SurfaceProfileCodingRegressionTests.swift)
- **Isolated donors.** The evaluator groups candidates by matching neighbour tests and the feature values eligible for copying on that side. The boundary stays a separate choice. Inapplicable or unspecified donors stay distinct when their IDs can appear in the error. The reviewer’s 252 isolated outcomes again agreed with all 6,048 fully specified completions. [Donor regressions](../../Tests/LingvaKitTests/SurfaceDonorTests.swift)

### Optimized donor benchmark

The fixture realizes a single isolated short oral vowel. Its rules copy nasality from a preceding vowel and quantity from a following vowel in the same word. Each timing below is the median of seven single realizations after one warm-up per inventory size. Sizes were interleaved, profiles were constructed outside the timed interval, and every result was checked for [a]. Both revisions used Apple Swift 6.4.4 with `-O -whole-module-optimization`.

| Inventory members | Reviewed code | Corrected code |
| ---: | ---: | ---: |
| 64 | 6.430 ms | 0.079 ms |
| 128 | 25.105 ms | 0.147 ms |
| 256 | 99.911 ms | 0.289 ms |
| 512 | 404.020 ms | 0.569 ms |

Each side now contributes one equivalent vowel and one possible word boundary. The evaluator checks four pairs at all four sizes. Increasing the inventory eightfold took about seven times as long on the corrected code, consistent with scanning the candidates on each side.
