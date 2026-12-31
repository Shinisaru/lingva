# Choosing an ancestor’s sounds

## What the author needs to know

**Recommendation.** Generate groups of sounds that tend to occur together. Allow exceptions. The author can leave every technical choice to the engine and decide how often the world should feature unusual patterns.

For instance, imagine an ancestor with the sounds *p, t, k, b* and *d*. Should it have *g* too? The survey suggests yes in about nine cases out of ten. Both outcomes occur in real languages. Where each sound can appear in a word is a later decision.

The [approved direction](requirements.md#approved-scope-from-the-project-owner) is adjustable variation with a modest increase in less common patterns by default. This note proposes a way to implement it. Exact weights, author prompts and the selection algorithm are open.

## A guided choice

**How often would you like unusual sound patterns to appear across your world?**

| Choice | What changes | Tradeoff |
| --- | --- | --- |
| Close to the survey | Aim for the mix of patterns in the reference sample. | Some distinctive combinations may seldom appear in a small world. |
| ⭐ A little more variety | Keep common patterns common and give less frequent ones a modest boost. | The resulting proportions will differ from the survey. |
| More adventurous | Give less common patterns a larger boost. | More ancestors may sound unusual, so a distinctive trait may stand out less. |

**Choose for me** uses the starred choice. The setting affects how often patterns appear across generated ancestors. It cannot guarantee that a particular ancestor will sound unusual to a particular listener. A group name such as *Elves* supplies no sound preferences. Descendants inherit and change the selected patterns.

**Optional follow-up.** “Should vowel length change the meaning of a word? Imagine *ma* means ‘river’ and *maa* means ‘moon’. Try saying the second one with a longer vowel.”

- **Automatic** lets the engine choose a weighted pattern and show the result.
- **None** means that duration alone cannot distinguish words. Pronunciations can still vary in length.
- **Partial** gives some vowels a contrasting long counterpart. The author can change which ones.
- **Complete** gives every basic vowel a contrasting long counterpart.

The example uses invented meanings and temporary pronunciation cues. It creates no vocabulary or spelling. Let the author compare previews, ask for a simpler explanation, accept, revise or regenerate. If an edit affects established descendants, explain which ones and show the consequences before applying it.

### Editing a consonant inventory

Show the current count alongside the ranges in [WALS 1A](https://wals.info/chapter/1). These frequencies describe the survey of 563 languages. The author's variety setting leaves them unchanged.

| Consonants | Languages in the survey | Observed share |
| --- | ---: | ---: |
| 6–14 | 89 | 15.8% |
| 15–18 | 122 | 21.7% |
| 19–25 | 201 | 35.7% |
| 26–33 | 94 | 16.7% |
| 34 or more | 57 | 10.1% |

**Example preview.** Your ancestor already has *p, t, k, b* and *d*. Adding *g* brings the total from 18 to 19. If both syllables are allowed, *ka* and *ga* can now be different words.

| Choice | Comparable pattern | Languages with this pattern among the 289 that have the other five sounds |
| --- | --- | ---: |
| Keep *g* out | [Thai](https://wals.info/valuesets/5A-tha) has *k* without a matching *g*. | 34 (11.8%) |
| Add *g* | [English](https://wals.info/valuesets/5A-eng) has the three pairs *p/b*, *t/d* and *k/g*. | 255 (88.2%) |

This comparison covers six consonants. [WALS 5A](https://wals.info/chapter/5) describes whether these sounds occur in each inventory. It cannot tell us how often languages gain or lose *g* or how similar two languages sound overall.

**Proposed checks.** Removing *g* reverses the preview. If *p* is also removed, withdraw the 289-language comparison because its premise no longer holds. When a matching sample is unavailable, explain the change without guessing a frequency. If an edit affects existing words or rules, identify them before applying the edit.

## What the evidence supports

Two linguists examined consonants and vowels separately, then challenged each other’s conclusions. They agreed that a larger consonant inventory need not mean fewer vowels, and that increasing every unusual sound independently could pile several rare patterns into one language. The following counts were checked against downloadable data. They describe samples of documented languages. They do not measure ancestral languages directly.

### How many sounds?

| Measure | Survey counts | Use |
| --- | --- | --- |
| [Consonants, WALS 1A](https://wals.info/chapter/1) | 6–14 in 89, 15–18 in 122, 19–25 in 201, 26–33 in 94, 34 or more in 57 of 563 | Start with a broad size range. Avoid a fixed target of 22. |
| [Vowel qualities, WALS 2A](https://wals.info/chapter/2) | 2–4 in 93, 5–6 in 287, 7–14 in 184 of 564 | Count basic vowel sounds separately from distinctions such as long and short versions. |
| [Nasal vowels, WALS 10A](https://wals.info/chapter/10) | 64 of 244 distinguish words by nasal vowels | A partial set is possible. Lakhota has five oral vowels and three nasal ones. |

[WALS 2, section 4](https://wals.info/chapter/2) reports a correlation of −0.004 between consonant count and vowel quality count in 559 languages. There is no useful linear tradeoff here. The current downloadable tables have 560 matched records with **size bands**. Those bands cannot reproduce the original exact-count correlation. Use each comparison’s own denominator. Treat the observed ranges as guidance, with no universal minimum or maximum inferred from a survey.

### Vowel length in a five-quality sample

As a separate check for the length discussion, group vowel rows from the pinned [PHOIBLE 2.0 data](https://github.com/phoible/dev/releases/tag/v2.0) by inventory ID, excluding uncoded inventories and explicitly marginal rows. Keep only inventories containing all five exact labels /a e i o u/ and no other vowel labels except their long counterparts /aː eː iː oː uː/. This yields 276 inventory records.

| Long counterparts listed | Records | Share |
| --- | ---: | ---: |
| None | 157 | 56.9% |
| Some | 11 | 4.0% |
| All five | 108 | 39.1% |

Three of the eleven partial records list /aː iː uː/. The comparison illustrates possible choices for this particular set. Transcription conventions and multiple records per language affect the counts. They are neither global estimates nor calibrated generation weights. Predictable stretching in speech alone does not establish a contrast.

### Which sounds belong together?

These comparisons ask how often one pattern appears **with** and **without** another. The sound pairs illustrate classes, so the first row does not predict the individual sound *z* from *b*.

| Pattern being checked | With the related pattern | Without it |
| --- | --- | --- |
| A contrast like *s/z*, given one like *p/b* ([WALS 4A](https://wals.info/chapter/4)) | 158/347, **45.5%** | 38/220, **17.3%** |
| A rounded vowel like German *ö*, given one like *ü* ([WALS 11A](https://wals.info/chapter/11)) | 23/31, **74.2%** | 6/531, **1.1%** |

Giving each WALS genus (a group of related languages) equal total weight within each survey changes the first comparison to **40.8% vs 15.7%** across 356 genera and the second to **66.3% vs 0.9%** across 352. Both associations remain. Geographic clustering, contact and small samples still matter. In particular, only 31 observations support the first percentage in the rounded-vowel comparison.

**Exceptions are informative.** Among 567 entries in [WALS 5A](https://wals.info/chapter/5), 255 have all six of *p t k b d g*, 34 lack only *g* among the six, 33 lack only *p*, three lack both and 242 follow other patterns. Conditional on the other five sounds being present, 34/289 (11.8%) lack *g*. Using 34/567 for this decision would roughly halve that rate. These counts say nothing about other consonants in those languages.

**Check for overlap.** The joint table below joins [WALS 1A](https://wals.info/chapter/1) to [4A](https://wals.info/chapter/4) and [12A](https://wals.info/chapter/12) separately on language ID. Both contrasts means a distinction like *p/b* and one like *s/z*. Syllable complexity describes permitted combinations of sounds.

| Consonant count | Both contrasts | Complex syllables |
| --- | --- | --- |
| 6–14 | 2/89 | 11/76 |
| 15–18 | 16/122 | 18/101 |
| 19–25 | 71/201 | 62/177 |
| 26–33 | 39/94 | 33/77 |
| 34+ | 29/57 | 25/51 |

Larger inventories have more room for contrasting pairs. Use the joint distribution to avoid rewarding the same pattern twice. Some small inventories allow complex syllables. Keep the actual rules about where sounds appear for the syllable design step.

### Independent check using individual sounds

[PHOIBLE 2.0](https://phoible.org/) records 3,020 inventories from multiple sources. We tested exact phoneme labels, excluding two inventories without a Glottocode and ignoring rows explicitly marked marginal. The 3,018 remaining inventories correspond to 2,184 distinct codes in this CSV. Multiple descriptions of the same language can disagree.

| Check | First sound present | First sound absent | Equal total weight per code |
| --- | --- | --- | --- |
| *b* and then check for *ɡ* | 1,596/1,879 (84.9%) | 73/1,139 (6.4%) | 85.3% vs 6.8% |
| *e* and then check for *o* | 1,668/1,831 (91.1%) | 146/1,187 (12.3%) | 91.2% vs 11.7% |
| long *i* and then check for long *u* | 859/955 (89.9%) | 22/2,063 (1.1%) | 91.1% vs 0.9% |

“And then” describes the calculation. The sounds can occur anywhere in the inventory. These are **not** predictions about adjacent sounds in words. The long-vowel result partly captures whether a language has length distinctions at all. The exact labels are `b`, `ɡ`, `e`, `o`, `iː` and `uː`. A different transcription or analysis can cause a label to be absent. Equal weighting reduces duplication without removing family and regional biases. The two databases can cover the same languages, so their totals must stay separate.

### An unseen combination within one group

Consider a fictional ancestor with two pairs of fricatives. Each pair has a voiceless and a voiced sound. The first pair is /θ ð/, as in English *thin* and *this*. The second is /ɬ ɮ/, as in Zulu *hl* and *dl*, with air flowing around the sides of the tongue. The proposed system uses the same voicing distinction in two different places. The [IPA chart](https://www.internationalphoneticassociation.org/IPAcharts/IPA_chart_orig/pdfs/IPA_unitipa_2020_full.pdf) identifies the sounds.

A separate check of [PHOIBLE 2.0](https://phoible.org/) counted all 3,020 inventories, including marginal consonants and inventories without a Glottocode. Group the pinned CSV by InventoryID and check the exact Phoneme labels in consonant rows. Other sounds are unrestricted. The dental pair occurs in 67 inventories and the lateral pair in 41. Five inventories include /θ ð ɬ/. None includes all four labels. One fictional path would add /ɮ/ through borrowing to a system with those three sounds.

This example illustrates the [three generation settings](roadmap.md#step-6--ancestral-phonology). If the reference sample classifies the four sounds together as unseen, Disallow excludes this combination, Allow permits it and it can satisfy Require. Other combinations can satisfy Require as well. Different transcriptions, analyses and languages outside the sample could change the result. A zero count cannot establish that no language has ever been documented with this pattern.

## Proposed selection process

1. **Start with the oldest required ancestor on each independent lineage.** Use the saved seed and author choices. Apply the ancestral system once along shared history. Derive later stages through changes. Repeatedly drawing new inventories for cousins would erase inheritance.
2. **Choose approximate sizes and compatible groups.** Use observed joint patterns where available, including both consonant contrasts together within a size band. Choose vowels as a set with room for perceptible differences. Compare the [co-occurrence study](https://www.cambridge.org/core/journals/phonology/article/consonant-cooccurrence-classes-and-the-featureeconomy-principle/94E79502B6AD4410453E7DD5C97BC1E7) and the [study of vowel spacing](https://www.cambridge.org/core/books/abs/patterns-of-sounds/insights-on-vowel-spacing/1BBE6CD5B3EA24D43F930C35443A4B72).
3. **Vary the odds of a whole pattern.** For example, vary how often rounded front vowels occur and retain the observed mix of high only, mid only and both within that group. Avoid applying the boost again to each member. In [WALS 19A](https://wals.info/chapter/19), only 3 of 567 entries have more than one of the four surveyed uncommon consonant types. This finding applies to those four types alone.
4. **Allow gaps, check consistency and explain the result.** A limited sample cannot establish that an unseen combination is impossible. Use broader comparisons to explain sparse evidence while preserving the author’s choice under R50. Keep differences that can distinguish words separate from predictable pronunciation changes. If explicit choices clash, show an example and offer a remedy before adjusting them.
5. **Preview in stages.** At inventory selection, demonstrate individual contrasts. Once syllable rules exist, preview invented words and check roots with affixes. A source’s display name, writing system and eventual spelling must never determine sound membership.

**Before adopting numerical weights.** Test held-out families and regions. Compare generated distributions across many independent seeds with the tables above, including the gaps. Verify that increasing variety changes the intended pattern frequencies without changing their internal mix by accident. Repeat with a fixed seed, change just one lineage, and verify that unrelated results and compatible manual edits survive. Evaluate evolved descendants separately from starting ancestors. The surveys alone cannot determine how much extra variety authors will enjoy.

## Reproducing the calculations

The [analysis script](sound-inventory-research.py) uses the Python standard library. In a workspace folder, place [WALS values.csv](https://raw.githubusercontent.com/cldf-datasets/wals/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd/cldf/values.csv), [WALS languages.csv](https://raw.githubusercontent.com/cldf-datasets/wals/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd/cldf/languages.csv) and [PHOIBLE phoible.csv](https://raw.githubusercontent.com/phoible/dev/v2.0/data/phoible.csv). The script checks the exact file hashes. From the workspace root, run the following command if using the original research folder.

```sh
python3 -B docs/project/sound-inventory-research.py .build/inventory-research
```

[WALS data and attribution](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) come from Dryer and Haspelmath (eds.), *The World Atlas of Language Structures Online*. See the linked chapters for their individual authors and definitions. [PHOIBLE 2.0](https://github.com/phoible/dev/releases/tag/v2.0) is edited by Steven Moran and Daniel McCloy (2019). For each balanced comparison, divide each observation’s weight by its group’s size across both columns before computing the two conditional percentages. All tests are descriptive. No research data is embedded in LingvaKit.
