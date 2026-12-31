# Step 6.2 · Generate ancestral phonotactics

**Boundary scope approved · 31 December 2026.** [R58](requirements.md#approved-scope-from-the-project-owner) and [D94](architecture.md#decision-register) require an extension to LingvaKit before first generation. [R11, R39, R43 and R46–R57](requirements.md#approved-scope-from-the-project-owner) govern guidance, regeneration, ancestry and inventory decisions. [Research and reproducible comparisons](phonotactics-research.md) explain the evidence. Sampling defaults, API design and file format remain proposals. Implementation has not started.

## Expected result

For each starting ancestor, generate an editable description of which sound sequences can form words and how strongly the generator favours them. A language designer should be able to accept an automatic result, preview a few invented words, or make a concrete change such as “keep *pla* but remove *sta* from syllable beginnings.” A later vocabulary generator can then construct legal forms. This step assigns no meanings, creates no dictionary entries and makes no spelling decisions.

**Example review card for a fictional ancestor**

> Syllables can start with a vowel, a single consonant or one of *pl, kl*. They can end in a vowel or *n*. Short open syllables are favoured. Try *a, ka, plan, ki.na, an.ka*. A dot marks a syllable break. *sta* cannot begin this way and *kap* ends in a sound the language does not allow there.
>
> Removing *pl* keeps *p* and *l* available separately. It affects *plan* and leaves *kl* available. Keep, edit or regenerate the affected part.

The example assumes /a i p k l n s t/ and the corresponding single-consonant beginnings. The display uses readable sound labels. No pronunciation recording or final orthography is implied.

## Approved boundary scope

Extend validation and syllabification before the generator relies on these rules. The following examples specify the required behaviour. Dots mark syllable breaks.

- Allow a consonant to close **only the last syllable**. With both empty and filled beginnings permitted, accept *tan* and *ta.na*, reject *tan.a*. The flat sequence *tana* still has a legal division. Test a longer word with the same restriction on an internal syllable.
- Allow different sets in different positions. In a [Midiki control](phonotactics-research.md#restrictions-by-word-position), permit /k/ as an internal ending and /n/ as a final ending. Reject the reverse placements. Test different beginning patterns in first and later syllables independently. Check a single syllable against both applicable edges.
- For two vowel IDs /a/ and /i/, allow a shared nucleus while forbidding *a.i*, then reverse the permissions. A separate diphthong ID remains independent in both cases. Evaluate the actual division even where neither intervening margin contains a consonant.

Require the same results for supplied parses, discovered parses, stored forms and reopened descriptions. Report the offending position and rule. Do not rank an illegal parse as a less likely alternative. Keep a fragment’s unknown word position open if a legal placement exists. Retain existing word-edge checks. General sound changes, stress and tone, productive affix selection and connected speech belong to their respective stages.

## Contract

| Input | Treatment |
| --- | --- |
| Lineage and stage | Use the accepted starting ancestor’s stable identity and historical stage. Its children inherit this result until a later change alters it. Never draw again merely because another target was added. |
| Accepted inventory | Resolve phonemes by local ID. Read actual features, quantity, nasal contrasts and vowel trajectories. Respect existing single units and sequences. Do not invent a missing sound, import a foreign ID, infer identity from spelling or reinterpret an affricate as two consonants to meet a limit. |
| Generation state | Use the master seed, generator and reference versions, effective preferences, previous result, edits and regeneration scope under [D72](architecture.md#decision-register). Supply a stable revision for each requested reroll. |
| Author choices | Default to Automatic. Separate explicit requirements, protected edits and optional preferences. Accept concrete examples with a supplied parse or unambiguous ID sequence. Ask for clarification only when different readings change the requested outcome. |
| Later callers | When available, accept the requested word or root length range, required contrasts, selected root positions, boundaries and preserved forms. Missing grammatical analysis stays unknown. No preliminary vocabulary or fully populated relatives are required. |

Deliver three connected results.

1. **The language description** contains enforceable declarations for syllable parts, their junctions, word and root restrictions, and how to choose among parses. It has no dependency on the questionnaire.
2. **The generation record** retains effective weights and their sources, rule IDs, mapped classes, generator and data versions, seed inputs, manual changes, unresolved dependencies and explanations of choices. Preserve it for regeneration separately from the language’s legal forms. Its storage design belongs to the generation architecture review.
3. **The review report** gives accepted and rejected examples, the rule and exact occurrence behind each rejection, alternative parses, effects on earlier work and any limits in what was checked. Expose all three results to an agent through ordinary model data. Keep client presentation and MCP transport separate.

## Author workflow

Offer a generated sample first. No series of compulsory questions about syllable structure. The author can ask for simpler or more intricate words, prefer vowel endings, supply examples, or open the exact rules. Show the difference between “never”, “rarely” and “often” using comparable invented forms. A prohibition changes validation. A frequency preference changes future draws only.

Offer separate controls for initial groups, syllable centres, endings, combinations at boundaries, longer-range restrictions and relative frequency. Show which position an edit addresses. “No clusters at the start of syllables” can still allow *an.ka*. “No adjacent consonants anywhere in a word” also excludes *an.ka*. Preserve a spelling choice for the writing stage.

When reporting a comparison, identify the property, source and denominator. For example, “Among 177 surveyed languages with 19–25 consonants, 62 allow complex syllables.” Never describe this as the percentage of complex syllables in the generated language. Display the observed share separately from adjusted odds. Offer a more detailed explanation only on request.

## Generation procedure

### 1. Prepare compatible reference patterns

Use a versioned collection of reviewed descriptions. For each pattern record its source and locator, variety, analysis, position, permitted sequence or class, evidence of exclusions, known exceptions, coverage and uncertainty. Keep a generalization over classes distinct from a list of individually observed strings. Track inserted phones, loans and inferred boundaries. Only use an analysis at the level it supports.

Map each reference role to eligible local phonemes by feature and declared role. Reject an empty required class. Resolve overlapping matchers into distinct outcomes for sampling. Preserve source distinctions such as /w/ alone versus all glides. Allow explicit IDs to express gaps in a class. A mapping that changes the analysis becomes an adaptation with a recorded explanation.

Use documented patterns for ordinary generation and allow compatible recombination across parts. Apply Disallow (default), Allow and Require to **comparable structural choices** when exercising the established unseen-pattern control. Compare a complete local pattern within one position and domain, normalized to the same class vocabulary, order within sequences, empty options and exclusions. Compare equivalent descriptions by their permitted expansions over the declared comparison inventory. Keep the comparison version and evidence with the result.

- Disallow draws supported patterns. Combining documented parts from different sources can still yield a new language.
- Allow also admits coherent adaptations absent from the comparable sample. Require needs at least one such verifiable adaptation and names it in the report.
- Missing descriptions, unanalysed boundaries, untranslatable classes and mere gaps in a word list give **unknown**. They never establish novelty. If no comparable sample supports a requested determination, report that limitation. Changing only a frequency, renaming a class or changing the inventory's separate novelty setting cannot satisfy Require.

These are proposed defaults for phonotactics. R50, R51 and R57 continue to govern their own inventories. A manual edit remains visible even when outside automatic preferences.

### 2. Choose a broad structure

Use the [joint table](phonotactics-research.md#what-the-surveys-measure) once, conditional on the accepted consonant count. For 19–25 consonants the initial relative weights are 15, 100 and 62. Outside comparable bands, fall back to the full 61, 274 and 151 counts and label that fallback. Use actual inventory counts after manual edits. A fixed preference selects the requested group if feasible.

| Group | Starting possibilities | What still needs choosing |
| --- | --- | --- |
| Simple | A vowel centre with one required or optional consonant before it, no final consonant. | Which consonants and centres occur, whether adjacent vowels are possible. |
| Moderate | A single closing consonant and/or limited pairs before the centre, typically with a liquid or glide second. | Which pairs occur, how restricted the endings are, and whether both options coexist. |
| Complex | Broader initial pairs, longer beginnings or two or more closing consonants. | Explicit sequences for each part, their position and compatibility. |

Treat this as a guide to selecting a family of patterns. Retain the actual rules as the description. Display a category only where the comparison makes sense. A single diphthong does not create an extra syllable. A consonantal centre does not automatically make a structure complex.

Translate the existing variety preference into a versioned adjustment of **eligible group weights**. For a reproducible starting calibration, use raw shares at survey frequency and raise each positive share to the power 0.9 for modest variation, then normalize. This exponent is a design estimate for evaluation. Preserve zeros from exclusions and never apply the boost a second time for the same association. Do not multiply by another inventory-size prior.

### 3. Choose the three parts together

Within the chosen group, draw a compatible pattern with a known relationship between the parts. Weight distinct reviewed patterns by comparable counts where available. Otherwise start them equally and record that fallback. Deduplicate repeated descriptions of the same evidence. If a choice fails, try another compatible pattern within the group before revisiting an unlocked group choice. Choose the allowed alternatives for each part, then check their combinations. A slot count is a ceiling, never permission to fill every slot freely.

| Part | Rules |
| --- | --- |
| Beginning (onset) | Set empty, single and multi-consonant options explicitly. Limit cluster membership and order. A group can permit /pl/ and /kl/ without licensing /tl/, /lp/ or a repeated /pp/. A sound found in a cluster need not occur alone. |
| Centre (nucleus) | Require at least one occurrence. License single vowel IDs, including selected long, nasal and diphthong phonemes, in their permitted positions. Add sequences of IDs or syllabic consonants only through explicit alternatives. Check each option against inventory identity and surrounding restrictions. |
| Ending (coda) | Choose independently identifiable alternatives compatible with the beginning and centre. Empty only, a small set such as /n ŋ/, a wider set or specific clusters are possible. Never derive them by reversing all beginnings. |

Prefer documented sequences. When adapting clusters, use the common tendency for sounds to become more resonant toward a vowel as one source of ranking. Preserve observed exceptions such as /md/ and /st/ where licensed. Compare the direction and position of the whole cluster. Equal levels and reversals are distinct. A long consonant, a repeated ID on opposite sides of a boundary and a single affricate retain their separate analyses.

For vowel contacts, distinguish the following even if a transcription makes them look alike.

| Candidate | Underlying analysis |
| --- | --- |
| /ai/ as one diphthong | One ID with a trajectory. Standalone /a/ and /i/ are optional under R56. |
| /a/ and /i/ sharing a centre | Two IDs in one nucleus. Both must exist independently in the inventory. |
| /a.i/ (hiatus) | Two nuclei in adjacent syllables. Both intervening margins are empty. |
| /aj/ | One vowel and a consonantal glide in a licensed position. A glide before the next vowel can instead begin its syllable. |

No automatic fusion, splitting, deletion, glide formation or insertion. The same analysis applies to repeated vowels. Keep a two-ID sequence distinct from one long vowel. Pass the selected syllables, quantity and occurrence identities to stress and tone. Decide their weight and timing in the prosody stage.

### 4. Check combinations at their actual boundaries

Use the [existing word checks](../lingvakit/word-phonology.md#validate-and-syllabify) with the planned R58 extension. Declare all three pattern lists. An empty sequence as the sole coda alternative explicitly requires an open syllable. Omitting that list would allow unrestricted endings.

| Requested behaviour | Faithful representation or limit |
| --- | --- |
| Forbid a particular beginning before a vowel or an ending after it | Use a forbidden pair at the onset–nucleus or nucleus–coda junction when it depends only on the two touching occurrences. A multi-ID centre exposes its first and last members on the respective sides. |
| Restrict *an.ka* independently of *a.nka* | Target the last coda occurrence and the next onset’s first occurrence. Either empty side supplies no pair. A period denotes the chosen analysis. |
| Restrict word edges | Scope the junction to a span starting or ending the word. A single syllable can meet both scopes. For two syllables the scope covers the participating pair. Check first, internal, last and single positions explicitly. |
| Forbid two underlying sounds from ever touching | Use a hard word pair with zero intervening occurrences. It applies within and across syllables. It cannot distinguish two IDs in a shared centre from hiatus. It leaves a single diphthong ID untouched. |
| Forbid just one division of an identical vowel pair or require an ending to occur only word-finally | Apply R58 to the parsed boundary or position even when a margin is empty. Preserve each legal division of the same input. |
| Permit only particular combinations of three independently legal parts | Test the full combination. Where independent lists and pair bans overgenerate, choose another supported pattern or report the unsupported request. R58 covers the specified boundary cases only. |

Checks apply inside one phonological word. Keep neighbouring words independent even if ordinary speech later joins them. No rule automatically crosses a phrase boundary or a language boundary.

### 5. Add longer-range restrictions and preferences

Use [word or supplied root pairs](../lingvakit/word-phonology.md#longer-range-restrictions-and-preferences) for evidence about sounds separated by other material. Specify endpoint identities or classes, order, minimum and maximum intervening occurrences, domain and effect. Capture both matching positions. Use a hard ban only for a categorical rule. Each soft match adds its finite cost. Never turn a large finite total into a rejection.

For /bam/, a word comparison of /b/ and /m/ has one intervening segment. The root positions [0, 2] put them next to each other in that supplied root. Use the actual root analysis. A missing analysis leaves root checks pending. An explicit empty list represents a known absence of roots. Do not infer roots by deleting vowels.

A simple incompatibility between two classes of vowels can apply over a declared range with neutral vowels outside both classes. Preserve the actual intervening positions. Effects of blockers, suffix alternatives, different compound domains and morphologically exceptional roots need the relevant analysis and later rules. Do not approximate them by a blanket word ban. Recheck the whole phonological word after affixation, compounding, borrowing or historical change. Keep the root result separate. Return a conflict for the responsible stage to resolve through an explicitly licensed alternative or change.

### 6. Choose analyses and draw examples

Generate legal structures before drawing concrete segments. Use a separate distribution for word shapes within one language. Define a parse’s base weight as the product of its normalized choices for the requested length. Condition the result on complete legal outcomes. Incremental sampling must account for the mass of legal continuations so a dead end never receives probability. The vocabulary stage supplies word length and coverage needs. For review, sample short one-, two- and three-syllable forms where feasible and include a longer witness when a rule requires one. Preview lengths impose no permanent word limit.

1. Keep the profile fixed for all examples. Apply required examples and exclusions as profile checks. Never redraw the rules until a proposed word happens to fit.
2. For each requested length, choose a legal shape for each syllable and concrete occupants conditioned on the remaining choices. As starting weights in the absence of lexical data, use 2 for a single onset, 1 for an empty onset and 1 for the group of clusters. Use 3 for an empty coda, 2 for a singleton and 1 for all clusters. Use equal initial weights for eligible centre IDs or declared centre sequences. Divide each group’s mass among unique eligible outcomes. Normalize after constraints and preferences. These are adjustable engineering estimates, unrelated to WALS percentages.
3. Check all hard restrictions and the complete parse before weighting a candidate. For word generation, group identical ID sequences once. Resolve divisions with the declared `unranked` or `maximalOnset` policy. The latter compares legal divisions with the same nucleus spans. Retain tied analyses and distinct nucleus spans. A hard rule can remove a parse. An authored legal parse survives a competing preference. In a request about a flat sequence, accept if any legal parse exists. An explicit ban on the flat sequence must exclude every parse. An example specifying a division tests just that division.
4. For a sequence with multiple eligible parses, take the highest base weight among the preferred parses to avoid an accidental bonus from ambiguity. Apply a factor of one half per unit of finite penalty, once per rule match. For example, two otherwise equal candidates with costs zero and two have odds of four to one. Use log weights or an equivalent stable method that leaves every finite candidate eligible. Sample a parse among tied best analyses reproducibly and retain the alternatives for inspection. Keep observed word-list frequencies separate from conversational token frequencies and from both kinds of generation weights.
5. Present ordinary examples alongside deliberate boundary cases and rejected near misses. Label invented examples and any resupplied assumptions. Include stress or tone only if already specified. An example witnesses a rule, never the number of times it will occur in speech.

### 7. Validate, edit and replay

Use the following acceptance checks before presenting a profile as ready for downstream work.

- **Feasibility.** Resolve every referenced class and ID. Require at least one complete word and a legal witness for each generated alternative, intended inventory member and requested contrast in its declared domain. For each generated exclusion show a case it rules out with that rule isolated. Identify redundant rules and unreachable options. Preserve restricted or later-only uses explicitly and mark any remaining obligation pending. Never silently delete a sound to make a template fit.
- **Faithful storage.** Validate supplied parses and evaluate nonlocal rules with known roots separately. Compare the proposed restrictions and reopened checks on positive and negative witnesses. Saved forms alone do not prove that the declared language rejects invalid future words. Retain the prior valid version on failure.
- **Capacity.** When a downstream request needs distinct base forms, count distinct underlying sequences up to the requested number, within that request’s declared length range. Several parses of the same sequence do not create extra forms. Report when the demand exceeds the available supply. A deliberate homophony policy belongs to vocabulary generation.
- **Bounded work.** Build candidates incrementally, discard impossible prefixes and reuse equivalent continuation states. Use versioned limits on visited states, returned examples and attempted alternatives. Distinguish proven impossibility, unknown evidence, unsupported expression and a search budget reached. On exhaustion report the checked range and unresolved work. Never interpret a timeout as a linguistic ban or silently fall back to an easier language.
- **Reproducibility.** Derive independent draws from the recorded seed, stable ancestor, stage, component, generator and reference versions, and explicit reroll revision. Sort unordered candidates by stable identity. Retain authored order where it matters. Do not use display names, processing order, platform hash order or time as tie breakers. Keep preview draws independent of future vocabulary.
- **Editing.** Recalculate dependencies before applying a change. Removing /l/ may invalidate /pl/, /kl/, a syllabic /l/, generated examples and descendants. List those effects. Re-solve only unlocked affected choices, retain compatible edits and leave the accepted description intact until review. Never override two inconsistent locks. Explain the smallest concrete conflict found and offer precise alternatives.
- **Handoff.** Later stages receive the accepted profile, parsed examples, root obligations, relevant provenance and any unresolved dependencies. Apply inherited constraints once on shared branches. A change in one daughter keeps its sibling intact. Validate revised forms in the correct historical stage. Preserve evidence of earlier forms. R11 completeness still governs final authoring.

## Acceptance and delivery

| Work | Required evidence before acceptance |
| --- | --- |
| Reference preparation | Curate source records for all three complexity groups with independent examples outside the design set. Include restricted second consonants, a sonority reversal, an onsetless case, restricted endings and a syllabic consonant. Preserve evidence quality. Keep geographically related records together when checking transfer to held-out groups. |
| Structural generation | On the example card, allow *plan* and *an.ka*, reject *sta*, *kap* and reversed *lpa*. Remove /pl/ and keep /kl/. Require a /w/-final initial pair with no /w/ and receive an explicit conflict. Confirm that a documented reversal survives. |
| Centre and boundary checks | Exercise all four /ai/ analyses in compatible fixtures, then remove independent /a/ while retaining the diphthong ID. Distinguish /as.ta/ from /a.sta/ by banning only the first juncture. Test empty margins, both edges in a monosyllable and a medial control. Reject unrepresentable profiles. Accept *tan* and *ta.na* but reject *tan.a*, and license a shared /a i/ centre while rejecting hiatus. Verify both validation and parse discovery after reload. |
| Domain and frequency checks | Compare word and root gaps on /bam/. A root penalty keeps the form available. A hard root ban rejects it with the supplied analysis. Missing roots stay unresolved. Add a suffix and verify that word checks see it while the supplied root remains unchanged. Test a neutral vowel, a blocker requiring more information and two distinct words. |
| Seed and sampling checks | Exhaustively enumerate small test inventories as an independent oracle for legality, parse ties, weights and capacity. Across fixed seed sets compare sampled shares with the specified distributions using predeclared tolerances. Repeat with duplicate matchers and reordered maps. Detect unreachable patterns, accidental bonuses for larger classes and any zero probability for a merely penalized form. |
| Lifecycle and failure checks | Replay a saved plan with reordered targets. Reroll only one ending pattern. Edit a shared ancestor and preview affected branches. Protect an incompatible manual example. Test a one-form supply with two requested distinct forms, a deliberately tiny search budget, unsupported controls and an interrupted save. Confirm stable IDs and an unchanged last valid result. |

An independent linguistic review must check unseen examples, plausible distributions and whether the explanations match what authors actually receive. A separate public Swift client must reproduce the selected and rejected cases, including save and reopen. Benchmark broad inventories, long ambiguous strings and incompatible locks. Report distributions and resource limits before release. These are planned checks. The research replay covers only the descriptive tables.
