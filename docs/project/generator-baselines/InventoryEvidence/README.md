# C02 inventory evidence

[Inventory evidence v1](inventory-v1.json) records descriptive aggregates for author guidance. It adapts the approved [sound inventory study](../../sound-inventory-research.md) and replays the [C01 sound source verifier](../SoundSources/README.md) against its four pinned CSV inputs. The [C02 delivery plan](../../generator-delivery-plan.md#c01c04-and-k01k05--evidence-and-model-support) covers later curation and generation. These counts describe the pinned samples. Generation weights, geographic and family balance, and the prevalence of patterns in ancestors remain outside this reference.

## Read the denominators

WALS uses language IDs. The 1A consonant bands have 563 observations and the 2A basic vowel quality bands have 564. The joint table uses the 560 IDs observed in both surveys. Three IDs have only 1A and four have only 2A. Neither is recorded for 61 of the 628 IDs in the eight-feature sound cohort and for 3,006 of the 3,573 IDs in the registry. The table gives each band's complete and matched denominators. Missing counterparts remain outside the joint cells. The cells summarize size ranges and cannot recover the published correlation based on exact counts. They set no universal size bounds. [WALS 1A](https://wals.info/chapter/1) · [WALS 2A](https://wals.info/chapter/2)

| Pattern outcome | Predictor recorded | Predictor absent in the feature | Explicit none code |
| --- | ---: | ---: | --- |
| Fricative voicing contrast, by plosive voicing contrast | 158/347 | 38/220 | 4A-1, 182 |
| Mid front rounded vowels, by high front rounded vowels | 23/31 | 6/531 | 11A-1, 525 |

The absent-predictor columns also include fricative-only and mid-only codes, respectively. Missing feature rows form a separate category. In the equal-genus comparison each genus has total weight one across its full feature sample before splitting into predictor groups. The report gives the precise weighted numerator, denominator and proportion as rational strings. Both analyses describe inventory patterns. For example, 4A codes do not establish that literal /b/ implies literal /z/, and the explicit no-contrast code allows no conclusion about voiced phones or allophones. The 11A none code concerns front rounded vowels and leaves back vowels unspecified. [WALS 4A](https://wals.info/chapter/4) · [WALS 11A](https://wals.info/chapter/11)

## Compare a change to /g/

Require established /p t k b d/ on both sides of the edit for the six-stop comparison. Of 567 observed 5A entries, 255 have all six stops and 34 lack only /g/. These are the two supported cells of the 289-language comparison. The missing-/p/ and both-missing categories explicitly fail the premise. The 242 Other entries are outside the resolved cells. Other supplies no individual stop assignment, and a missing 5A row supplies no observation. English and Thai illustrate the two recorded entries. The comparison concerns this inventory edit alone, with no claim about other edits, loans, spelling, or whether the sounds contrast in the same context. [WALS 5A](https://wals.info/chapter/5) · [English 5A](https://wals.info/valuesets/5A-eng) · [Thai 5A](https://wals.info/valuesets/5A-tha)

Supply complete phonemic inventory label lists to the example command. Use g or ɡ for the target stop. Omission represents absence in a complete list. A partial list with /g/ unresolved is outside this comparison. Labels outside the six stops do not enter the calculation. When a required stop is removed or otherwise unestablished on either side, the command returns the missing prerequisites and omits the denominator. The comparison also needs a change in /g/ membership.

~~~sh
python3 -B docs/project/generator-baselines/InventoryEvidence/inventory_evidence.py \
  --before p t k b d --after p t k b d g
python3 -B docs/project/generator-baselines/InventoryEvidence/inventory_evidence.py \
  --before p t k b d g --after t k b d
~~~

## Preserve the sample zero

The original four-consonant PHOIBLE control uses all 3,020 inventories, including marginal consonant entries and inventories lacking Glottocodes. Exact label counts are 67 for /θ ð/, 41 for /ɬ ɮ/, five for /θ ð ɬ/ and zero for all four labels together. The zero means no qualifying inventory in that sample. It cannot establish linguistic impossibility or an absolute absence across descriptions. Keep PHOIBLE inventory totals separate from WALS language totals. [Sound inventory study](../../sound-inventory-research.md#an-unseen-combination-within-one-group)

## Replay and attribution

Run from the checkout root with Python 3.8 or later. The command accepts a folder containing the four locally held C01 input CSVs. It checks the source manifest and verifier identities, verifies the source bytes and C01 summaries, and compares the recomputed report to inventory-v1.json byte for byte before writing a result.

~~~sh
python3 -B docs/project/generator-baselines/InventoryEvidence/inventory_evidence.py .build/inventory-research
python3 -B -O docs/project/generator-baselines/InventoryEvidence/inventory_evidence.py .build/inventory-research
python3 -B -m unittest discover -s docs/project/generator-baselines/InventoryEvidence -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/InventoryEvidence -v
~~~

WALS is *The World Atlas of Language Structures Online*, edited by Matthew S. Dryer and Martin Haspelmath. Credit the authors named in each linked chapter. PHOIBLE 2.0 is edited by Steven Moran and Daniel McCloy (2019). The C01 manifest gives exact source and table references. Keep the upstream CSVs in the local build folder. [WALS snapshot](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) · [PHOIBLE 2.0](https://github.com/phoible/dev/releases/tag/v2.0) · [C01 manifest](../SoundSources/sources-v1.json)
