# M04 · How dictionary entries are formed from other entries

**Option A approved by the Product Manager, 2026-12-29.** Package baseline `7214d86`. [D27 and D36](architecture.md#decision-register) · [R5 and R35](requirements.md#approved-scope-from-the-project-owner) · [M04 roadmap](toolkit-implementation-roadmap.md#2-lexemes-and-word-forms) · [Tested starting point](derivation-baseline.md)

## What the author records

The dictionary already knows that *wrote* is a past form of WRITE. It can also contain a separate entry for WRITER. M04 lets the author record “I formed WRITER from WRITE.” A caller can then start at either entry and find the other.

| Example supplied by the author | What the dictionary shows |
| --- | --- |
| *wrote*, the past of WRITE | One form within WRITE. The existing paradigm handles this. |
| WRITER and REWRITE, both formed from WRITE | Two separate entries with WRITE as their direct base. Each keeps its own meanings and forms. |
| An invented verb *lum* “to signal” and noun *lum* “a signal” | If the author formed the noun from the verb, the link can say so even when the words sound identical. |
| A → B → C | B has A as its direct base. C has B as its direct base. The caller can follow both steps. |

A link records the author’s analysis within a single variety. The toolkit never infers one from spelling, sound, meaning or shared family membership. A missing link means the author has supplied no such analysis. It says nothing about whether an entry is complete or historically original.

## Decision for M04

**Single-base derivation.** Allow at most one direct base for each derived entry. Allow many words to come from one base and allow chains. This gives a clear answer to “Which word did you form this one from?” and lets authors record a relationship without inventing a suffix or a grammatical change.

**Compounds are a separate task.** For example, a dictionary might describe TOOTHBRUSH as TOOTH and BRUSH used together. The author would have to group the parts and record their order. Two separate links could also mean that the author is choosing between two possible explanations. Keep joint parts and competing analyses distinct. Authors can still enter compounds as words in the dictionary.

The decision leaves sense-to-sense links, automatic word formation, historical borrowing and inferred analyses outside M04. M05 covers saving links. Until then, a save that would lose them must fail safely.

## Swift handoff

- Add an immutable `WordStructure.Derivation(baseEntryID:derivedEntryID:)`. Use a throwing `replacingDerivations(_:)` to return a validated copy, preserving existing initializers, entries, patterns, feature rules, realization rules and both kinds of exceptions. Clearing the list removes only these links. Include the relationships in equality.
- Resolve both IDs locally in the same `WordStructure`. Reject missing entries, self-links, duplicates, a second direct base and cycles. Identify the offending declaration by its authored index and field. Use an iterative cycle check so long chains do not exhaust the call stack.
- Offer direct lookup in both directions. Return no base or an empty list for a known entry without a recorded link. Diagnose an unknown entry. Return direct derivatives in stable entry-ID order regardless of declaration order. Preserve existing senses, form and cell IDs, word checks and reading selections.
- Protect direct encoding and single or mixed saves before replacing any file. Diagnose otherwise savable descriptions at `description/words/derivations` and preserve existing diagnostics for earlier unsupported data. Include word structures supplied through clauses. Keep v23–25 bytes unchanged.
- Add dedicated tests alongside the [baseline tests](../../Tests/LingvaKitTests/DerivationBaselineTests.swift) covering the examples above, a control with no link, reordered input, a multi-step cycle, repeated local IDs across varieties and a missing endpoint present only in a sibling variety. Include a runnable public example, focused and full tests, a separate Swift client, Release, guides, compatibility checks and independent review.
