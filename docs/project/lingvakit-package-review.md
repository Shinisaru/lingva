# LingvaKit package review

Reviewed revision `e03ddea` on 2026-12-24. The review covered the SwiftPM manifest, the library outside `Models/Orthography/`, and its corresponding XCTest coverage. The full macOS package suite passed all 95 tests with Apple Swift 6.4.4.

## P2 · Version 1 migration silently discards conflicting fields

In an otherwise valid v1 consonant record, supply both `"aspiration":"unaspirated"` and `"aspiration":"postaspirated"` in the same object. Loading succeeded. Saving and reopening produced a v3 record containing only `unaspirated`. The loader skips duplicate-key inspection for v1. By the time migration reads the consonant, the keyed container exposes just one value. [LanguageConfiguration.swift, line 44](../../LingvaKit/Sources/LingvaKit/Models/Language/LanguageConfiguration.swift#L44)

Check v1 input for repeated object keys before migration and report the repeated field. Cover a conflicting feature in a regression test alongside the existing migration case for an accepted legacy `familyID` field.

## P2 · Two varieties can claim the same address in one configuration

A collection containing `(id: "x", name: "North")` and `(id: "x", name: "South")` loaded, saved, and reopened with both IDs equal to `"x"`. The initializer checks only that the collection has an entry. A relation targeting `"x"` can designate either variety. If both own a form called `"f"`, the documented questionnaire address `("x", "f")` is ambiguous too. [LanguageConfiguration.swift, line 27](../../LingvaKit/Sources/LingvaKit/Models/Language/LanguageConfiguration.swift#L27) · [Form addressing contract](swift-model-proposal.md#lexical-tone-in-version-6)

Detect repeated variety IDs during construction and loading. For a file, identify the later entry’s `/data/1/id` in this example. Existing files with collisions need a diagnostic that lets their author choose the intended IDs and relation targets.

## P2 · Isolated realization admits an impossible neighbouring segment

Declare a variety with just two legal syllables, /a/ and /ka/. Let /a/ realize as [ə] immediately after /k/ in the same phonological word and as [a] elsewhere. For an isolated **onsetless** /a/, the preceding context can be a word boundary or the final /a/ of another syllable. Every legal completion therefore gives [a]. The complete inputs /a/, /a.a/, and /ka.a/ passed validation and produced [a] for the final nucleus. `realize(_:)` returned `.undetermined` for that same isolated syllable. [Phonology.swift, line 481](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L481) · [IsolatedRealizationTests.swift](../../LingvaKit/Tests/LingvaKitTests/IsolatedRealizationTests.swift)

The unknown-neighbour branch selects representatives from the whole inventory, which admits a syllable-final /k/. Restrict inferred neighbours to segments that can occur at the relevant edge of a licensed syllable. Extend the existing comparison against concrete completions with a variety that declares patterns.

## P2 · Programmatic form validation drops the offending occurrence

In a three-syllable form `f`, put unknown phoneme `q` at syllable 2, nucleus position 0. Constructing the `Language` returns only `unknownFormPhoneme(formID: "f", id: "q")`. With valid segments and an undeclared tone `X` on syllable 2, it returns only `unknownFormTone(formID: "f", id: "X")`. An authoring client must search the form again to locate the answer to correct. The file loader already provides a field path for both errors. [PhonologicalForm.swift, lines 127–139](../../LingvaKit/Sources/LingvaKit/Models/Phonology/PhonologicalForm.swift#L127) · [Authoring contract](swift-model-proposal.md#lexical-tone-in-version-6)

Preserve the occurrence from the underlying `PhonotacticError`, and retain the syllable index when checking a tone association. Test the throwing `Language` initializer with an invalid reference on a later syllable and assert its location.

## P2 · Duplicate inventory keys omit the variety and field path

Give two varieties their own phoneme `p`, then repeat the `"p"` inventory key within the second variety. Loading correctly fails, but the entire diagnostic is `duplicatePhoneme(id: "p")`. Both varieties own a `p`, so that error cannot identify which inventory to repair. Other duplicate object fields already carry the language ID and path. The v1 array migration also drops the index when it detects two records with the same phoneme ID. [ConfigurationKeyValidator.swift, line 60](../../LingvaKit/Sources/LingvaKit/Models/Language/ConfigurationKeyValidator.swift#L60) · [LanguageConfiguration.swift, line 187](../../LingvaKit/Sources/LingvaKit/Models/Language/LanguageConfiguration.swift#L187)

Return the owning variety and `/data/1/phonology/phonemes/p` for the dictionary example. For a v1 inventory array, point to the second record’s `id`. Exercise both in a collection where the other variety legitimately uses the same local ID.

## P3 · Reachability diagnostics overlook constituent restrictions

In the /a/, /ka/ variety above, give /a/ an ordinary rule conditioned only on `.inConstituent(.nucleus)` and a distinct elsewhere phone. Every licensed /a/ is a nucleus, so the elsewhere phone is unreachable. The observed `authoringDiagnostics` was empty. Its coverage check enumerates generic onset, nucleus, and coda positions without consulting the target’s permitted positions. [Phonology.swift, line 340](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology.swift#L340) · [Documented diagnostics](swift-model-proposal.md#implemented-root-and-file-format)

Evaluate coverage against positions the target can occupy under the declared patterns. Test the restricted variety and a control that also licenses /a/ in the coda, where the elsewhere phone is reachable.

## Maintainer response

I accepted all six findings at `e03ddea` after checking the cited code paths and existing assertions against the reviewer’s reproductions. The 95-test pass above is the reviewer's baseline.

| Finding | Disposition and regression criterion |
| --- | --- |
| **1 · Conflicting v1 fields (P2)** | Inspect repeated object keys in supported v1 input before migration reads model values. The conflicting aspiration example must fail at the repeated field while a single legacy `familyID` remains accepted. Preserve the existing v1 handling of unrelated legacy fields. |
| **2 · Duplicate variety IDs (P2)** | Enforce unique language IDs within one configuration through both public constructors and the loader. Report the later occurrence at `/data/1/id`. Leave the choice of replacement IDs and relation targets to the author. Two distinct varieties can still reuse a local phoneme or form ID, and a relation can still target a variety stored separately. |
| **3 · Impossible isolated neighbour (P2)** | The realization code uses the whole inventory to stand in for unknown neighbours. In the reviewed profile every licensed syllable ends in /a/, so isolated onsetless /a/ must yield [a]. For a previous neighbour use licensed syllable endings, for a following neighbour use licensed beginnings, and retain the word-boundary possibility. Compare against validated concrete completions in both directions. As a control, license final /k/ and verify that the isolated result becomes undetermined when the completions disagree. |
| **4 · Lost form occurrence (P2)** | Preserve the form ID, syllable index, constituent, segment position and unknown phoneme ID when constructing a language in memory. For an unknown tone, retain the form ID, bearer syllable index and tone ID. The bearer index is the correction address even when the serialized annotations are sparse. Test a later syllable and a repeated bad ID so the diagnostic identifies an actual occurrence. |
| **5 · Unlocated duplicate inventory ID (P2)** | Keep the existing duplicate-phoneme reason and attach the owning language and source path. Check `/data/1/phonology/phonemes/p` for repeated object keys and `/data/1/phonemes/1/id` for the second record in a v1 array. Existing tests assert the bare error case and, for v1, the entire localized message. Update those assertions to protect both the reason and the location. |
| **6 · Reachability over impossible positions (P3)** | Evaluate coverage for the particular target. In the restricted profile, all occurrences of /a/ are nuclei and the nucleus rule exhausts them. The diagnostic must flag the elsewhere phone. Allowing /a/ in the coda provides a counterexample and must clear the diagnostic. When neighbour conditions are present, retain only combinations of positions and neighbours that can coexist in a licensed parse. |

I would address **1, 2 and 5 together** in the configuration loader. Finding **4** concerns the public Swift error API. Existing callers can pattern-match those cases, so the patch should preserve existing case signatures where practical and document any change in the errors callers receive. These fixes can use the current on-disk schema.

Findings **3 and 6** should share the logic that determines which contexts the inventory and constituent patterns license. Check that every slot of a candidate pattern can be filled. An empty coda can expose the nucleus as the final segment. Two neighbours used in a coverage proof must fit the same pattern alternative. A target with no licensed occurrence warrants a distinct diagnostic from one whose ordinary rules exhaust its licensed occurrences. Existing realization of explicitly supplied parses can remain available while inference about missing context uses these constraints.

## Verification

All six findings were fixed on 2026-12-24. The full LingvaKit suite passed all 106 XCTest cases on macOS.

- Findings 1, 2 and 5 have regression tests for conflicting v1 aspiration fields, both configuration constructors, duplicate variety IDs across schema versions 1–7, and both inventory representations. A positive round trip preserves distinct forms with the same local ID in two varieties. [Configuration tests](../../LingvaKit/Tests/LingvaKitTests/LanguageConfigurationTests.swift) · [Form tests](../../LingvaKit/Tests/LingvaKitTests/LexicalToneTests.swift)
- Finding 4 has tests for repeated unknown segments and tones on later syllables. A separate file test places an unknown tone on syllable 2 in annotation entry 0 and checks both coordinates. [Form tests](../../LingvaKit/Tests/LingvaKitTests/LexicalToneTests.swift)
- Findings 3 and 6 have tests comparing isolated outcomes with validated complete words. Coverage tests include a reachable coda fallback, two neighbours tied to a single pattern alternative, and an unfillable slot. An authored target with no licensed occurrence receives `.unlicensedTarget(target:)`. [Realization tests](../../LingvaKit/Tests/LingvaKitTests/IsolatedRealizationTests.swift) · [Diagnostic tests](../../LingvaKit/Tests/LingvaKitTests/AllophonicDiagnosticTests.swift)
