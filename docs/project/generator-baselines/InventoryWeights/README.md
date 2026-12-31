# C02 inventory weight trial

[Results v1](results-v1.json) reproduces the proposed [Step 6.1 calibration](../../generator-calibration.md#steps-68--how-to-choose-weights) on three verified descriptive samples. It takes the WALS consonant and vowel size marginals independently from [InventoryEvidence](../InventoryEvidence/README.md) and the counts among positive PHOIBLE movement records from [DiphthongEvidence](../DiphthongEvidence/README.md). The reference concerns size bands and makes no selection of individual phonemes or complete sets. It sets no author defaults or runtime sampling rules.

## Compare the positive weights

For a fixed eligible subset, raise each positive observed count to the trial exponent and divide by the sum of those transformed counts once. The exponent of 1 preserves the exact count ratios within the subset. Smaller exponents compress ratios between positive counts and preserve their order. The effect on an individual band's share depends on what else is eligible. Moving from exponent 1 to 0.9 raises the share of the 6–14 consonant band when all five bands are eligible. With only 6–14 and 34 or more eligible, the same change lowers its share from 60.9589% to 59.8934%.

| Sample and band | Observed count | Share at 1 | Share at 0.9 | Share at 0.8 |
| --- | ---: | ---: | ---: | ---: |
| Consonants 6–14 | 89 | 15.8082% | 16.3132% | 16.8047% |
| Consonants 15–18 | 122 | 21.6696% | 21.6676% | 21.6276% |
| Consonants 19–25 | 201 | 35.7016% | 33.9597% | 32.2461% |
| Consonants 26–33 | 94 | 16.6963% | 17.1357% | 17.5559% |
| Consonants 34 or more | 57 | 10.1243% | 10.9238% | 11.7658% |
| Vowel qualities 2–4 | 93 | 16.4894% | 17.8408% | 19.2700% |
| Vowel qualities 5–6 | 287 | 50.8865% | 49.1895% | 47.4680% |
| Vowel qualities 7–14 | 184 | 32.6241% | 32.9697% | 33.2621% |
| Positive movements 1–2 | 86 | 26.7913% | 27.4235% | 28.0613% |
| Positive movements 3–5 | 133 | 41.4330% | 40.6013% | 39.7732% |
| Positive movements 6 or more | 102 | 31.7757% | 31.9752% | 32.1654% |

The table shows full-subset panels with separate denominators of 563 WALS consonant observations, 564 WALS vowel-quality observations and 321 positive PHOIBLE inventories. The JSON enumerates all 48 structural subsets, including three empty subsets, and all 144 subset/exponent combinations. It uses exact fractions for exponent 1. The fractional powers use a fixed 70-digit decimal context, then the trial normalizes those represented weights exactly with fractions. Displayed weights and shares round to 12 decimal places. The underlying supported shares sum to one before display rounding.

## Keep None a separate trial

The PHOIBLE dataset has 2,697 zero proxy matches among 3,018 coded inventories. These zero matches stay outside the positive denominator and supply no estimate of the probability of None. The trial instead evaluates three separate proposed probabilities. Where the positive branch is supported, it retains the specified None share and multiplies the normalized positive shares by the remaining mass once.

| Separate None share | Small at 0.9 | Medium at 0.9 | Large at 0.9 |
| --- | ---: | ---: | ---: |
| 25% | 20.5676% | 30.4510% | 23.9814% |
| 50% | 13.7117% | 20.3007% | 15.9876% |
| 75% | 6.8559% | 10.1503% | 7.9938% |

These rows use the full set of positive bands. The JSON repeats the comparison for each eligible subset and exponent, yielding 72 possible combinations. If the positive branch has no supported choice, the mixed trial is unavailable. An excluded None branch also makes that mixed trial unavailable. The trial never moves stranded mass to another branch. None conflicts with Require, which calls for a plausible nonempty unseen complete movement set. A band by itself cannot establish such a set. Endpoints of movements need no corresponding standalone vowel. [Approved diphthong scope](../../requirements.md#approved-scope-from-the-project-owner)

## Keep observation and eligibility separate

The positive trial gives mass only to eligible options with a positive observed count. The synthetic controls distinguish an observed zero, missing evidence, separately identified unseen options and structural exclusions. An observed zero supplies no weight in this trial and establishes no prohibition. Missing evidence and unseen options remain separately identified without assigned weights. An option can have positive evidence and still be structurally excluded. With no supported choice, the result records the reason and omits the distribution. Policy for complete patterns and author overrides belongs outside this size-band calculation.

## Replay and attribution

Run from the checkout root with Python 3.8 or later. This weighted replay verifies the two versioned evidence files by SHA-256. It compares rebuilt results with results-v1.json byte for byte before writing a report. The linked upstream evidence verifiers reproduce those two inputs from their pinned raw CSVs.

~~~sh
python3 -B docs/project/generator-baselines/InventoryWeights/weights.py
python3 -B -O docs/project/generator-baselines/InventoryWeights/weights.py
python3 -B -m unittest discover -s docs/project/generator-baselines/InventoryWeights -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/InventoryWeights -v
~~~

Credit Matthew S. Dryer and Martin Haspelmath (eds.), *The World Atlas of Language Structures Online*, and the linked chapter authors in InventoryEvidence. Credit Steven Moran and Daniel McCloy (eds.), *PHOIBLE 2.0* (2019), and the underlying inventory descriptions identified through the release. Keep upstream tables in local build directories. [WALS data and attribution](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) · [PHOIBLE 2.0](https://github.com/phoible/dev/releases/tag/v2.0)
