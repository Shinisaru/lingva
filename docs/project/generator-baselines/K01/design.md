# K01 word-boundary phonotactics proposal

This proposal covers the approved [R58 boundary behavior](../../phonotactics-generation.md#approved-boundary-scope) and D94. The [frozen schema 33 baseline](README.md) remains the reference for existing behavior. The API, composition rules and storage below are candidates for review before implementation.

## Proposed declarations and calls

Add an optional `Phonology.wordBoundaryRestrictions` value of type `WordBoundaryRestrictions`. A named throwing method, `withWordBoundaryRestrictions(_:)`, returns a checked copy with the supplied record. Passing nil removes the record. Keep the existing initializer signatures, including the full `nonlocalRules:` overload, and route them through the common checked initializer with no boundary record. Keep all existing validation and search signatures and inferred function references.

The record has two ordered arrays, `positionalPatterns: [PositionalPattern]` and `forbiddenHiatus: [ForbiddenHiatus]`. Each positional row has a `margin` of `onset` or `coda`, a `scope` of `wordInitial`, `nonInitial`, `nonFinal` or `wordFinal`, and `alternatives: [[Phoneme.Match]]`. Each hiatus row has ordered `left` and `right` matchers. Reuse local ID, feature and class matchers.

```swift
func validateSample(_ baseline: Phonology, supplied: PhonologicalWord) throws -> Phonology {
    let restricted = try baseline.withWordBoundaryRestrictions(.init(
        positionalPatterns: [
            .init(margin: .coda, scope: .nonFinal, alternatives: [[]]),
            .init(margin: .coda, scope: .wordFinal, alternatives: [[], [.id("n")]])
        ],
        forbiddenHiatus: [.init(left: .id("a"), right: .id("i"))]
    ))
    try restricted.validate(phonologicalWord: supplied)
    _ = try restricted.syllabifications(of: ["t", "a", "n", "a"])
    _ = try restricted.preferredSyllabifications(of: ["a", "i"])
    return restricted
}
```

- A row permits a complete match to any of its alternatives. Every applicable row and the existing global constituent pattern must admit that margin. A missing row adds no condition. `[[]]` permits only an empty margin. Reject a zero-alternative row, duplicate margin/scope keys and exact duplicate alternatives. Different patterns may license the same span once. Keep array order for diagnostics and replay. Compute the initial and final flags independently from the first and last syllable. Their complements select non-initial and non-final occurrences. A singleton satisfies both `wordInitial` and `wordFinal`.
- Hiatus means the last occurrence in the left nucleus and the first in the next nucleus are both inventory vowels, with the left coda and right onset empty. Match the ordered endpoints within one phonological word. In `[u,a].[i,e]`, a ban on `a → i` applies. It also applies when other positions in those nuclei contain syllabic consonants. A syllabic consonant at the contact fails vowel eligibility. `aj.i` and `a.ji` have intervening margins when `j` is a consonant. A diphthong participates as its single ID and a shared nucleus has no boundary at the two-ID contact. Retain the supplied parse and sound sequence.
- The inverse vowel control uses existing nucleus patterns to omit the shared `[a,i]` alternative, with `a` and `i` separately licensed and the hiatus ban absent. Leave the separate trajectory ID licensed in both controls.

## Validation, search and authoring

| Current owner | Proposed change |
| --- | --- |
| [Phonology.validate](../../../../LingvaKit/Models/Phonology/Phonology.swift), [Syllable.firstPatternViolation](../../../../LingvaKit/Models/Phonology/Syllable/Syllable.swift) and [Phonology+Junctures](../../../../LingvaKit/Models/Phonology/Phonotactics/Phonology+Junctures.swift) | Share role and contact predicates. Preserve inventory and global patterns as the first checks. Evaluate applicable positional rows in syllable and declaration order, then existing junctures, new hiatus bans and the existing flat hard-word check. Existing junctures keep their current endpoints and scope. |
| [SyllabificationChart and ParseIterator](../../../../LingvaKit/Models/Phonology/Phonotactics/Phonology+Syllabification.swift) | Keep the global span chart as a reachability superset and keep the legacy fast path for absent declarations. Check the actual role when the coda end is known. In `allowsSyllable`, filter the actual split and the hypothetical earlier splits used by `hasLongerOnset` with the same constraints. Recheck the changed left coda and right onset for every hypothetical split. Preserve repeatable, lazy enumeration and protect against repeated failed suffix work. With endpoint-only hiatus, the previous nucleus end, next onset offset, previous initial flag and flat IDs retain the criteria needed by the current suffix state. Verify that invariant with exhaustive short sequences. |
| [LicensedJunctureContexts](../../../../LingvaKit/Models/Phonology/Phonotactics/LicensedJunctureContexts.swift), `licensedMargins(for:)`, `validate(fragment:)` and `Phonology.realize(_:)` | Build constituent alternatives for the four existing roles. Intersect alternatives of the same length by intersecting their per-slot member sets. Preserve the unrestricted loop when no list applies. Test hiatus on cross-syllable nucleus-to-nucleus arcs only. Include new matchers and vowel eligibility in the fragment representative grouping. For an active boundary record, require a complete start-to-end path for the exact fragment in some role, including legacy junctures and the hard-word product state. Fragment realization must use those same licensed margins. Keep existing inventory and constituent errors before graph feasibility, and keep the fragment error when the graph has no witness. Leave the complete-word realization entry point's validation contract intact. |
| `Phonology.authoringDiagnostics` | Select the same word graph whenever a boundary record is active, even in a profile with no older hard rules. Test reachability of existing sequence/allophonic targets and agreement with fragment feasibility. Keep the existing diagnostics API. |

The ranking change must handle a shorter lawful onset after the normal winner is removed. With an open later onset and a legal non-final `n` coda, maximal onset for `tana` prefers `ta.na`. Require empty later onsets and `tan.a` must become preferred. Both different nucleus spans and ties stay separate. A known input with no legal division returns an empty search result.

A fragment needs one witness that satisfies all constraints together. In a synthetic profile with initial `p`, later `t`, non-final coda `n` and an old `n → t` coda-to-onset ban, `pa.ta` is legal but fragment `pan` has no embedding. An isolated positional match is insufficient.

## Diagnostics and optional persistence

Propose a separate `WordBoundaryViolation` value with a rule reference and a right-hand location. Use rule references `positionalPattern(index:)` and `forbiddenHiatus(index:left:)`, with the latter carrying the left nucleus location. Include a syllable index, constituent and optional segment position on the right. Follow the existing longest matching prefix for a positional mismatch. With no supplied occurrence at the mismatch, locate the constituent itself. Put hiatus at the first member of the right nucleus. Preserve exhaustive switches on the existing public error enums.

| Check | Proposed indexed location or routing |
| --- | --- |
| Unknown class in a positional slot | `data/1/phonology/wordBoundaryRestrictions/positionalPatterns/0/alternatives/1/0/value`. Reuse the matcher format and report the owning variety. |
| Unknown right member in a hiatus pair | `data/1/phonology/wordBoundaryRestrictions/forbiddenHiatus/0/right/value`. Locate a duplicate declaration at the later row. |
| Stored `tan.a` rejected by a non-final coda row | `data/1/phonologicalForms/tan-a/syllables/0/coda/0`. Keep the row index and scope in the reason. |
| Stored `a.i` rejected by hiatus row 0 | `data/1/phonologicalForms/a-i-separate/syllables/1/nucleus/0`. Keep the left nucleus occurrence and row index in the reason. |

[PhonologicalForm](../../../../LingvaKit/Models/Phonology/Word/PhonologicalForm.swift) already validates construction with a profile and separately validates in its record decoder. Catch the new error at both seams. For form attachment, use existing `LanguageConfigurationError.invalidField` with a relative form path and let [Language](../../../../LingvaKit/Models/Language/Language.swift) attach the owner ID. For decoding, preserve the coding path, literal form key and reason so the existing collection decoder supplies the entry index and owner. Standalone forms retain their current profile-free construction.

Propose one optional `wordBoundaryRestrictions` object under each variety's `phonology`. The two arrays use the member names in the Swift sketch. Report the same declaration tails from Swift construction, relative to the phonology. A positional row encodes, for example, `{"margin":"coda","scope":"nonFinal","alternatives":[[]]}`. A hiatus row encodes `{"left":{"kind":"id","value":"a"},"right":{"kind":"id","value":"i"}}`. Reuse strict keyed decoding and indexed arrays. Require both arrays when the object is present. Reject null, unknown fields and malformed or duplicate rows. An empty two-array record normalizes to absence. This retains the same minimum version as omission.

Use the next available schema version, 34 on this baseline, whenever an effective record is present. In `Phonology`, gate decoding by the known version, encode only an effective record at the new version, include the record in authored equality, and check its version floor before the earlier returns in `minimumSchemaVersion`. In bare Codable, recognize the key as a capability marker for the existing required modern fields. The existing `Phonology → Language → Entry` maximum propagates to [ConfigurationFile](../../../../LingvaKit/Models/Language/Configuration/LanguageConfiguration.swift). Raise `ConfigurationFile.currentVersion` independently of the schema 33 family floor. Reject a supplied record under an earlier header, and keep it optional for the unaffected entry of a mixed new-version file. Continue to let [ConfigurationKeyValidator](../../../../LingvaKit/Models/Language/Configuration/ConfigurationKeyValidator.swift) enforce original header and duplicate-key validation. Verify split and reassembly through public APIs and byte-identical saves of unaffected files.

## Verification to require in K01

- Replay the frozen client and files, legacy initializer references and exhaustive switches on public enums. Test missing and empty records, earlier-reader rejection of a real new-version record, literal numeric-looking IDs, mixed entry orders, strict keys and exact owner/path. Require semantic and byte-stable round trips.
- Compare supplied legality, discovered legal sets and preferred subsets against an independent bounded enumeration. A final-only `n` coda admits `tan`, `ta.na`, `a.tan` and `a.ta.na` and rejects `tan.a` and `a.tan.a`. A separate synthetic Midiki-inspired control with internal `k` and final `n` codas admits `tak.a` and `tan` and rejects `tak` and `tan.a`. Test initial `t` and later `p` onsets with `ta`, `ta.pa` and rejected `pa` as a complete word. Include the shorter-onset ranking fallback and a fragment with and without a legal whole-word embedding.
- Verify both directions of the hiatus versus shared-nucleus contrast. Check both occupied-margin directions, mixed nuclei, longer endpoints, reversed or repeated pairs, local ID reuse, and a named diphthong alongside another vowel. Recheck the same controls after save and reopen. Exercise a long input with many overlapping matchers and no legal suffix to guard against loss of bounded stack use or suffix pruning.

Confirm intersection versus override, the four scope selectors and how to handle a well-formed intersection that leaves a role unreachable. This proposal permits such a role and lets the licensed graph expose its effects. A declaration-wide satisfiability requirement would be a separate policy choice. Confirm the version and empty-record normalization with the storage owner before changing any format.
