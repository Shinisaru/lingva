# Step 6.4 · Generate pronunciation rules

**Pronunciation preference approved · 31 December 2026.** [Research and evidence](pronunciation-research.md) · [Requirements](requirements.md#approved-scope-from-the-project-owner) · [Decisions D2, D8–D12 and D14–D21](architecture.md#decision-register)

For each required starting ancestor, generate reusable rules describing how an underlying sound is pronounced in context. Keep the inventory, word identity, pronunciation and eventual spelling separately inspectable. Use the existing categorical phone model under R31. The outputs are transcriptions, accepted alternatives and explanations. Audio synthesis and acoustic timing are outside this step.

## Approved scope

Under [R60](requirements.md#approved-scope-from-the-project-owner), show one stable recommended reading and retain the other accepted pronunciations. For example, an invented word *tap* can end with an audible release of the lips [p] or with the lips closing without an audible burst [p̚]. Both can belong to a single variety. Authors can change the recommendation without changing the underlying word or creating a new dialect. Preserve existing authored variants under R17. The procedure below remains a proposal.

## What the author sees

Start automatically. Use invented examples licensed by the actual language. Keep the summary short and allow inspection of the triggering sounds and rule. For example, “At the beginning of a stressed syllable, *p* has a puff of air, as in *pa*. After *s* in *spa* the puff disappears. Both use the same *p*.” Use a different example if *sp* is illegal. Use the actual contrast when a variety instead distinguishes /p/ and /pʰ/.

Allow authors to keep, remove, adjust or regenerate a rule or protect an example. Show the difference between changing one word’s exceptional pronunciation, changing every occurrence in a context and changing the underlying sound inventory. Offer the latter as an edit to Step 6.1 with an impact preview. No author has to supply phonetic feature tables.

## Inputs and outputs

- **Inputs.** Use the accepted local inventory and phoneme features, [legal syllables and word boundaries](phonotactics-generation.md), [stress, quantity and tone](stress-tone-generation.md), known forms and readings, source version, stable lineage and stage IDs, D72 seed inputs, author preferences and protected edits. Separate known absence from missing information.
- **Language.** Produce complete pronunciation mappings, compatible rule declarations, explicit sequence correspondence where needed and the applicable exceptions and phrase rules when their inputs exist. Keep language-specific examples separate from generic mechanisms. Reuse the public [word](../lingvakit/word-phonology.md) and [phrase](../lingvakit/phrase-phonology.md) models.
- **Generation record.** Retain stable rule identities, source and locator, scope, trigger, affected classes, chosen outputs, dependencies, supported alternatives, reasons for rejection, edits and any display preferences. Keep selection metadata outside the Swift model’s unordered variant sets. A consumer loading just the language sees all licensed variants. A recommended reading travels with the generation record.
- **Review report.** Show before and after examples, an unaffected control, the relevant word or phrase boundary, any loss of a contrast in context and the exact missing data behind unresolved examples. Mark later checks awaiting vocabulary or grammatical readings. R11 completeness applies at finalization.

## Procedure

### 1. Establish a baseline

Resolve every local ID to its features and a reviewed, valid phone transcription. Preserve independent length, aspiration, vowel movement, nasality and other specified contrasts. Never infer a transcription from an ID or a spelling. A new surface phone can appear without acquiring a new phoneme ID. Keep any contextual phone mapping already supplied by the author.

For an invariant target, use an unconditional phone rule. For a target with conditional phone rules, supply a fallback only for remaining contexts. An unconditional output alongside a competing conditional output would create a conflict. For a feature-changing target, verify that each reachable final feature combination can be transcribed, with explicit overrides where necessary. Report missing transcriptions precisely. Never substitute the nearest familiar character silently.

### 2. Choose compatible rule families

Use reviewed examples which state the actual target, conditioning environment, result, domain, analysis and uncertainty. Record optionality and restrictions on register or speech rate separately. The [coverage audit](pronunciation-research.md#how-much-information-do-inventories-supply) shows why an inventory listing alone cannot license a rule.

1. Propose a coherent set of related changes for eligible classes. Consider stop aspiration, changes in vowel quality under stress, nasalization, assimilation to a neighbouring consonant, weakening, strengthening and word-edge changes. A language may leave individual classes invariant. Avoid one independent coin toss per phoneme.
2. Filter against inventory features, legal positions, stress rules and available operations. Require legal examples for conditions that matter. A language with no word stress cannot acquire reduction of every vowel simply because its syllables are marked unstressed. Missing stress that affects a result stays unresolved. Lexical tone alone supplies no stress condition.
3. Draw among compatible reviewed sets using comparable conditional evidence where available. Otherwise start distinct compatible sets with equal weight, including a baseline without an added change where appropriate. Record this as a provisional design choice. Count an observation only once. Never use survey totals as rates per sound or per word. Keep the amount of variation in systems separate from optionality in a given pronunciation.
4. Apply the established novelty controls to comparable rule patterns when requested. Match target class, trigger, domain and outcome together. Renaming a phoneme, combining two known rules or missing documentation cannot alone establish a novel rule. An unsupported request remains visible. Do not invent a new operation to satisfy it.
5. Apply D72 to selection by ancestor, historical stage, rule family and reroll revision. Sort unordered candidates by stable identity. Draw previews independently of language decisions. A fixed language and complete reading must reproduce the same licensed outputs.

### 3. Preserve contrasts and control interactions

For each change, produce a legal case where the rule applies and one where the trigger is absent. Prefer pairs that differ only in the relevant condition. If two underlying sounds coincide in one environment, demonstrate an independent legal environment where the contrast survives. For example, allow final /d/ and /t/ to sound alike if they still differ before a vowel. Preserve both IDs and show any words that become indistinguishable. A blanket merger belongs to an explicit inventory revision or a later historical change.

Test the combined rules after each selection. Include stress, boundaries, adjacent sounds, relevant class membership and previously accepted exceptions. More than one rule can remove the last context that preserves a contrast. Recheck the whole affected set. When a candidate fails, try another compatible unlocked choice. If protected requirements conflict, name them and keep the last valid result. Distinguish an exhausted search budget from a demonstrated impossibility.

| Mechanism | Required behaviour |
| --- | --- |
| [Local phone rules](../lingvakit/word-phonology.md#contextual-phones) | Check the target position, its syllable stress and immediate neighbours in the declared domain. Class outputs must cover their members. Applicable ordinary rules have equal priority. An explicit variant set licenses alternatives. Conflicting declarations do not. |
| [Feature changes](../lingvakit/word-phonology.md#feature-changes-and-ordered-stages) | Use the supported changes to nasal quality, quantity or primary consonant places. Select a donor and honour blockers. Use a single read snapshot within each stage. Explicitly identify whether the next stage reads underlying or previous features. A fixed phone substitution does not rewrite a donor’s features. |
| Combined conditions | A target cannot simultaneously have a surface feature profile and ordinary, class, fallback or variant phone outputs. Use a faithful supported representation, choose a compatible rule set or return a conflict. Do not assume that reducing a vowel and nasalizing it will compose. |
| [Sequence edits](../lingvakit/word-phonology.md#sequence-changes-and-alignment) | Match nonoverlapping spans of the underlying word once. Preserve origins and the fate of stress and tone for insertion, deletion, replacement, copying or movement. Reject an overlap or invalid surviving syllable. No implicit rewriting loop. |
| Grammatical conditioning | Use actual morpheme identity, membership and host evidence from the selected reading. A similar-sounding string never licenses a grammatical mutation by itself. If [detailed projection](../lingvakit/whole-form-coverage.md) fails on a whole-form position, identify the missing segmentation and leave the dependent check pending. |
| [Phrase operations](../lingvakit/phrase-phonology.md#change-phones-across-a-juncture) | Use the resolved word outputs and supplied boundaries. Apply phone and tone processes in their declared groups and perform structural edits on the appropriate shared snapshot. Trace a transferred, inserted or lost segment and any displaced stress or tone. Honour lexical blockers and hard breaks. |

### 4. Distinguish alternatives from incomplete evidence

For a known context, report a single result or an explicitly licensed set. Reject genuine rule conflicts during generation. If a necessary stress, following word or group boundary is unknown, explain what would settle it. An unmapped sound is a coverage gap. Never use a default reading to conceal any of these problems.

Record the recommended member of each generated alternative set by rule and applicable context. Respect an explicit author choice first. Otherwise use a supported preference or a stable seeded editorial choice and identify its basis. Apply it only when the complete result is licensed. For a whole word or phrase, validate the selections jointly against the same reading. Do not independently combine alternatives across linked positions. If joint eligibility cannot be established, leave the recommendation open and report the dependency. Revalidate it after edits. Variant order, a rule conflict or a later lookup must never choose the recommendation.

### 5. Generate only what the current stage can support

| Available information | Work to do |
| --- | --- |
| Starting ancestor, before vocabulary | Generate the reusable word rules and demonstrate them on legal synthetic forms. Give each rule an ID and preserve its input assumptions. |
| Roots, affixes and spoken forms | Repeat the checks on generated words and paradigms. Retain the lexical identity of each item. Permit explicit exceptions keyed to a stored form, position and expected phoneme. Recheck the position when the form changes. |
| Grammatical readings and phrases | Generate compatible grammar-conditioned and connected-speech processes when their triggers and hosts exist. Test a complete isolated reading, a linked phrase, a blocked boundary and a missing-context case. Keep obligations visible until the prerequisite is available. |
| Inheritance and contact | Reuse the parent rules up to a split. Revalidate changes against each daughter’s current inventory and legal contexts. A borrowed word can undergo recipient pronunciation rules. Copying a donor rule requires a separate licensed historical event. |

A contextual pronunciation can become a source for Step 7. For example, a vowel may sound nasal before /n/. Losing /n/ and making nasality distinguish words requires an explicit historical event and inventory review. Merely pronouncing, saving or reopening the word cannot cause that change.

## Acceptance checks

All slash-delimited inputs below are controlled fictional examples. Square brackets show pronunciations. Require legal input parses and a declared stress pattern appropriate to each test. Keep source examples and independent holdouts separate.

| Test | Expected observation |
| --- | --- |
| Stress and position | Under an onset-initial stressed aspiration rule, /pa/ gives [pʰa] and /spa/ gives [spa]. Unstressed /pa/ keeps [p]. A second inventory with contrastive /p/ and /pʰ/ must retain a distinguishing context. |
| Syllable domain | With nasalization before a nasal in the same syllable, /an.ta/ gives [ãn.ta] and /a.na/ gives [a.na]. Keep both /n/ occurrences and the oral inventory. |
| Vowel reduction | /o/ gives [ə] only when explicitly unstressed in a stress-bearing system. Preserve [o] under primary and secondary stress. Unknown stress stays open if it changes the output. Repeat with no stress system and do not install the rule automatically. |
| Local merger | /ad/ and /at/ end in [t], while /a.da/ and /a.ta/ still differ. Add a competing rule that removes the remaining distinction in the fixture and catch it. |
| Competing changes | Test overlapping class and individual rules, a contradictory feature write, a blocked donor, a previous-stage dependency and an unsupported transcription. No selection by declaration order. |
| Optional release | A licensed final [p] or [p̚] differs from two incompatible rules in the same context. Reorder declarations, repeat the query and reopen. Preserve the recommendation and both outcomes. Remove the selected outcome and detect a stale preference. |
| Downstream dependencies | Replay the existing Welsh mutation and French liaison controls with identities supplied, then vary a morpheme or lexical blocker while holding the relevant sounds constant. Recheck tone and segment provenance after a structural edit. |
| Reproducibility and scope | Compare two related targets generated together and separately. Change one daughter’s rule, reroll another family, reload the description and revisit protected examples. The unrelated results and accepted parent remain stable. |

Use a public Swift client to compare generation previews with actual LingvaKit results before and after saving. Run existing author diagnostics and independently enumerate small legal contexts to expose dead rules and unintended interactions. For larger profiles report search bounds, unsupported cases and untested combinations. Review the apparent frequency of changes on a held-out sample of generated words. Keep rule prevalence, examples and conversational rates distinct. These are future implementation checks.
