# C02 prosody evidence

[Prosody evidence v1](prosody-v1.json) reproduces the descriptive WALS tables used by the [stress and tone study](../../stress-tone-research.md) for [Step 6.3](../../stress-tone-generation.md). It uses the pinned [SoundSources](../SoundSources/README.md) and [PhonologySources](../PhonologySources/README.md) WALS inputs. The results describe samples of languages. Generation choices, lexical analyses and historical prevalence remain outside this reference. [C02 delivery scope](../../generator-delivery-plan.md#c01c04-and-k01k05--evidence-and-model-support)

## Tone within a syllable structure group

The full 13A sample has 527 reports. It includes 307 with explicit no tone, 132 simple tone systems and 88 complex tone systems. The equal-genus comparison uses all 527 reports across 335 genera. Each genus has total weight one before allocating its records to the three categories. The aggregate gives exact masses and shares for this full sample.

The 12A×13A comparison joins WALS language IDs. It uses 472 matched records, with 14 additional 12A-only and 55 13A-only records outside the matched cells. The complex syllable structure row includes 151 classifications of which 144 have a tone code and seven lack one. Thus eight records with complex syllables and complex tone contribute to the 144, with no constraint implied for other languages.

| Syllable structure | No tone | Simple tone | Complex tone | Matched |
| --- | ---: | ---: | ---: | ---: |
| Simple | 28 | 21 | 11 | 60 |
| Moderate | 135 | 75 | 58 | 268 |
| Complex | 113 | 23 | 8 | 144 |

For each query, observed is the conditioning feature's full marginal count, and matched_denominator is the denominator of its reported outcomes. The registry of 3,573 IDs and the C01 seven-feature phonology cohort of 862 IDs are separate reference frames for missingness. Neither is the denominator of a conditional comparison. The row counts and the full 13A sample answer different questions. [WALS 12A](https://wals.info/chapter/12) · [WALS 13A](https://wals.info/chapter/13)

## Stress placement within a tone group

The 13A×14A join uses 201 records. It leaves 326 13A-only and 301 14A-only records outside the join. Among 165 matched records with explicit no tone, 100 have fixed placement and 65 have another placement pattern. The 36 matched records coded with tone divide into 14 fixed and 22 nonfixed. The query pools the simple and complex 13A tone codes for this published comparison. The aggregate also preserves each detailed 13A×14A cell and the number of records with missing counterparts. A zero in a matched cell describes this sample. For example, the one third-from-start record in full 14A lacks a matched 13A row.

The separate fixed-position query uses the 282 fixed records in the full 14A sample of 502. The positions are 92 initial, 16 second, one third from the start, 12 antepenultimate, 110 penultimate and 51 ultimate. The other 220 records have a nonfixed placement category. Both categories concern placement. Neither nonfixed placement nor a missing row establishes that a language lacks word stress. [WALS 14A](https://wals.info/chapter/14)

## Keep the other stress codes in scope

15A covers 500 records, including 281 classified fixed without weight sensitivity and 26 with unpredictable stress. Unpredictable covers more than one analysis. The 16A no-weight-or-unknown code combines two possibilities in 261 of 500 records and leaves the relevant distinction unresolved. In 17A, 37 of 323 are undetermined and 98 have explicit no rhythmic stress. This code concerns rhythmic alternation. A language can have primary word stress without it. The aggregate retains the names and descriptions of all codes in these features along with their observed and missing counts. It supplies no rule for word stress presence, pitch accent or contextual tone. [WALS 15A](https://wals.info/chapter/15) · [WALS 16A](https://wals.info/chapter/16) · [WALS 17A](https://wals.info/chapter/17)

## Query and replay

Run from the checkout root with Python 3.8 or later. Each command verifies the two pinned C01 source definitions and the three WALS CSVs, then compares the rebuilt report with prosody-v1.json byte for byte before printing. The supported query choices address the classified groups in the tables. An unknown or unsupported group supplies no denominator.

~~~sh
python3 -B docs/project/generator-baselines/ProsodyEvidence/prosody_evidence.py --syllable-structure complex
python3 -B docs/project/generator-baselines/ProsodyEvidence/prosody_evidence.py --tone-group no-tone
python3 -B docs/project/generator-baselines/ProsodyEvidence/prosody_evidence.py --tone-group tone
python3 -B docs/project/generator-baselines/ProsodyEvidence/prosody_evidence.py --fixed-stress
python3 -B docs/project/generator-baselines/ProsodyEvidence/prosody_evidence.py .build/inventory-research
python3 -B -O docs/project/generator-baselines/ProsodyEvidence/prosody_evidence.py .build/inventory-research
python3 -B -m unittest discover -s docs/project/generator-baselines/ProsodyEvidence -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/ProsodyEvidence -v
~~~

Credit Matthew S. Dryer and Martin Haspelmath (eds.), *The World Atlas of Language Structures Online*, and the authors named in the linked chapters. Keep the upstream CSVs in the local build directory. [WALS snapshot and attribution](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) · [C01 source manifest](../PhonologySources/sources-v1.json)
