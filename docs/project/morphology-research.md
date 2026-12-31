# Step 6.6 · Evidence for generating morphological profiles

**31 December 2026.** Two linguists investigated lexical and grammatical patterns separately, exchanged counterexamples and compared their findings. The lead reproduced their comparisons with the [analysis script](morphology-research.py). The [generation proposal](morphology-generation.md) distinguishes evidence about existing words from evidence that speakers can apply a pattern to new words.

## What predicts how a meaning is expressed?

The [World Loanword Database, CLDF v4.2](https://zenodo.org/records/21415389) has 64,289 rows and 57,926 distinct language and word ID pairs. Four words lack an analysis label. Its [coding guide](https://wold.clld.org/terms) distinguishes five kinds of analysis. Compare these prompts using each recorded word once per source vocabulary and prompt. The counts include alternative words and loans.

| Prompt | Vocabularies | Unanalyzed | Partly analyzable | Derived | Compound | Phrase |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fire | 41 | 41 | 0 | 0 | 1 | 0 |
| Firewood | 40 | 30 | 2 | 2 | 6 | 2 |
| Fisher | 33 | 7 | 1 | 19 | 11 | 4 |
| Teacher | 41 | 33 | 1 | 19 | 5 | 2 |

The first three rows each contain 42 words. Using a single compound rate for all three loses useful differences. English *firewood* also gives poor guidance on how to express that meaning in another language. The [Romanian record](https://wold.clld.org/word/74318482565876) uses a phrase. The [White Hmong notes](https://wold.clld.org/vocabulary/25) illustrate how the criteria for separating compounds and phrases affect the coding. An unanalyzed item can have a complex history. A recorded derivative can survive after the rule ceases to be productive.

### Does the language add information beyond the prompt?

Joining by exact Concepticon IDs to [R61](requirements.md#approved-scope-from-the-project-owner) matches 1,280 of 1,317 IDs. The source distinguishes dinner and supper for ID 1833, giving 1,281 source prompts. Keep both when evaluating those source labels. Check their senses before mapping to a generated variety. The other 37 IDs lack exact matches here.

For each language and prompt, divide one vote among the distinct recorded words with known labels. This gives 47,174 observations from 57,091 word and prompt pairs. The median compound share across the 41 vocabularies is 6.99%, with individual shares from 0% to 58.70%. Restricting to records coded as having no evidence for borrowing leaves 36,530 observations from 42,030 pairs. The median is then 9.38%. Unknown origin still cannot establish inheritance.

We held out each of the 24 source families in turn. For each grouping in the table below, average the observed five-way shares first by language, then by family, then across contributing training families. If the grouping is empty, fall back one row. The first four estimates use no observations from the held family. Compare the predicted and observed shares by summing squared differences across the five labels, averaging first within a test language, then within its family, then across families. Lower error is better within each column.

| Evidence available | All analyzed records in scope | No borrowing evidence |
| --- | ---: | ---: |
| Overall proportions | 0.505928 | 0.571422 |
| Source category, such as noun | 0.503426 | 0.570062 |
| Category and semantic field | 0.498830 | 0.560737 |
| Exact source prompt | 0.478917 | 0.535672 |
| Exact prompt plus other fields in the test language | 0.435523 | 0.488419 |

The prompt beats the category and field in 22 of 24 families in the first run and 23 in the second. For the last row, estimate the test language's tendencies using its other fields. Exclude every background observation sharing a word ID with any test item in the withheld field. For each label, divide its observed total plus one by the total predicted from the other families plus one. Multiply the prompt probabilities by these factors and renormalize. The added one is an experimental smoothing choice.

This local adjustment improved on the exact prompt in all 24 families in both runs. It had substantial local evidence and may also capture differences in how researchers annotated each language. It does **not** validate predictions about a new language with no local observations. For that case, trying a coherent reference profile as an initial preference remains a design hypothesis. No error score here measures the success of generating a new word or the productivity of its rule.

## Which grammatical decisions belong together?

Use the [pinned WALS data](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) at the level each survey describes.

- [Attachment](https://wals.info/chapter/20), [how many meanings a marker expresses](https://wals.info/chapter/21) and [the maximum grammatical distinctions in a verb](https://wals.info/chapter/22) are separate. Of 137 descriptions shared by 20A and 22A, the 105 coded as exclusively concatenative for the sampled markers span all seven verb complexity bands. The maximum in a verb gives no average root length.
- [Prefix and suffix balance](https://wals.info/chapter/26) concerns selected inflections. Of 261 descriptions shared with [reduplication](https://wals.info/chapter/27), 39 have little inflectional affixation. Of those, 32 allow full and partial copying and seven full copying alone. Copying can serve lexical or grammatical purposes.
- Only 57 descriptions have all ten observations for 20A, 21A, 21B, 22A, 26A, 27A, 33A, 34A, 51A and 69A. Among 220 shared [plural strategy](https://wals.info/chapter/33) and [plural occurrence](https://wals.info/chapter/34) observations, ten differ on whether the absence label applies. Preserve the underlying definitions. Check scope and analyses before combining observations.

### Do noun and verb markers favor the same side?

Among 892 descriptions shared by [noun plural](https://wals.info/chapter/33) and [verb tense or aspect](https://wals.info/chapter/69), 457 have a prefix or suffix as the primary strategy on both measures.

| Noun plural | Verb prefix | Verb suffix |
| --- | ---: | ---: |
| Prefix | 46 | 22 |
| Suffix | 30 | 359 |

Both markers favor the same side in 405 of 457 descriptions. Equal weighting across 105 WALS family labels gives 87.96% agreement. Twenty families include a mismatch. The labels include some partial copying at the edge, so they cannot specify an actual sequence of sounds.

To check the effect of the large suffix group, hold out one family at a time. Give each training family total weight one, divided among its eligible descriptions. Predict the probability of a verb suffix from the weighted average, then from only the records matching the noun direction with those same weights. Average squared errors within each held family and then across families. Error falls from 0.109062 to 0.097680, improving in 89 of 105 families. Use a joint tendency where both choices apply. Do not force identical placement.

### Can mechanisms coexist?

The [Grambank v1.0.3 release](https://github.com/grambank/grambank/tree/v1.0.3) records individual properties. Join by source language ID within Grambank. Remove unknown answers from both the positive and negative counts. Missing records never enter the join.

| Features in order | Both known | Neither | First only | Second only | Both present |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Bound noun plural](https://grambank.clld.org/parameters/GB044) and [free plural element](https://grambank.clld.org/parameters/GB318) | 1,967 | 598 | 1,008 | 281 | 80 |
| [Verb infix](https://grambank.clld.org/parameters/GB081) and [verb root copying](https://grambank.clld.org/parameters/GB158) | 1,767 | 446 | 52 | 1,044 | 225 |
| [Verb prefixes or proclitics](https://grambank.clld.org/parameters/GB079) and [suffixes or enclitics](https://grambank.clld.org/parameters/GB080) under the survey restrictions | 2,128 | 175 | 186 | 527 | 1,240 |

Presence in the same language leaves open whether the operations occur on the same word. GB081 excludes repeated material, tonal alternation and vowel patterns. The last row alone cannot establish a two-part marker surrounding a stem. [GB048](https://grambank.clld.org/parameters/GB048) records a productive agent noun pattern as present in 1,090, absent in 566 and unknown in 761 records. Check a productive rule against new verbs separately from the dictionary evidence for *teacher*.

## Reproduction

Prepare the [catalogue sources](../../data/common-concepts/README.md#attribution-and-verification) and verify them first. Run from the workspace root with Python 3.10 or later. The script checks digests for the WALS and Grambank inputs and the three WOLD tables within the archive. All external datasets stay under the ignored build directory. Use the linked releases for attribution and licensing.

```sh
mkdir -p .build/inventory-research .build/morphology-research
curl -fsSL 'https://raw.githubusercontent.com/cldf-datasets/wals/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd/cldf/{values,languages}.csv' -o '.build/inventory-research/pinned-#1.csv'
curl -fsSL 'https://raw.githubusercontent.com/grambank/grambank/v1.0.3/cldf/values.csv' -o .build/morphology-research/gb-values.csv
curl -fsSL 'https://codeload.github.com/lexibank/wold/zip/refs/tags/v4.2' -o .build/morphology-research/wold.zip
python3 -B data/common-concepts/validate.py .build/m3-sources
python3 -B docs/project/morphology-research.py
```
