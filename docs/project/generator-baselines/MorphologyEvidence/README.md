# Grammatical morphology evidence

This bounded C04 reference reproduces the grammatical side of the [published morphology study](../../morphology-research.md) using the reviewed [GrammarSources manifest](../GrammarSources/sources-v1.json). [The frozen report](morphology-v1.json) keeps ten WALS features and seven Grambank features at their own survey units. The [WOLD formation reference](../FormationEvidence/README.md) separately covers analyses of recorded expressions. Construction-specific evidence is needed to evaluate a productive rule under [R66 and D102](../../architecture.md#decision-register).

## Descriptions, codes and partial coverage

Each source uses its own `Language_ID`. WALS describes features such as fusion of selected formatives (20A), exponence in two survey domains (21A and 21B), maximum synthesis in verbs (22A), inflectional prefixing and suffixing (26A), reduplication (27A), nominal plural strategy and occurrence (33A and 34A), case marker position (51A), and verbal tense-aspect position (69A). The report keeps the literal codes per feature. Missing rows are separate from chapter-specific absence codes.

Of the 3,573 WALS registry IDs, 57 have observations for all ten selected features, 1,433 have partial records and 2,083 have none. Of 2,467 Grambank registry IDs, 2,082 have all seven rows, 377 have partial records and eight have none. Only 1,063 have seven known Grambank codes. Grambank uses `0` for explicitly absent, `1` for present and `?` for a coded unknown. A missing row remains outside the observed intersection. For example, Hokkaido Ainu `ainu1240` has `?` on GB044 and `0` on GB318, while Abau `abau1245` has `0` on GB044 and no GB318 row in the pinned data.

| Source and pair | Both rows | Both known | First only | Second only | Neither row |
| --- | ---: | ---: | ---: | ---: | ---: |
| WALS 20A / 22A | 137 | 137 | 28 | 8 | 3,400 |
| WALS 26A / 27A | 261 | 261 | 708 | 107 | 2,497 |
| WALS 33A / 34A | 220 | 220 | 846 | 71 | 2,436 |
| WALS 33A / 69A | 892 | 892 | 174 | 239 | 2,268 |
| Grambank GB044 / GB318 | 2,135 | 1,967 | 263 | 46 | 23 |
| Grambank GB081 / GB158 | 2,351 | 1,767 | 8 | 34 | 74 |
| Grambank GB079 / GB080 | 2,306 | 2,128 | 7 | 59 | 95 |

The one-sided columns count observed rows even if the single code is unknown. The report lists each joined unknown code profile separately. A zero in a known-code pair is an observed sample count for the two listed axis codes. Unsupported pairs have no profile or count.

## WALS contrasts

- In the 137-description 20A/22A join, 105 descriptions with exclusively concatenative sampled formatives span all seven 22A synthesis bands. Maybrat `may` and Koasati `koa` illustrate the endpoints. Maximum synthesis and the attachment of selected formatives give no estimate of root length. [WALS 20](https://wals.info/chapter/20) · [WALS 22](https://wals.info/chapter/22).
- Among the 39 descriptions in the 26A/27A join with little inflectional affixation, 32 report full and partial copying, seven full copying alone, and zero code 3. This gives combinations within the sampled definitions. The form, purpose and placement of a copying operation require construction-level evidence. [WALS 26](https://wals.info/chapter/26) · [WALS 27](https://wals.info/chapter/27).
- In the 220-description plural join, 16 have both absence codes, seven only strategy absence, three only occurrence absence and 194 neither absence code. Nias `nia` has codes `1/1`, which mean nominal prefix on 33A and absence on 34A. Alyawarra `aly` has `9/4`, which marks absence on 33A and a recorded non-absence category on 34A. The ten discordances compare source predicates with different scope. Retain the codes and inspect the descriptions when reconciling an analysis. [WALS 33](https://wals.info/chapter/33) · [WALS 34](https://wals.info/chapter/34).
- The directional contrast keeps 457 of the 892 noun-plural and verb tense-aspect records. Both directions must be represented by codes 1 or 2 under their chapter definitions, which include some edge copying. The four counts are 46 prefix/prefix, 22 prefix/suffix, 30 suffix/prefix and 359 suffix/suffix. Agreement is `405/457` by description and `685799/779688` when each of the 105 literal WALS families contributes one vote split equally among its eligible descriptions. Twenty families contain a mismatch. Alawa `alw` reports a noun prefix and verbal suffix. Equal-family shares are descriptive. The separate held-family prediction uses the released study. [WALS 69](https://wals.info/chapter/69) · [Published direction comparison](../../morphology-research.md#do-noun-and-verb-markers-favor-the-same-side).

## Grambank co-presence

| Known pair | Neither present | First only | Second only | Both present |
| --- | ---: | ---: | ---: | ---: |
| Bound noun plural / free plural element | 598 | 1,008 | 281 | 80 |
| Verb infix / verb root copying | 446 | 52 | 1,044 | 225 |
| Verb prefixes or proclitics / suffixes or enclitics | 175 | 186 | 527 | 1,240 |

- Lugbara `lugb1240` scores positive for GB044 and GB318. The source notes distinguish optional nominal suffixation for some nouns from free plural marking in an adjective-containing noun phrase, where the noun suffix is dropped. In Agutaynen `agut1237`, both comments cite the same marker. The grades record presence under the two survey definitions. Their construction scopes and exponent identities need separate checks. [GB044](https://grambank.clld.org/parameters/GB044) · [GB318](https://grambank.clld.org/parameters/GB318).
- Abkhaz `abkh1244` has both GB081 and GB158. GB081 excludes repeated material, tonal alternation and vowel patterns. An example combining infixing and copying on a token would require its own evidence. [GB081](https://grambank.clld.org/parameters/GB081) · [GB158](https://grambank.clld.org/parameters/GB158).
- Abadi `abad1241` has both GB079 and GB080. These codes report mechanisms on opposite sides under their survey restrictions. A single exponent surrounding a stem would require evidence about the dependence of the two parts. [GB079](https://grambank.clld.org/parameters/GB079) · [GB080](https://grambank.clld.org/parameters/GB080).

GB048 reports a productive agent noun pattern as present in 1,090 descriptions, absent in 566 and coded unknown in 761. A further 50 registry IDs have no row. These survey answers and the WOLD teacher attestations have different units. Applying a productive rule to a new base requires demonstration in the intended language. The profiles contain no generation weights or defaults. [GB048](https://grambank.clld.org/parameters/GB048).

## Offline replay

Use Python 3.10 or later and the four local WALS and Grambank paths in [GrammarSources](../GrammarSources/README.md#offline-verification). The checker verifies the pinned manifest, verifier, source inputs and released morphology signatures, then compares the rebuilt report byte for byte. `--pair` takes a source namespace and two literal feature IDs. Either order is accepted, and the response states the published axis order. The full report includes only the seven released comparisons. Cross-source, repeated and other unreviewed features or pairs have explicit unsupported statuses.

```sh
python3 -B docs/project/generator-baselines/MorphologyEvidence/morphology.py
python3 -BO docs/project/generator-baselines/MorphologyEvidence/morphology.py --pair wals 33A 69A
python3 -B docs/project/generator-baselines/MorphologyEvidence/morphology.py --pair grambank GB044 GB318
python3 -B -m unittest discover -s docs/project/generator-baselines/MorphologyEvidence
python3 -BO -m unittest discover -s docs/project/generator-baselines/MorphologyEvidence
```

The report contains derived counts, ratios and selected identifiers with source codes. The upstream tables remain in the local cache. Credit Matthew S. Dryer and Martin Haspelmath (eds.), *The World Atlas of Language Structures Online*, the WALS chapter authors, and the Grambank team and contributors. [WALS pinned snapshot](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) · [Grambank v1.0.3 release](https://github.com/grambank/grambank/tree/v1.0.3).
