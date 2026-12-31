# Step 7.3 · Frequency and magnitude of historical changes

**31 December 2026.** [R68, R69 and R71–R72](requirements.md#approved-scope-from-the-project-owner) and [D107–D109](architecture.md#decision-register) approve independent controls, the provisional Automatic magnitude probabilities and evolution without duration or divergence scores. The frequency presets, domain shares and sampling procedure remain proposals. See the [evidence and sensitivity checks](evolution-research.md).

## Author controls

**Frequency** sets how often a branch gets opportunities for change. **Magnitude** sets how broad each proposed innovation tends to be. A branch can undergo many small changes or very few changes including a major one. Neither setting guarantees a result.

| Frequency | Trial mean opportunities for one branch at 1,000 active lexemes, all areas combined |
| --- | ---: |
| Minimal | 5 |
| Moderate | 15 |
| Substantial | 40 |
| Extensive | 100 |

Offer the branch setting first, with overrides for sound change, vocabulary, morphology, syntax and borrowing. Show the difference through examples. For instance, leave the grammar relatively stable while allowing many new words. Dates may be added later. No date, elapsed interval, number of intermediate stages or desired resemblance determines these counts.

| Scope of one proposed change | Example | Approved provisional probability in Automatic |
| --- | --- | ---: |
| Local | One sense gains a new expression, or one inherited word adopts a regular plural. | 70.9% |
| One pattern | One class acquires a productive plural ending, or one sound changes in a specific environment. | 24% |
| Several linked patterns | A merger affects several declensions or a coordinated set of sounds. | 5% |
| System-wide | A general rule reorganizes an entire subsystem, such as a new default applied across all productive noun classes. | 0.1% |

These probabilities apply to individual proposals before eligibility checks. The mix of accepted events will depend on the language and author constraints. A local change is minor, one pattern is moderate, several linked patterns are major and a system-wide change is transformative. For manual magnitude, allow authors to favour narrower or broader proposals while leaving frequency fixed. Keep an individual authored change separate from these preferences. A request to remove a particular case belongs in the editable history.

## Draw and apply changes

1. **Identify the history being generated.** Work along an actual lineage from an established stage to a split or target. Generate shared history once. An extra grouping in the taxonomy, a new label, a dated checkpoint or a newly selected sibling adds no draw to an existing stretch of history. If a change depends on missing ancestral evidence, establish the needed material under R43 or leave that proposal pending.
2. **Draw independent counts.** At a trial reference size of 1,000 active lexemes start with equal shares across five areas. Moderate gives each area a mean of three opportunities. Scale vocabulary by [active lexeme count under R76](vocabulary-change-generation.md#approved-direction). At 2,000 active lexemes the trial vocabulary mean is six while the other four remain at three. Draw each count with a separate Poisson draw and seed under D72. Use one [borrowing schedule per receiving branch](contact-generation.md#effect-of-additional-contacts) under R77. A blocked borrowing opportunity stays unused. There is no redistribution across areas.
3. **Order opportunities.** Give each a stable identity within its area and an independent ordering key. Respect required historical dependencies and the relative order of authored events. Preserve the keys of unaffected opportunities on regeneration. The same change can become possible or impossible as earlier events affect its prerequisites.
4. **Choose scope and process.** Draw a scope using a separate seed. List the candidate processes applicable in this area and scope, giving each process one place regardless of how many dictionary entries it could affect. Weight comparable processes by reviewed evidence, then select an eligible class, environment, construction, meaning or contact. For an undocumented preference, start with neutral weights among reviewed alternatives. If no eligible change exists, leave the opportunity unused. No repeated draws until a result fits.
5. **Apply the change to its full stated scope.** A regular sound change applies wherever its conditions hold, including across many words. Recompute required effects on pronunciation, forms and affected constructions. Respect recorded exceptions. If a protected form conflicts, preserve it and expose the conflict instead of inventing an exception. Separate later optional innovations from necessary effects.
6. **Keep the history.** Show the process, stage, scope, examples, any restrictions that survived and the cause when known. An [individual sound change](sound-change-generation.md) may have an unknown cause. Preserve source evidence, author edits and the versions of the settings and draws. Stop after the scheduled opportunities. Adding a compatible date later never reruns an event.

## What counts as one change?

* **Sound and grammar.** In *tak / taki → tak / teki → tak / tek*, raising the vowel before *i* and losing final vowels are two successive changes. The resulting contrast needs no third draw. Extending the vowel alternation to new nouns would be another innovation.
* **Case loss.** Endings may first merge in one class, then in more classes. Later changes can leave a few productive pronoun contrasts or fixed forms of address. Preserve each supported intermediate state. A systemic outcome can emerge without drawing a system-wide proposal. A change of word order requires its own conditions.
* **Borrowing.** Taking a name and adapting it to existing pronunciation rules is one adoption. Creating a productive pattern from borrowed words is a separate development. Use only a donor form available through contact under R44. Preserve introduction, coexistence and replacement as different effects.
* **Syntax.** If one question construction admits a new order, keep the others unchanged. A change extending that order to independent statements needs separate evidence. Preserve alternatives and known restrictions.

## Before selecting production defaults

Replay identical seeds with changed magnitude alone, then frequency in one area alone. Check scheduled counts, rejected proposals, accepted changes, linked consequences and conflicts separately. The number of eligible proposals may change when the grammar changes. Keep unrelated schedules stable. Exercise both a small and a large vocabulary, isolated and connected varieties, a quiet branch, a branch with many local changes and a branch with one consequential innovation. Check that later ancestral completion replays the right changes while subsequent loans avoid expired ones.

Review the histories with linguists for plausible ordering, excessive repetition, inappropriate combinations and missing developments. Test whether authors can distinguish the presets by inspecting representative histories. Use that evidence to propose any revisions to the approved weights and to calibrate domain shares. The [research replay](evolution-research.md#reproduction) verifies the datasets and proposed draw arithmetic only. Package implementation and final calibration remain open.
