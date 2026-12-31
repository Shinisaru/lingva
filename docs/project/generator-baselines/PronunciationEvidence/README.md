# C02 pronunciation evidence

[Pronunciation evidence v1](pronunciation-v1.json) records PHOIBLE documentation coverage for [Step 6.4](../../pronunciation-generation.md). It reproduces the [published pronunciation study](../../pronunciation-research.md) and checks against the pinned [C01 phonology source](../PhonologySources/README.md). Listed labels describe what a source records. Establishing an alternation, its environment, its optionality or its frequency requires additional descriptive evidence.

## Keep the observation units separate

Start with 105,467 PHOIBLE source rows. First exclude 64 rows without a Glottocode, then 1,341 explicitly marginal rows, then 2,144 additional rows outside consonants and vowels. The remaining 101,918 rows include 20,627 with unknown marginality. Keep that status as unknown. Use distinct whitespace-delimited labels in each allophone field after dropping the exact NA token. Preserve exact label strings and count repeated tokens only once for the row classification. The source has 726 eligible rows with repeated usable tokens.

| Eligible row classification | Rows |
| --- | ---: |
| Blank field | 0 |
| NA without a usable label | 52,954 |
| Only the row's inventory label | 40,357 |
| One other label | 0 |
| At least two distinct usable labels | 8,607 |

All five categories remain available even where this snapshot has a zero. Row counts retain source-row multiplicity. Inventory counts group rows by InventoryID and use a separate denominator of 3,018 eligible descriptions. Of these, 1,686 contain no usable label, 413 have usable labels that only repeat the respective inventory labels, and 919 have at least one multi-label row. The additional category with at least one single other label and no multi-label row contains zero inventories. The published 1,332 inventories with any usable label include both self-only descriptions and descriptions with a multi-label row.

The report reconciles the ten published source collections. For example, among 203 eligible aa inventories, 145 contain only self labels and 58 have at least one multi-label row. The 389 eligible ea inventories have zero with a usable label in this sample. An unrecognized source code yields an unavailable comparison with no denominator. A repeated inventory label confirms what was entered in a field. Multiple labels in one field alone do not describe the conditions under which they are used. [Published source counts and method](../../pronunciation-research.md#how-much-information-do-inventories-supply)

## Compare coverage under repeated Glottocodes

Of 2,184 eligible Glottocodes, 531 have more than one eligible inventory and those codes cover 1,365 descriptions. Keep each inventory separate when checking whether it contains any usable labels. The 62 groups with labels in every record, the 153 with labels in none and the 316 with mixed reporting add up to 531. The mixed groups contain 396 descriptions with labels and 468 without.

For example, the pinned records under kore1280 include two descriptions with a multi-label row and two without a usable label. This comparison concerns the scope and content of the descriptions. It does not show that they describe identical varieties or disagree about licensing a pronunciation. An unreported field is missing documentation for this comparison. It does not establish a language without variants or processes. [PHOIBLE inventory 1](https://phoible.org/inventories/view/1) · [PHOIBLE inventory 423](https://phoible.org/inventories/view/423)

## Query and replay

Run from the checkout root with Python 3.8 or later. This verifier needs just the pinned phoible.csv. It checks the C01 source and verifier identities, validates PHOIBLE input bytes, reconciles the C01 pronunciation report with the per-source and repeated-code aggregates, and compares the rebuilt report with pronunciation-v1.json byte for byte before printing. Source queries select the exact PHOIBLE source code. Request source and repeated-code reporting separately.

~~~sh
python3 -B docs/project/generator-baselines/PronunciationEvidence/pronunciation_evidence.py --source aa
python3 -B docs/project/generator-baselines/PronunciationEvidence/pronunciation_evidence.py --source ea
python3 -B docs/project/generator-baselines/PronunciationEvidence/pronunciation_evidence.py --repeated-codes
python3 -B docs/project/generator-baselines/PronunciationEvidence/pronunciation_evidence.py .build/inventory-research
python3 -B -O docs/project/generator-baselines/PronunciationEvidence/pronunciation_evidence.py .build/inventory-research
python3 -B -m unittest discover -s docs/project/generator-baselines/PronunciationEvidence -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/PronunciationEvidence -v
~~~

Credit Steven Moran and Daniel McCloy (eds.), *PHOIBLE 2.0* (2019), and the underlying inventory descriptions identified through the release. Keep upstream tables in local build directories. [PHOIBLE](https://phoible.org/) · [PHOIBLE 2.0 release](https://github.com/phoible/dev/releases/tag/v2.0) · [C01 source manifest](../PhonologySources/sources-v1.json)
