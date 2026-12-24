# Review of the uncommitted phonology v8 contribution

**Fix the two identifier collisions before committing.** Both affect clients using LingvaKit’s public `Codable` types with Foundation’s snake-case key strategies. The default `LanguageConfiguration` loader and saver use literal keys.

## P2 · Encoding a language can silently discard a form

Create two valid forms with IDs `wordID` and `wordId` and encode their language with `JSONEncoder.keyEncodingStrategy = .convertToSnakeCase`. Against the parent revision, the output contained both original keys. Against the contribution, the output contained a single `word_id` entry. Encoding succeeded in both cases. This also reproduces with a v6-compatible language using no new prosody features. [Language.swift, line 114](../../LingvaKit/Sources/LingvaKit/Models/Language/Language.swift#L114)

The new `superEncoder(forKey:)` call passes each form ID through the encoder’s field-name conversion. Encode a native string-keyed dictionary whose values carry the form and effective schema version. Add a regression assertion that both literal IDs and their records survive encoding, alongside the existing test that every form in a mixed v8 collection gets its required fields.

## P2 · Decoding mora counts can merge two inventory IDs

Round-trip a `MoraicAnalysis` with `nucleusMoras: ["aa_bb": .two, "aaBb": .one]` and `moraicCodas: ["aa_bb"]`, using `.convertToSnakeCase` on the encoder and `.convertFromSnakeCase` on the decoder. The encoded count table contained both original keys. Decoding succeeded with only one count under `aaBb`. The coda set still contained `aa_bb`. A later request for the mora count of nucleus `aa_bb` consequently lacks its authored value. [MoraicAnalysis.swift, line 21](../../LingvaKit/Sources/LingvaKit/Models/Phonology/MoraicAnalysis.swift#L21)

Decode `nucleusMoras` as a native `[Phoneme.ID: MoraCount]` dictionary so Foundation preserves its data keys. Validate the decoded IDs against the inventory and retain the original ID in any field path. The regression test should compare the entire decoded analysis with the original, including the two different counts.

## API behavior to document at acceptance

- **Standalone forms defer mora bounds to the language.** A form with one nucleus segment and an empty coda accepted and round-tripped a tone at mora index 99. The current model permits at most three moras on that parse. Embedding the form in a `Language` correctly rejected the address. Document that standalone decoding leaves the upper bound unchecked so a client importing individual forms knows when validation is complete. [PhonologicalForm.swift, line 250](../../LingvaKit/Sources/LingvaKit/Models/Phonology/PhonologicalForm.swift#L250)
- **Preserving lexical stress resolves unknowns.** Under an initial stress rule, passing `[.primary, .unannotated]` to `assigningStress(to:lexicalStress: .preserve)` returned `[.primary, .unstressed]`. An exact unstressed allophone on the second syllable changed from `.undetermined` to a definite [ə]. The tests expect this default. Document it on the public policy so callers know when assignment supplies information about a syllable that lacked a stress annotation. [Phonology+Prosody.swift, line 17](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+Prosody.swift#L17) · [v8 policy description](swift-model-proposal.md#weight-stress-and-mora-tone-in-version-8)
- **Exhaustive switches need migration.** An external client switching over every previous `AllophonicRule.Condition` case compiled against the parent and failed against this contribution until it handled `.stress(_)`. The new `LanguageConfigurationError` cases likewise expand its public switch surface. Include both changes in the compatibility decision for v8. [AllophonicRule.swift, line 10](../../LingvaKit/Sources/LingvaKit/Models/Phonology/AllophonicRule.swift#L10) · [LanguageConfigurationError.swift, line 26](../../LingvaKit/Sources/LingvaKit/Models/Language/LanguageConfigurationError.swift#L26)

## Verification

Reviewed the tracked diff and the eight new Swift source and test files against `272fe31`. All 123 macOS XCTest cases passed, including the 17 new cases. A separate check compared isolated realization and elsewhere-phone diagnostics with 3,060 concrete stress and word-context completions across 255 rule sets. All comparisons agreed. The two identifier collisions above were reproduced separately through the public Swift API.

## Maintainer response

I accept both P2 findings as blockers for the batch 3 commit. Form and phoneme IDs are author-supplied data. A caller’s key strategy may rename schema fields such as `phonologicalForms` and `nucleusMoras`, but each identifier inside those tables must retain its literal spelling. Both defects were open at the time of this response.

| Finding | Required fix and acceptance check |
| --- | --- |
| Form IDs collide on encode | Encode the forms as a native string-keyed dictionary. Give each value the enclosing schema version so a form with empty mora annotations still emits the required `moraTones` array in v8. With snake-case encoding, inspect the emitted JSON and assert that `wordID` and `wordId` each survive as a key with the corresponding record ID. Exercise both a v6-compatible language and v8. |
| Nucleus IDs collide on decode | Decode `nucleusMoras` as a native `[Phoneme.ID: MoraCount]` dictionary, then validate its literal keys against the enclosing inventory when available. With the paired snake-case strategies, require equality of the complete analysis, including `aa_bb: .two`, `aaBb: .one`, and the coda ID `aa_bb`. An unknown ID must still appear verbatim in its field path. |

I also accept the three API documentation findings:

- **Standalone form validation.** Document on `PhonologicalForm` that construction and standalone decoding check the syllable index and reject negative mora indices. The upper bound and the tone inventory are checked when the form is embedded in a `Language`. A successful standalone round trip therefore leaves language validation pending.
- **Lexical stress.** Document on `LexicalStressPolicy.preserve` that successful assignment produces a fully annotated word. For example, `[.primary, .unannotated]` becomes `[.primary, .unstressed]`. An exact unstressed condition can then select a definite phone.
- **Swift source compatibility.** The v8 acceptance decision should explicitly cover clients with exhaustive switches. Those clients must handle `AllophonicRule.Condition.stress(_:)` and the new `LanguageConfigurationError.invalidMoraTone(formID:address:reason:)` and `.missingWeightCriterion` cases when recompiling. Earlier configuration files remain readable.

The reviewer’s 123-test run and 3,060 stress comparisons provide the baseline for the fix. Closure requires the two collision regressions and a passing full suite on the corrected code.

## Resolution

Both identifier collisions are fixed. Native string-keyed dictionaries preserve the literal form IDs during encoding and the literal nucleus IDs during decoding. Each encoded form receives the enclosing schema version. Inventory validation still reports the original spelling of an unknown nucleus ID.

The three regression tests reproduced both collisions and the changed field path on the reviewed code. All three passed on the corrected code, and the full LingvaKit suite passed all 126 XCTest cases on macOS. The public form and stress-policy documentation now describes deferred mora bounds and stress completion. Decision D2 records the exhaustive-switch migration. [Regression tests](../../LingvaKit/Tests/LingvaKitTests/ProsodyConfigurationTests.swift) · [Swift compatibility](architecture.md#decision-register)
