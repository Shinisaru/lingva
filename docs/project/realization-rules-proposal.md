# M02 · Checking how a grammatical value is expressed

**Approved for implementation, 2026-12-29.** Start from the integrated M01 package at `449d0c5`. [Roadmap](toolkit-implementation-roadmap.md#2-lexemes-and-word-forms) · [D27, D33 and D34](architecture.md#decision-register) · [R35](requirements.md#approved-scope-from-the-project-owner) · [Tested examples and sources](realization-evidence-baseline.md)

In the supplied English example, *cats* and *hats* are plural. The grammar can already confirm that the plural marker comes after the stem. Replacing the marker’s sound `s` with `z` still passes both checks. M02 will let an author write one rule for those two entries and ask whether the marker itself matches.

## What an author chooses

1. **When the rule applies.** Name one local category and value, such as number and plural. Optionally restrict the rule to particular entries and additional local values. This example covers CAT and HAT. It makes no claim about all English plurals.
2. **What to expect.** Specify the ordered underlying phoneme IDs belonging to the marker, or explicitly require zero expression. Zero means that the value is expressed without an overt marker. An overt rule can optionally require a particular grammatical morpheme ID as well. This lets two markers sound alike while serving different purposes.

Check one named rule against one grammatical word in a supplied reading. The rule checks the marker’s material. A separate order rule checks its position. Neither rule generates forms.

| Supplied example | Expected result | Explanation |
| --- | --- | --- |
| *cats* or *hats* with `s` linked to plural | Fits | A single rule works across both stems, including when order is unrecorded. |
| Same plural marker with `z` substituted | Conflicts | The value and order still fit. The supplied material differs. |
| Singular *cat* or *hat* | Outside scope | The rule only applies to plurals. |
| Lavukaleve *el* and *mel* | Fits | One dual rule expects `l` for exactly two people, whether the listener is included or excluded. Substituting `n` conflicts. |
| Lavukaleve *e* and *me* | Outside scope | These examples refer to more than two people. |
| Bare *sheep* with no number selected, under a separate plural rule for SHEEP | Insufficient information | A shared form cannot choose between singular and plural. |
| Plural selected but no expression recorded, in a valid reading | Insufficient information | A selected cell establishes number. It supplies no marker. |
| Synthetic plural explicitly marked zero | Fits a zero rule and conflicts with an overt rule | An explicit zero is positive evidence. An omitted annotation leaves the question open. |

## How much evidence is enough?

Use the [M01 evidence contract](paradigm-cells-proposal.md#selection-and-evidence) for the selected cell, form and occurrence. Retain all three sources. A known mismatch in any condition, including an inapplicable category or excluded entry, gives `.notApplicable`. Otherwise an unresolved condition gives `.insufficientInformation`. Keep omitted and explicitly unknown claims distinguishable. Only evaluate the expected marker once applicability is established.

For an overt marker, require an explicit link from the target feature in the reading to the occurrence that expresses it before comparing phonemes. A dictionary form may name a part called `ending` while the reading calls it `ending-token`. If two occurrences use the same grammatical morpheme, guessing which one the author meant can change the answer. Preserve a form-only link as evidence that the marker is overt. It can contradict a zero rule, but cannot establish a phoneme match. Explicit zero on either validated source is enough to check zero.

Follow the occurrence’s validated spans in phrase order. Compare all and only its underlying phoneme IDs, including repetitions and separated spans. Preserve the spans for inspection. This check makes no claim about the spacing between them. The same sound in the stem, the spelling and later changes in pronunciation cannot establish a match. If the rule also names a morpheme, a known different identity conflicts even when the sounds agree.

Broken links, conflicting authored claims, incomplete required bundles and invalid segment coverage remain validation errors. The four results describe valid data. For example, the [Lavukaleve fixture](../../Tests/LingvaKitTests/RealizationEvidenceBaselineTests.swift) requires an explicit dual link on the marker. Removing that mandatory link still throws. Use a valid permissive fixture to test missing evidence.

## Swift handoff

- Add a named `WordStructure.withRealizationRules(…)` factory alongside the [existing constructors](../../LingvaKit/Models/Grammar/WordStructure.swift). Keep entries, order patterns, exceptions and feature rules available together. Preserve old Swift initializer and factory references. Index realization rules by unique nonempty local IDs.
- Offer `words.checkRealization(ruleID:on:in:using:)` with a word ID, prepared reading and language. Use [validated projection](../../LingvaKit/Models/Grammar/Grammar+Projection.swift) and [feature evidence](../../LingvaKit/Models/Grammar/WordStructure+FeatureChecks.swift). Resolve each span by spoken word occurrence and input segment range. Preserve the distinction between local link IDs, grammatical morpheme IDs and phoneme IDs.
- Return the rule and word IDs, selected entry, cell and form when present, conditions, expected and observed evidence, source paths, reason and outcome. Use `.fits`, `.conflicts`, `.insufficientInformation` and `.notApplicable`. Keep the result transient.
- Validate declared local values, entry restrictions, optional morpheme identity and a nonempty overt sequence. Reject inconsistent conditions. Check the phoneme inventory and variety at query time and when [binding a description](../../LingvaKit/Models/Language/Configuration/LanguageDescription.swift), including unused rules. Locate each failure at its authored field.
- Extend [save protection](../../LingvaKit/Models/Language/Configuration/LanguageConfiguration.swift) to prevent loss of rules before M05. Test a rule without paradigms or selections, direct encoding, single and mixed configurations and words supplied through clauses. Verify existing destinations survive rejection and unaffected files retain their bytes.

Developer 1 owns this change through the public Swift example. See the [independent assignments](toolkit-implementation-roadmap.md#independent-assignments-during-m02). Include the table above, repeated candidate owners with different material, a matching sound owned by the wrong occurrence, same-sounding morphemes, discontinuous spans, two varieties reusing local IDs and unchanged results after a phonetic change. Reproduce the baseline order and value results alongside the new results. Run focused and full tests, Release, guides, external Swift client and frozen compatibility checks, then submit to the shared reviewer.

Exception handling belongs to M03, derivation to M04 and storage to M05. Whole-form readings without detailed segment ownership remain with F01–F03. Automatic analysis, generation and translation remain outside this proposal.
