# C02 WALS sound family comparisons

[Results v1](results-v1.json) applies the [family holdout method required by generator calibration](../../generator-calibration.md#steps-68--how-to-choose-weights) to four descriptive WALS sound comparisons. The program rebuilds the joins from the pinned CSVs and checks their counts against the integrated [inventory](../InventoryEvidence/inventory-v1.json), [syllable](../SyllableEvidence/syllables-v1.json) and [prosody](../ProsodyEvidence/prosody-v1.json) evidence before scoring. These comparisons assess prediction in the matched survey records. They set no author defaults or generation weights.

## Comparison method

Join the two feature tables by WALS Language_ID for each comparison. Exclude rows missing either feature. Family and Macroarea come from the pinned WALS language table. Every matched row in these four comparisons has both fields supplied. Family groups use the source's exact Family labels. A named family represented by one matched record still has its own fold. A singleton in a comparison does not imply a linguistic isolate. The input check rejects missing family labels on matched rows.

Hold out the whole family in each fold. Give each training family total mass one across its matched rows, before conditioning on the predictor. The unconditional estimate pools those weighted rows. The conditional estimate uses the same weighted training rows within the observed predictor category. If no training row has that predictor value, use that fold's unconditional distribution, and count the fallback as unsupported predictor evidence. A category with zero outcome mass within a supported predictor remains an observed zero for that fold. The set of outcome classes comes from the survey codebook, including when a class has no training examples.

Score each held-out record by summing squared errors across all outcome classes. Take the average first over records in each held-out family, then equally over families. Lower scores mean better prediction under this test. Count helped, hurt and tied families from the exact fractions before rounding displayed scores to 12 decimal places. For the regional sensitivity, omit one WALS Macroarea from the matched sample, recompute training weights within the remaining portions of families and repeat the entire comparison. These refits test sensitivity to the presence of sampled regions. They do not measure prediction on the omitted regions. [Published family holdout method](../../category-selection-research.md#which-choices-help-predict-others)

## Results

| Predictor → outcome | Matched records | Families | Unconditional loss | Conditional loss | Helped / hurt / tied |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1A consonant band → 2A vowel band | 560 | 156 | 0.588627 | 0.599765 | 79 / 77 / 0 |
| 1A consonant band → 12A syllable complexity | 482 | 142 | 0.601841 | 0.597473 | 74 / 68 / 0 |
| 12A syllable complexity → 13A tone | 472 | 141 | 0.486469 | 0.475046 | 76 / 65 / 0 |
| 13A tone presence → 14A stress placement | 201 | 86 | 0.488927 | 0.462361 | 56 / 30 / 0 |

All matched records had a supported predictor in their fold, including in the regional refits. Predictor-only and outcome-only records by pair are 3/4, 81/4, 14/55 and 326/301. The JSON gives feature coverage against the WALS registry, predictor and outcome counts, fallback counts, and full results for each region deletion. It reports no scores for a synthetic sample with fewer than two families.

- **Consonant band and vowel band.** Conditioning has higher family-mean error even though slightly more families improve. Error remains higher under every region deletion.
- **Consonant band and syllable complexity.** Conditioning lowers the mean slightly overall. Omitting Eurasia, North America or Papunesia reverses that improvement.
- **Syllable complexity and tone.** The conditional estimate improves overall. Omitting Africa produces a slightly higher conditional loss than the unconditional loss.
- **Tone presence and stress placement.** Conditioning improves the mean in all six region-deletion refits. This is the smallest sample, with 36 matched records coded with tone. Pooling simple and complex tone here reproduces the published presence comparison. The explicit 13A no-tone code is separate from missing data. 14A measures fixed versus nonfixed placement, and these comparisons give no estimate of stress presence.

Family weighting reduces the influence of families with many matched records. Family grouping and region deletion do not remove related analyses, regional concentration, or biases in whose languages were described. These are associations on discretized, matched survey records. For example, the consonant and vowel bands cannot recover an association based on exact inventory counts. Broader independent data would be needed to establish transfer beyond these samples. [Earlier sound comparisons](../../sound-inventory-research.md#how-many-sounds) · [Stress and tone sample](../../stress-tone-research.md#stress)

## Replay and attribution

Run from the checkout root with Python 3.8 or later. The program uses values.csv, languages.csv and codes.csv under the supplied folder. It verifies those CSVs and the pinned C01 verifier, manifest and integrated aggregate identities, then compares the rebuilt report with results-v1.json byte for byte before writing a result.

~~~sh
python3 -B docs/project/generator-baselines/SoundFamilyComparison/compare.py .build/inventory-research
python3 -B -O docs/project/generator-baselines/SoundFamilyComparison/compare.py .build/inventory-research
python3 -B -m unittest discover -s docs/project/generator-baselines/SoundFamilyComparison -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/SoundFamilyComparison -v
~~~

Credit Matthew S. Dryer and Martin Haspelmath (eds.), *The World Atlas of Language Structures Online*, and the authors named in the chapter sources cited by the integrated evidence. Keep upstream tables in the local build directory. [WALS data and attribution](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) · [SoundSources manifest](../SoundSources/sources-v1.json)
