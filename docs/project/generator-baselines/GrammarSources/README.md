# C01 grammar source baseline

The [version 1 manifest](sources-v1.json) pins the WALS and Grambank tables and the released scripts used in the morphology, category-selection and syntax studies. The verifier traces those scripts' own selectors, joins and family comparisons using the verified inputs. The morphology grammar audit runs through its original scalar-loss comparison. The separate WOLD and M3 portion of the morphology script runs in the full research replay. [C01 and C04 scope](../../generator-delivery-plan.md#c01c04-and-k01k05--evidence-and-model-support)

WALS uses the snapshot at `81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd`. Credit Dryer and Haspelmath (eds.), *The World Atlas of Language Structures Online*, and the authors named in each chapter. Grambank uses release v1.0.3. The manifest links the release, original table paths and question identifiers for attribution. [WALS snapshot and attribution](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) · [Grambank v1.0.3 release and attribution](https://github.com/grambank/grambank/tree/v1.0.3)

## Observation and holdout frames

| Source | Selected features | Observations across the three studies, deduplicated | Source language IDs | Effective groups |
| --- | ---: | ---: | ---: | ---: |
| WALS | 56 | 29,499 | 1,972 | 238 |
| Grambank | 44 | 101,519 | 2,465 | 316 |

Each join uses `Language_ID` within one source. Keep WALS and Grambank identities separate, including where registry records share Glottocodes. WALS holdouts use its literal `Family` field. Grambank uses `Family_level_ID` where supplied and `Language_level_ID` otherwise. The selected Grambank union includes 101 fallback IDs. A fallback key is a group assignment. Row joins continue to use source language IDs.

- Grambank's selected observations include 51,781 explicit zeroes, 33,287 positive answers and 16,451 explicit question marks. A question mark enters a raw row intersection and is excluded from known profiles. A missing row stays outside the intersection. Across the 44 selected features and the full 2,467-ID registry there are 7,029 missing cells. For example, GB044 and GB318 intersect at 2,135 rows, of which 1,967 have two known answers.
- WALS interpretation uses the chapter's own codes. The morphology comparison checks the published absence codes `33A-9` and `34A-1` on 220 joined rows. The category study also preserves its feature-specific absence handling for tense/aspect and evidentiality. For WALS 81A, “no dominant order” is a recorded category. A missing observation stays separate. [Morphology study](../../morphology-research.md) · [Category-selection study](../../category-selection-research.md) · [Syntax study](../../syntax-research.md)
- The WALS morphology holdout retains 457 directional rows from the 892 joined 33A/69A rows, across 105 families. Its published loss is scalar for the suffix outcome. The category and syntax comparisons use the published summed squared error across outcome categories. Their family weighting applies to the eligible rows before conditioning. Directional syntax comparisons retain codes 1 and 2. Matched comparisons restrict all three features before projecting either predictor. The matched possessor, demonstrative and numeral samples contain 797, 865 and 882 records respectively.

These are descriptive samples and exploratory predictions. Conditions, recommended forms and generation weights require their own evidence.

## Offline verification

Use the four cached WALS and Grambank paths in the manifest. Run from the checkout root with Python 3.10 or later as required by the released studies. The exact transcript and both validation modes were verified with Python 3.14.8.

```sh
python3 -B docs/project/generator-baselines/GrammarSources/verify.py
python3 -B -O docs/project/generator-baselines/GrammarSources/verify.py
python3 -B -m unittest discover -s docs/project/generator-baselines/GrammarSources -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/GrammarSources -v
python3 -B docs/project/morphology-research.py
python3 -B docs/project/category-selection-research.py
python3 -B docs/project/syntax-research.py
python3 -B docs/project/check-generator-roadmap.py
```

The verifier checks the released script bytes and grammar input bytes. In private execution namespaces it traces the original grammar audits, excluding the separate WOLD/M3 and existing Swift catalogue audit. It writes one JSON report after successful verification. On failure it returns a diagnostic. The full research replays above retain their original WOLD and M3 input dependencies. Keep all upstream data and generated evidence in the local build directories.

## Provenance

The manifest pins complete selected source records, family assignments, exact join rows, and eligible holdout assignments including the predictor/outcome actually scored. Each record-stream digest uses compact UTF-8 JSON arrays, each followed by LF. Selections sort by source, feature, and language, with all original field strings sorted by field name. Family assignments sort by source language ID and include source, grouping field and group value. Each join retains its input feature order, and holdouts retain comparison call order. Rows within each join or holdout sort by language ID. Report digests use sorted-key compact JSON. The audit transcript digest hashes the published grammar output as UTF-8.
