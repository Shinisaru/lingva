# Step 7.4 · Generating historical sound changes

**31 December 2026.** [R73](requirements.md#approved-scope-from-the-project-owner) and [D110](architecture.md#decision-register) approve both routes for an individual word. It can adopt a licensed pronunciation or develop a plausible new one even when its cause is unknown. The procedure below is proposed. See the [research and reproducible checks](sound-change-research.md) and [Step 7.3 schedule](evolution-generation.md).

## How long should the starting settings apply?

An author starts with no nasal vowel contrasts. Speakers pronounce *pan* with predictable nasality before *n*. A daughter loses final *n*. It could keep *pã* distinct from *pa* or merge both as *pa*.

**Option A approved under [R74](requirements.md#approved-scope-from-the-project-owner) and [D111](architecture.md#decision-register).** Apply inventory settings to the starting ancestor. Let supported historical changes produce new contrasts and combinations, including sets absent from the sample. Show the difference and allow the author to protect a specific setting throughout a lineage.

Respect explicit protections, supported representations and the resulting stage’s own sound patterns. If an event would violate a protection, show the conflict. Never silently replace a chosen outcome with a merger.

## Proposed procedure

1. **Start from a stage.** Use its inherited forms, sound contrasts, permissible sequences, stress, tone and licensed variants. Include names and loans already adopted. Establish missing prerequisites or leave the proposal pending. Apply shared events once before branches separate.
2. **Select an eligible process.** Take the scheduled scope under R72. Consider each reviewed process once, then choose its eligible sound class and environment. For example, weakening *t* between vowels requires *t* in that environment. Include only processes with a supported direction, conditions and possible outcomes. Compare historical evidence with similar opportunities. Use neutral trial weights where comparable rates are unavailable. A blocked opportunity stays unused.
3. **Choose the source.** For adoption, keep a complete licensed pronunciation and its word, grammatical, register and phrase conditions. Broadening those conditions needs its own justification. An author’s preferred reading alone has no historical effect. For innovation, record the operation and input even if there is no recorded variant. The cause may remain unknown.
4. **Determine the extent.** Use the cases below. Choose stable identities from eligible material using the branch seed. Preserve the affected identities and examples that stayed unchanged. Retain the old variant alongside the new one when both survive.
5. **Apply the change.** Evaluate coordinated substitutions against one input snapshot. Each successive event sees the preceding output. Separate a pronunciation habit, a change to an inherited form and a change to the inventory. Check whether contrasts survive, merge or become restricted. Preserve the histories of words that now sound alike.
6. **Rebuild and validate.** Recompute affected inflections and transparent derivatives from a changed stem once. Check independently stored forms separately. Verify syllables, permitted sequences, stress, tone, variant conditions, exceptions and spelling links. Preserve spelling unless a writing change is specified. If a necessary consequence lacks a supported analysis, flag the event for review before accepting the stage.

## How far does one event spread?

| Extent | Scope and behaviour |
| --- | --- |
| Individual innovation | Local. Identify the word, particular form or stem variant. An unrelated word with identical sounds keeps its own history. |
| Partial spread | One pattern with a recorded set of adopters. Some words may keep both forms. Spread can stall. A later opportunity may extend it. Use word frequency only when the process and available evidence warrant it. |
| Regular change | One pattern applies at every eligible occurrence, even if only one word currently fits. Preserve explicit exceptions. Count the pattern once regardless of vocabulary size. |
| Coordinated restructuring | Several linked patterns or a system-wide change under R72. Define how the changes interact before applying them. |

When completing an ancestor later, replay regular events on newly supplied historical material at the right stage. Preserve recorded individual choices and partial adoption sets. A later loan bypasses expired events but follows living rules. Keep unaffected siblings and compatible author edits stable under R39.

## Acceptance examples for implementation planning

* Two unrelated words sound alike. Only one exchanges two sounds. Reopen the result and recover the original, the new form and an unknown cause. Switching the R60 recommendation alone leaves both histories unchanged.
* Three eligible words begin with *s*. One changes to *h*, one allows *s* and *h*, and one retains *s*. Later loss of initial *h* affects only the outputs containing it. The second word still permits *s*.
* Change *tak / taki* to *tak / teki* before removing final *i*. The result is *tak / tek*. Reversing the events yields *tak / tak*. Neither sequence automatically extends a vowel alternation to new nouns.
* In one coordinated change, original /iː/ becomes /ai/ and original /eː/ becomes /iː/. The newly produced /iː/ stays /iː/. Compare two separately ordered events that do feed each other.
* Test both outcomes of *pan* above. Keep the onset in *pa.na* unaffected by word-final loss. Check a later loan, an author protection and a sister branch without the event.

Before implementation, review the boundary between LingvaKit’s pronunciation traces and inherited stage changes. The generator needs to preserve correspondences across stages and validate the resulting descriptions. This proposal establishes no new public API or storage format.
