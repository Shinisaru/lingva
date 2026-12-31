# C01 phonology source baseline

The [version 1 manifest](sources-v1.json) records the inputs and descriptive controls for the existing phonotactics, stress and tone, and pronunciation studies. It reuses the [SoundSources pins and verifier](../SoundSources/README.md) for the frozen WALS and PHOIBLE snapshots and pins Phonotacticon 1.0 separately. Keep the samples under their original denominators. [C01 and C02 delivery scope](../../generator-delivery-plan.md#c01c04-and-k01k05--evidence-and-model-support)

## WALS phonotactics and prosody

The seven features use WALS language IDs. Their union has 862 IDs and 3,401 observations in a registry of 3,573 IDs. A feature's missing rows are counted within both the union and the registry.

| Pairwise join | Matched | Left only | Right only |
| --- | ---: | ---: | ---: |
| 1A consonant inventory bands and 12A syllable structure | 482 | 81 | 4 |
| 12A syllable structure and 13A tone | 472 | 14 | 55 |
| 13A tone and 14A fixed stress locations | 201 | 326 | 301 |

The genus sensitivity samples remain the 315 genera of the matched 1A/12A rows and the 335 genera of the full 13A sample. Size bands and syllable structure classifications describe possibilities. A cluster frequency would require word-level evidence.

For 13A, the explicit no-tone code accounts for 307 of 527 observations. For 14A, the 220 nonfixed records describe placement. The 261 records in 16A's no-weight category combine unknown weight and absence of an effect in the study interpretation. For 17A, 37 undetermined records and 98 records without rhythmic stress have separate codes. Word stress and rhythmic alternation require separate evidence. [Phonotactics study](../../phonotactics-research.md) · [Stress and tone study](../../stress-tone-research.md) · [WALS snapshot and chapter attribution](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd)

## Phonotacticon constituent lists

The pinned Phonotacticon 1.0 file has 516 logical CSV records with distinct Glottocodes in this release. Treat them as a separate Eurasian sample. The literal missing marker `?` occurs in 82 onset, 59 nucleus and 84 coda fields. Blank fields have a separate count. The literal `#` in a supplied list represents an empty option.

The margin table uses the 432 records with all three parts supplied. The `pl` and `lp` controls use the subset of 402 with both `p` and `l` explicitly present. Counts use literal space-delimited tokens and preserve order and position. Bracketed and class expressions stay literal. Check the original descriptive analysis before using a list as a generation constraint. [Phonotacticon 1.0 and data attribution](https://zenodo.org/records/10623743) · [Joo and Hsu (2025)](https://doi.org/10.1515/lingty-2023-0094)

## PHOIBLE allophone reporting

The study filters the 105,467 raw rows in sequence. It removes 64 uncoded rows, then 1,341 explicitly marginal rows, then 2,144 additional rows outside consonants and vowels. The 101,918 eligible raw rows retain 20,627 with unknown marginality and the five identical repeated rows in the source.

Count distinct space-delimited labels per row after removing `NA`. The 3,018 eligible inventories cover 2,184 Glottocodes. Of these inventories, 1,332 report at least one usable label and 919 have at least one row with multiple distinct labels. For 316 of 531 repeated Glottocodes, reporting differs between records. The verifier also records 52,954 eligible `NA`-only fields, 40,357 rows reporting just the inventory label, and 726 rows with repeated usable label tokens. Blank and `NA`-only fields have separate counts.

These are reporting measures. Conditioning, environment, optionality and frequency require evidence from descriptive sources. [Pronunciation study](../../pronunciation-research.md) · [Moran and McCloy, PHOIBLE 2.0](https://github.com/phoible/dev/releases/tag/v2.0)

## Offline verification

Use Python 3.8 or later. Provide the four SoundSources CSVs under the first directory and the pinned `Phonotacticon1_0.csv` under the second. Both directory arguments have the defaults shown below.

```sh
python3 -B docs/project/generator-baselines/PhonologySources/verify.py .build/inventory-research .build/phonotactics-research
python3 -B -O docs/project/generator-baselines/PhonologySources/verify.py .build/inventory-research .build/phonotactics-research
python3 -B -m unittest discover -s docs/project/generator-baselines/PhonologySources -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/PhonologySources -v
python3 -B docs/project/phonotactics-research.py .build/inventory-research .build/phonotactics-research
python3 -B docs/project/stress-tone-research.py .build/inventory-research
python3 -B docs/project/pronunciation-research.py .build/inventory-research/phoible.csv
```

The verifier checks both frozen SoundSources dependencies, all input bytes and the study expectations. It writes one JSON report on success and exits with a diagnostic on failure. The three provenance digests hash compact UTF-8 JSON arrays, each followed by LF.

- WALS uses `[feature, Language_ID, Code_ID, Parent_ID]` sorted lexicographically by feature then language ID.
- Phonotacticon uses `[Glottocode, [[field, original value], ...]]` sorted by Glottocode, with the full field list sorted by field name.
- PHOIBLE uses `[InventoryID, Glottocode, Source, SegmentClass, Marginal, Phoneme, Allophones]` for every eligible raw row. Sort these tuples lexicographically and keep repeated rows and original field strings.

Keep the upstream CSVs and generated evidence in the local build directories.
