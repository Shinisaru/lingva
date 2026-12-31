# Step 6.3 · Generate ancestral stress and tone

**Scope approved · 31 December 2026.** [Research and sample counts](stress-tone-research.md) · [Approved scope](requirements.md#approved-scope-from-the-project-owner) · [Word phonology](../lingvakit/word-phonology.md#weight-stress-and-lexical-tone) · [Phrase phonology](../lingvakit/phrase-phonology.md#work-with-lexical-and-derived-tones)

Generate a reusable system for a starting ancestor using the inventory and the [legal syllable divisions](phonotactics-generation.md#approved-boundary-scope). Later, use it when assigning sounds to roots, words and affixes. A target inherits its ancestor’s decisions until a historical change affects them. This document proposes generation behaviour. It makes no package or storage changes.

## Approved scope

Under [R59](requirements.md#approved-scope-from-the-project-owner), the first generator covers word stress and lexical tone, including their coexistence. Automatic generation of word-level pitch accent is a [nice-to-have](phonology-follow-up-roadmap.md#postponed-tasks). Preserve existing authored analyses. The generation procedure below remains a proposal.

## Author experience

Offer Automatic first. Show the result with short invented examples. For example, “The second-to-last syllable stands out. Adding a syllable moves the emphasis from **ma** in **ma**-la to **la** in ma-**la**-ka. A high or low pitch can independently distinguish words.” Show pitch with plain labels alongside any accents. Explain that these marks are a pronunciation guide. The writing stage will decide how to spell the words.

Let the author keep the result, ask for preferences such as predictable stress or no tones, edit a pattern or protect individual words. Optional detail covers direction, eligible syllables, rhythmic emphasis, contrasting tones, permitted sequences and their distribution. A concrete example can express a preference. Present an explanation when two different rules produce the same example.

## Generation contract

1. **Resolve inputs.** Use the accepted inventory, legal parses, length distinctions, any explicit timing analysis, stage and variety IDs, protected edits and D72 seed inputs. Use representative test forms before vocabulary exists. Preserve all analyses when stress or tone would depend on unresolved syllabification. Report exactly which choice matters.
2. **Choose the system once.** Permit stress alone, tone alone, both or neither. Use separate reproducible draws so editing one leaves a compatible choice on the other dimension intact. Check joint restrictions from a documented template. Avoid inferring one dimension from the other. When a feature is inherited, use its existing settings.
3. **Choose compatible patterns.** Use the [survey comparisons](stress-tone-research.md#which-numbers-can-guide-selection) for broad distributions. Condition tone on syllable complexity when comparable and fall back to the full 13A counts otherwise. For stress presence, use reviewed profiles with explicit evidence for presence or absence. Until a representative sample exists, use a separately versioned design weight and report its provisional status. Never classify missing evidence as absence. For stress-bearing systems use 282 to 220 as the initial fixed versus other ratio. Within fixed patterns use the six observed counts. Within other patterns draw from reviewed compatible analyses of weight and lexical placement. Use distinct profiles equally where counts are unavailable and label that fallback.
4. **Apply controls.** Use the [Step 6.2 selection procedure](phonotactics-generation.md#1-prepare-compatible-reference-patterns) for documented patterns, adaptations and deliberate novelty. Compare like units, including the stress rule and fallback together or the tone inventory and its distribution together. Recombining stress with tone alone does not establish novelty. Apply variation to the relevant choice once. Record eligibility, original counts, adjusted probabilities, uncertainty, source and seed. Never adjust observations to match a requested outcome.
5. **Validate and preview.** Require legal witnesses for contrasts and for conditions that can change the outcome. Generate a default automatically when feasible. For an incompatible lock, return the affected words, precise missing condition and a choice of compatible edits. Preserve the accepted profile. Do not add vowel length or change syllable structure to rescue a stress rule.
6. **Apply to words.** Reuse the selected system. Resolve a regular pattern on the whole phonological word. Draw an unpredictable lexical property once for each eligible stable lexical identity, retaining it through reuse and reload. Use separately supplied morphological boundaries and word hosts. Keep underlying choices distinct from their contextual pronunciation.

## Stress

| Author choice | Generation and checks |
| --- | --- |
| None | Record a definite absence of word stress in the generation plan and mark the resulting syllables unstressed. Phrase-level emphasis remains available. |
| Fixed | Select a syllable from either edge. On shorter words clamp the offset to the furthest available syllable under the toolkit rule. Reapply on an expanded word when the rule still governs the full word. |
| Weight-sensitive | Select an edge, search window, definition of a heavy syllable and fallback together. Use long vowels, eligible ending consonants or either. Find the first heavy syllable in the chosen direction. Use the specified fallback if none qualifies. |
| Lexical | Select and store the stressed occurrence for each word. Permit two entries with the same segments to differ only in stress. Preserve any supplied pattern. A regular system may additionally have explicit lexical exceptions. |

Automatic selects among feasible choices. For a weight contrast, compare legal words of the same length where a specified difference moves stress. Reject ineffective rules even if they mention valid phoneme IDs. Never infer weight from a diphthong’s trajectory alone. Unspecified length is unresolved if it changes the choice. Keep stress weight separate from a mora, a timing unit that can carry tone.

Use the toolkit’s regular assignment only if a primary rule exists. A stressless profile and a purely lexical profile both omit a regular rule, so retain their distinct meanings in the generation plan. Validate one primary per completed stressed word in this scope. Preserve protected lexical stress. Report multiple primaries or an incompatible explicit mark. For regular reassignment clear obsolete derived marks only. The supported optional secondary rhythm places weaker stresses every other syllable before the primary. Keep unsupported patterns available for later work, without approximating them silently.

## Tone

| Author choice | Generation and checks |
| --- | --- |
| None | Record no lexical contrast. Leave room for phrase intonation. A missing annotation in imported material remains unknown. |
| Two-way | Select a documented contrast such as high and low. A high category versus explicit absence requires its own supporting analysis. |
| More complex | Select a documented set with more contrasts, such as three levels or a combination of levels and pitch movements. Keep levels, contours and ordered links distinct. |

Choose the contrast set, what carries it and the permitted sequences as a compatible unit. For a syllable-based system, target syllable occurrences. For a mora-based system, derive actual timing units from the saved analysis. A two-mora vowel can support two links without becoming two syllables. A single contour category requires its own label. Avoid assigning two conflicting tiers to the same material.

Choose among legal tone patterns by documented lexical frequencies where available. Otherwise give distinct compatible patterns equal starting weight and mark the estimate. Store each underlying pattern once and show which positions contrast. Explicit tonelessness, an unassigned floating tone and missing information have different meanings. Validate every tone ID and target locally. Do not turn assumptions about pitch height into a phonetic synthesizer.

## Integration, edits and acceptance

- **Context.** Keep lexical tones, later grammatical tone instructions, contextual changes and sentence intonation separately traceable. Apply existing declared changes in the correct group and order. A break can block a change. Missing following material can leave the result open. Decide productive grammatical triggers with the morphology and syntax stages, when the relevant distinctions and hosts exist.
- **Evolution.** Preserve parent patterns and map old occurrences to changed forms. When a vowel disappears, a syllable splits or timing changes, retain the origin of each lexical mark. Reapply regular rules on valid new parses. Require an explicit transfer, loss or reassignment if the mark no longer has a unique target. Never move a lexical mark merely by reusing its former numeric index.
- **Editing.** Recompute the affected branch and list any newly indistinguishable words. Removing tone may collapse a pair of words. Keep both meanings and show the collision. Preserve unrelated words, sibling branches and compatible locks. Never assign new meanings to preview examples.
- **Evidence.** Save and reopen the language and generation record. Verify derived regular results, lexical overrides, no-stress versus unknown, no tone versus unknown and independent seeded replay. Use an external Swift client and separately selected linguistic holdouts. Test frequencies against the configured distributions with a fixed seed set. Report sensitivity to sample and weight choices. These checks are proposed.

| Acceptance fixture | Expected result |
| --- | --- |
| Penultimate stress on one, two and three syllables | **ma**, **ma**-la, ma-**la**-ka. A protected first-syllable exception remains first. |
| A heavy first syllable wins, otherwise the second | ma-**la**-ka, **maa**-la-ka and **man**-la-ka with the appropriate length and ending controls. Remove all qualifying weight contrasts and flag the now ineffective rule. |
| Same segments, two stress positions and two tones | A controlled system allowing both can distinguish all four combinations. The stressless version has no primary mark. Changing intonation leaves lexical identity intact. |
| Syllable tone and mora tones in separate readings | A long nucleus can carry a single category or two ordered timing-unit targets. Reject a missing timing unit and incompatible overlapping assignments. |
| Two third tones in a supplied Mandarin-style context | Preserve both lexical tones while the first changes in a licensed group. A break blocks the change. Inspect uncertain following context separately. |
| Historical loss of the stressed vowel | Report a lost or ambiguous anchor on the changed branch, keep the parent and sibling unchanged and preserve the original trace. |
