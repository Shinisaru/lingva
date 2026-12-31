# Evidence for generating stress and tone

31 December 2026 · Research for the [Step 6.3 specification](stress-tone-generation.md).

The two linguists reviewed stress and tone separately, then compared the evidence for languages that combine them. They agreed to let authors change each dimension independently while checking the combined result. [Remijsen’s study of Ma’ya](https://www.lotpublications.nl/word-prosodic-systems-of-raja-ampat-languages) documents a language in which both the position of stress and the tone can distinguish words. There is no reason to force a choice between them.

## Which numbers can guide selection?

Use the pinned tables consistently. Counts in the chapter text sometimes reflect an earlier sample. The observations concern surveyed languages, with different sources and analytical conventions. They cannot establish the historical distribution of ancestral systems.

### Tone and syllable structure

[WALS 13A](https://wals.info/chapter/13) has 307 descriptions without tone, 132 with a simple contrast and 88 with a more complex system in 527 records. Giving each of 335 genera equal total weight yields 55.5%, 28.3% and 16.2% respectively. The simple group includes marginal cases. Complex can mean three level tones, as in Yoruba. A pitch movement within a syllable is another possibility.

Match [WALS 12A](https://wals.info/chapter/12) and 13A by language ID. Read each row across because Step 6.2 already selected the syllable structure.

| Syllable structure | No tone | Simple tone | Complex tone | Total |
| --- | ---: | ---: | ---: | ---: |
| Simple | 28 | 21 | 11 | 60 |
| Moderate | 135 | 75 | 58 | 268 |
| Complex | 113 | 23 | 8 | 144 |
| Total | 276 | 119 | 77 | 472 |

Systems with both complex syllables and complex tone occur in eight records. Preserve that possibility. Regional concentration and relatedness can contribute to the association. Avoid multiplying the row by the global distribution, which would count tone prevalence twice.

### Stress

[WALS 14A](https://wals.info/chapter/14) describes 502 stress systems. Of these, 282 have fixed placement and 220 have another pattern. The fixed group comprises 110 penultimate, 92 initial, 51 final, 16 second, 12 third from last and one third from the start. Give these counts only when the author is choosing a fixed position. They cannot estimate how many languages lack word stress.

| Source | Interpretation safeguard |
| --- | --- |
| [WALS 15A](https://wals.info/chapter/15) | Of 500 records, 281 are fixed. The 26 with unpredictable stress cover more than one analysis. Treating every nonfixed case as controlled by syllable weight would omit lexical stress. |
| [WALS 16A](https://wals.info/chapter/16) | 261 of 500 combine absence of a weight effect with unknown weight. Long vowels, closing consonants and particular classes of closing consonants can have different effects. Verify a contrast in the actual inventory and legal syllables. |
| [WALS 17A](https://wals.info/chapter/17) | Of 323 records, 98 lack rhythmic stress and 37 are undetermined. A language can have one primary stress and no rhythmic alternation. |

The 201 records shared by 13A and 14A contain 36 coded with tone, split between 14 fixed and 22 nonfixed stress systems. The remaining 165 divide into 100 fixed and 65 nonfixed. Do not turn 36/201 into world prevalence. A missing row does not establish a language without stress. [Research on Indonesian](https://doi.org/10.1017/S0022226721000141) illustrates why phrase prominence and word stress need separate evidence.

## What requires more than a label?

- [Kubozono on Tokyo Japanese, examples 2–3](https://www.isca-archive.org/tal_2014/kubozono14_tal.pdf#page=1) distinguishes a pitch fall associated with the final timing unit from a word without such a fall. The following particle can reveal a distinction hidden in isolation. [The *hashi* examples](https://www.jstage.jst.go.jp/article/ast/27/2/27_2_97/_pdf#page=1) illustrate the contrast for “bridge” and “edge”. A reusable system would have to predict what happens on the following material.
- [Harry and Hyman on Kalabari](https://linguistics.berkeley.edu/~hyman/papers/2014-harry-hyman-kalabari.pdf#page=2) show that grammatical constructions can replace lexical tones. Word generation must preserve the underlying tones for other constructions. The choice of which grammatical forms trigger replacement belongs with morphology and syntax.
- In [Mandarin third-tone sequences](https://pmc.ncbi.nlm.nih.gov/articles/PMC4066894/) the first tone may change in context. The [toolkit’s tone trace](../lingvakit/phrase-phonology.md#work-with-lexical-and-derived-tones) preserves the input as well as derived outcomes. No recording or speech synthesis is required.

## Reproduction

The [analysis script](stress-tone-research.py) uses the same [WALS snapshot and attribution](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) as [Step 6.2](phonotactics-research.md#reproduce-the-tables). Supply the original values.csv and languages.csv. The script checks digests, rejects duplicate observations and joins only rows with both codes.

```sh
python3 -B docs/project/stress-tone-research.py .build/inventory-research
```
