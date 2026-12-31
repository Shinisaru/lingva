# C02 syllable evidence

[Syllable evidence v1](syllables-v1.json) keeps the WALS consonant band and syllable complexity comparison separate from the Phonotacticon constituent-list controls. Both tables reproduce the published [phonotactics research](../../phonotactics-research.md) on the pinned [SoundSources](../SoundSources/README.md) and [PhonologySources](../PhonologySources/README.md) inputs. The [C02 scope](../../generator-delivery-plan.md#c01c04-and-k01k05--evidence-and-model-support) and [Step 6.2 plan](../../phonotactics-generation.md) describe later work. This reference supplies observed counts for those discussions.

## WALS consonant bands and syllable complexity

Join 1A and 12A by WALS language ID. The 563 inventory band observations and 486 complexity observations yield 482 matched records across 315 genera. There are 81 with a consonant band only and four with complexity only. Neither feature is recorded for 295 IDs in the 862-ID C01 phonology cohort and for 3,006 IDs in the 3,573-ID registry. The 12A table totals are 61 simple, 274 moderate and 151 complex. Use the table totals from the pinned data. Each conditional query counts only matched records within the relevant band. [WALS 1A](https://wals.info/chapter/1) · [WALS 12A](https://wals.info/chapter/12)

| Consonants | Simple | Moderate | Complex | Matched | With band and missing 12A |
| --- | ---: | ---: | ---: | ---: | ---: |
| 6–14 | 23 | 42 | 11 | 76 | 13 |
| 15–18 | 13 | 70 | 18 | 101 | 21 |
| 19–25 | 15 | 100 | 62 | 177 | 24 |
| 26–33 | 4 | 40 | 33 | 77 | 17 |
| 34 or more | 5 | 21 | 25 | 51 | 6 |

For example, with 21 consonants use the 19–25 row. Of the 201 records assigned to this band, 24 lack a syllable classification. The complex share is exactly 62/177 among the matched records. For the sensitivity check each genus contributes total mass one across the entire matched sample before choosing a band. The 19–25 band has genus mass 7937/70, of which 303/8 is complex. The equal-genus complex share is 10605/31748. These classifications describe which syllable structures a language permits. They do not measure how often clusters occur in words. The 34-or-more row has no more specific denominator. For counts below the observed bands the query reports unavailable and supplies no fallback frequency. [Published comparison](../../phonotactics-research.md#what-the-surveys-measure)

## Phonotacticon margins and literal clusters

The separate Phonotacticon 1.0 sample contains 516 Eurasian varieties. A field consisting of ? is missing, with totals of 82 onset, 59 nucleus and 84 coda fields. Blank fields are tracked separately and have zero occurrences here. A # token in a supplied margin list is an explicit empty option. The following counts are limited to the 432 records with all three fields supplied.

| Recorded onset options | Coda lists only # | Coda has a filled option |
| --- | ---: | ---: |
| Include # | 15 | 324 |
| Omit # | 5 | 88 |

The exact coda listing # n ŋ occurs in 11 records. It lists three alternatives, including the empty coda. The published check matches that token order in the source field. It supplies no evidence for a coda combining /n/ with /ŋ/.

Among the 402 complete records that explicitly list both p and l in the phoneme field, the literal pl token is listed in 92 onset fields and four coda fields. The literal lp token is listed in eight onset fields and 26 coda fields. These counts can overlap. They preserve order and position, skip bracket and class expansion, and do not treat substrings such as pl within tpl as whole tokens. Other cluster queries are outside these published controls. A field without a literal token supplies no general prohibition. Co-listed onsets, nuclei and codas require a separate check for combination and word-position restrictions. [Published margin comparison](../../phonotactics-research.md#beginnings-and-endings-differ) · [R58 boundary scope](../../phonotactics-generation.md#approved-boundary-scope)

## Query and replay

Run from the checkout root with Python 3.8 or later. Each command rechecks both samples and compares the rebuilt report with syllables-v1.json byte for byte before printing. WALS needs values.csv, languages.csv and codes.csv in the first directory. Phonotacticon needs Phonotacticon1_0.csv in the second directory. The full C01 verification also uses the separate PHOIBLE input. Each query draws solely on its named sample and denominator.

~~~sh
python3 -B docs/project/generator-baselines/SyllableEvidence/syllable_evidence.py --consonants 21
python3 -B docs/project/generator-baselines/SyllableEvidence/syllable_evidence.py --margins
python3 -B docs/project/generator-baselines/SyllableEvidence/syllable_evidence.py --cluster pl
python3 -B docs/project/generator-baselines/SyllableEvidence/syllable_evidence.py --cluster lp
python3 -B docs/project/generator-baselines/SyllableEvidence/syllable_evidence.py .build/inventory-research .build/phonotactics-research
python3 -B -O docs/project/generator-baselines/SyllableEvidence/syllable_evidence.py .build/inventory-research .build/phonotactics-research
python3 -B -m unittest discover -s docs/project/generator-baselines/SyllableEvidence -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/SyllableEvidence -v
~~~

Credit Matthew S. Dryer and Martin Haspelmath (eds.), *The World Atlas of Language Structures Online*, and the linked chapter authors, including Ian Maddieson for syllable structure. Credit Ian Joo and Yu-Yin Hsu (2025) for *Phonotacticon* and the underlying descriptions. Keep the upstream tables in local build directories. [WALS snapshot and attribution](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) · [Phonotacticon 1.0 data](https://zenodo.org/records/10623743) · [Joo and Hsu](https://doi.org/10.1515/lingty-2023-0094)
