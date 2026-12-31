# C01 sound source baseline

The [version 1 manifest](sources-v1.json) pins the WALS snapshot and PHOIBLE 2.0 CSV bytes used in the existing sound studies. It records source release links, attribution, identity fields and verified sample summaries for C01. The WALS codes table supplies category identities for the same snapshot. The inventory and diphthong studies supply the counting rules. [C01 and C02 delivery scope](../../generator-delivery-plan.md#c01c04-and-k01k05--evidence-and-model-support) · [Sound inventory study](../../sound-inventory-research.md) · [Diphthong inventory study](../../diphthong-inventory-research.md)

WALS uses the snapshot at `81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd`. Credit Dryer and Haspelmath (eds.), *The World Atlas of Language Structures Online*, and the authors named in the linked chapters. PHOIBLE uses the 2.0 release edited by Steven Moran and Daniel McCloy (2019). [WALS snapshot and attribution](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) · [PHOIBLE 2.0 release](https://github.com/phoible/dev/releases/tag/v2.0)

## Samples and scope

- **WALS** uses `Language_ID` as the observation unit. The eight sound features cover 628 IDs and 4,120 observations in a registry of 3,573 IDs. Seven study IDs lack a Glottocode, and the 621 coded IDs cover 618 Glottocodes. Join features by WALS language ID and use the denominator for each join. The 1A and 2A size-band join has 560 matched records. The 4A and 11A sensitivity calculations give each genus equal total weight within its own survey.
- **PHOIBLE** uses `InventoryID` as the description unit. Of 105,467 rows in 3,020 inventories, 64 rows belong to two inventories without a Glottocode. The other 3,018 inventories cover 2,184 codes, 531 of which have multiple inventories. The source has five identical repeated label rows. Keep their row multiplicity in source totals and count each qualifying label once per inventory. Use Glottocode for the study's equal-code sensitivity calculations.
- The PHOIBLE exact pair checks use consonant and vowel labels in coded inventories and remove entries explicitly marked `Marginal=TRUE`. The historical filter keeps `Marginal=NA` rows with their unknown marginality. The five-quality vowel-length check additionally restricts the vowel set to the five exact base qualities and their long counterparts. The separate four-consonant example uses all inventories, including uncoded and marginal records. These co-occurrences describe membership in an inventory.

### Observed absence and missing data

WALS chapter codes carry the explicit observations. A language ID without a row for a feature is missing for that feature. The registry and the eight-feature cohort are separate frames.

| WALS feature | Observed | Explicit absence code and count | Missing in study cohort |
| --- | ---: | --- | ---: |
| 4A voicing contrast | 567 | 4A-1, 182 | 61 |
| 10A vowel nasalization contrast | 244 | 10A-2, 180 | 384 |
| 11A front rounded vowels | 562 | 11A-1, 525 | 66 |
| 19A selected consonant classes | 567 | 19A-1, 449 | 61 |

The PHOIBLE diphthong proxy counts ordered pairs of two different IPA vowel base letters in vowel entries after applying the study filters. Among 3,018 coded inventories, 321 have qualifying entries and 2,697 have zero matches. Of 243 codes with a positive inventory, 76 also have a zero. Interpret a zero as zero qualifying entries in that description under the proxy. The author's choice of absence is a separate input.

The positive base-pair counts are 86 for 1–2, 133 for 3–5 and 102 for 6 or more. The verifier retains the exact-label, limited-mark-stripping and marginal-entry sensitivity counts as well. The studies use size bands, transcription-dependent labels and convenience samples. Keep pairwise, whole-set and endpoint evidence in their own denominators. Use these distributions as descriptive controls for later calibration.

## Offline verification

Use Python 3.8 or later. Put `values.csv`, `languages.csv`, `codes.csv` and `phoible.csv` in the local research folder. The source table links and exact hashes are in the manifest.

```sh
python3 -B docs/project/generator-baselines/SoundSources/verify.py .build/inventory-research
python3 -B -O docs/project/generator-baselines/SoundSources/verify.py .build/inventory-research
python3 -B -m unittest discover -s docs/project/generator-baselines/SoundSources -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/SoundSources -v
python3 -B docs/project/sound-inventory-research.py .build/inventory-research
python3 -B docs/project/diphthong-inventory-research.py .build/inventory-research/phoible.csv
```

The verifier checks raw bytes, row identities, WALS language and code links, PHOIBLE inventory provenance and study summaries. It writes one JSON report on success and exits with a diagnostic on failure. The observation digest uses compact UTF-8 JSON arrays, each followed by LF. WALS arrays are `[feature, Language_ID, Code_ID, Parent_ID]` ordered lexicographically by feature then language ID. PHOIBLE inventory arrays are `[InventoryID, Glottocode, Source]` ordered by numerical inventory ID, with each ID retained as a string. The source pins cover the full upstream bytes. Keep the CSVs and generated evidence in the local build directory.
