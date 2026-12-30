# M03 · Additional and replacement forms

**Approved for implementation by the Product Manager, 2026-12-29.** Package baseline `72fb313`. [Roadmap](toolkit-implementation-roadmap.md#2-lexemes-and-word-forms) · [D6, D27 and D33–D35](architecture.md#decision-register) · [R5, R11 and R35](requirements.md#approved-scope-from-the-project-owner) · [Exception baseline](paradigm-exception-baseline.md)

Describe irregular words in their dictionary entries. For MOUSE, the author supplies *mice* as its only plural. The author need never enter *mouses* or invent a transformation from *mouse* to *mice*. The regular plural pattern stays unchanged for other nouns. Keep the result of the [regular check](realization-rules-proposal.md) visible so the caller can see why a form was accepted or blocked.

## What the author supplies

Describe one variety at a time. British English and American English have separate `Language` records in the same family. Each dictionary lists only the forms accepted in its own variety. A shared family or ancestor never adds forms or exceptions to either dictionary. M03 needs no dialect labels on forms.

Identify the grammatical use, list the exceptional forms and say whether the regular choice remains available. A word can be irregular in some uses and regular in others. For GO, record *went* for the simple past and *gone* for the past participle. They serve different uses. For LEARN, record an additional form only if this variety accepts both forms for the same use. A variety that accepts only *learned* needs no entry for *learnt*.

| Author’s example | Regular candidate | Declared exception | Result in that grammatical use |
| --- | --- | --- | --- |
| LEARN, past, in a variety allowing both [forms](https://dictionary.cambridge.org/dictionary/learner-english/learn) | *learned* | *learnt* | Both can be used within this variety. |
| MOUSE, plural, replacement | *mouses* supplied as a deliberately regularized test candidate | *mice* | *Mice* is allowed and the regularized candidate is blocked. |
| Incomplete draft with a replacement left unspecified | An otherwise valid regular form | No replacement supplied yet | The regular check remains visible. The author must complete the entry before finalizing. |

The package checks a supplied choice and never constructs a candidate. The MOUSE example describes a single entry in the illustrative variety.

## Completeness during language creation

[R11](requirements.md#approved-scope-from-the-project-owner) requires a complete description before finalization. For inflection, account for every relevant use through a regular pattern, explicitly supplied forms, or an explicit statement that the use is unavailable. A declaration of irregularity alone cannot complete an entry. A known whole form can be complete without being split into smaller parts.

The [three M01 states](paradigm-cells-proposal.md#three-states-for-missing-forms) still describe partial evidence. The toolkit can inspect drafts and report uncertainty. The authoring workflow must flag unresolved required information for correction. The M03 check below evaluates individual choices and cannot certify a complete language.

## Checks within one variety

1. **Limit each exception to an entry, grammatical cell and named rule.** The rule reference identifies which regular check the entry qualifies. The authoring agent can supply that reference when unambiguous. Identify the exceptional form by its local ID within that entry. Require explicit selection of both the cell and a form linked to it before applying an exception. An ordinary form shared between cells A and B may be blocked in A and still fit in B. Bare *sheep* cannot select a cell by itself.
2. **Require enough stored evidence for either kind of exception.** A known form linked to the cell can qualify without internal segmentation, a separate suffix or an assertion of zero. The cell and the form together must establish the rule’s target and additional conditions. An explicitly recorded morpheme with an incomplete required bundle leaves the exception unresolved. A reading cannot supply a missing fact about the stored exception. An unresolved exception neither licenses a variant nor suppresses its peers.
3. **Keep alternatives local.** Use M01’s existing support for multiple forms only when the selected variety allows them. Complete replacements and additional forms can coexist. Each explicitly licensed form survives. A complete replacement excludes ordinary peers only in the same scope. Reject contradictory or duplicate declarations for the same entry, cell, rule and form. Never use declaration order as a preference.

## What the caller sees

Run the existing [M02 check](../../LingvaKit/Models/Grammar/WordStructure+RealizationRules.swift) first. Preserve its complete result, including expected and observed evidence, reason and paths. Return a separate effective outcome, explanation and contributing exception IDs in stable order. Report unresolved evidence separately from IDs that changed the outcome.

| Situation | Effective behavior |
| --- | --- |
| Invalid reference, incompatible claims, missing mandatory reading link or invalid projection | Preserve the validation error. An exception cannot repair invalid data. |
| Rule outside scope or rule applicability unknown | Preserve the M02 result. No exception applies. |
| Missing entry, selected cell or selected form | Retain the regular result and indicate that the exception check lacks a selection. Never infer a unique candidate. |
| Direct, complete additional or replacement declaration | Report `.licensedByException` even if the regular marker conflicts or its expression is unresolved. Do not invent a successful marker comparison. |
| The selected form’s own exception lacks required evidence | Report the exceptional claim as unresolved. Keep an independent regular fit if no complete replacement excludes ordinary forms. Otherwise the effective answer is insufficient information until that claim is resolved. |
| Ordinary peer with at least one complete replacement in scope | Report `.conflicts` with the blocking IDs. A proven replacement settles eligibility even when the ordinary marker’s sounds are unknown. |
| Only additions or incomplete replacements concern other forms | Retain the regular result. |

The [existing order checks](../../LingvaKit/Models/Grammar/WordStructure+Patterns.swift) retain their current behavior. In particular, they can license an incomplete additional variant. M03 applies the same completeness test to both kinds of realization exception. Neither check changes agreement, lexical identity or phonological ownership.

## Swift handoff

- Add a separate `WordStructure.RealizationException` with `id`, `entryID`, `cellID`, `formID`, `ruleID` and `effect`. Offer `withRealizationExceptions(…)` and `checkRealizationWithExceptions(ruleID:on:in:using:)`. Leave existing constructors, function references, result enums and checks intact.
- Validate declarations at construction. Require nonempty unique exception IDs, existing entries and rules, available cells, linked forms and compatible scope. Report known contradictions at the exact declaration field. Keep a possible but incomplete condition distinguishable from a contradiction.
- Test two varieties in one family with identical local IDs. Declare an additional form in only one variety and confirm that the other gains no permission to use it. Also test both examples, two rules on one cell, a shared form across cells, reused IDs across entries, multiple exceptions in reversed order, missing selections, and a condition supplied only by the reading. Cover incomplete additions and replacements, the original Turkish order checks and agreement. Verify effective and regular results independently.
- A known whole form can support a dictionary declaration. To exercise a reading today, supply valid segment coverage, for example one stem covering the complete irregular form. Keep F01–F03 separate. Test save rejection before file replacement and preserve unaffected v23–25 bytes until M05 adds persistence.
- Keep implementation and its dependent tests together. Include a runnable public example, focused and full suites, an external Swift client, Release, guides, compatibility checks and independent review.
