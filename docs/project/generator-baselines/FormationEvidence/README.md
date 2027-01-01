# Word-formation evidence

This offline C04 baseline replays the lexical part of the [published morphology study](../../morphology-research.md) against the frozen [C01 catalogue](../C01/README.md) and [applicability baseline](../ApplicabilityEvidence/README.md). It documents expressions already recorded in WOLD. Those observations can inform the evidence considered when completing an existing ancestor under [R65](../../requirements.md#approved-scope-from-the-project-owner). Applicability, productive rule checks and preservation of established history still require independent evidence. [D101 and D102](../../architecture.md#decision-register).

## What counts

A vocabulary–word pair uses `Language_ID` and `Word_ID` once across the sample. A word–prompt record also identifies the WOLD source prompt. One word can answer several prompts. A vocabulary–prompt cell contains all recorded alternatives for that prompt in that vocabulary. Vocabulary–comparison pairs replace the source prompt with its exact C01 comparison ID and can therefore collapse distinct source prompts. There are 41 WOLD source vocabularies in 24 recorded families. WOLD codes some entries as phrasal. A source-recorded phrase counts as one alternative in its cell.

| Scope | Word–prompt records | Vocabulary–word pairs | Source prompts | Vocabulary–prompt cells | C01 IDs | Vocabulary–C01 pairs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| All WOLD records | 64,289 | 57,926 | 1,814 | 53,219 | 1,280 | 47,155 |
| Exact C01 overlap, all records | 57,095 | 51,862 | 1,281 | 47,176 | 1,280 | 47,155 |
| Exact overlap, known analysis | 57,091 | 51,858 | 1,281 | 47,174 | 1,280 | 47,153 |
| Exact overlap, known analysis and code 5 | 42,030 | 37,893 | 1,281 | 36,530 | 1,280 | 36,513 |

The 37 C01 IDs outside the overlap have no exact joined WOLD prompt. Dinner `5-44` and supper `5-45` both map to C01 `1833`. They contribute 27 and 35 recorded alternatives over 25 and 30 source vocabularies respectively. The report keeps their counts and distributions separate. The Hup example in the applicability baseline also shows why the same vocabulary–word ID can contribute separate records.

The source labels distinguish unanalyzable, semi-analyzable, derived, compound and phrasal analyses. Four WOLD vocabulary–word pairs have blank analysis fields. They count as `unknown` in the recorded sample. Only the five known labels enter the share calculations. The strict comparison retains known labels with the exact code `5. no evidence for borrowing`. This is a documentation filter. It cannot establish inheritance, and a recorded derivative or compound can survive after its pattern stops being productive. [WOLD coding guide](https://wold.clld.org/terms).

## Alternatives and weighting

| WOLD prompt | WOLD ID → C01 ID | Vocabularies | Unanalyzed | Partly analyzable | Derived | Compound | Phrase |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fire | `1-81` → `221` | 41 | 41 | 0 | 0 | 1 | 0 |
| Firewood | `1-88` → `10` | 40 | 30 | 2 | 2 | 6 | 2 |
| Fisher, occupation | `20-51` → `1858` | 33 | 7 | 1 | 19 | 11 | 4 |
| Teacher | `17-27` → `1038` | 41 | 33 | 1 | 19 | 5 | 2 |

A word-count share gives every eligible word–prompt record equal weight. For the equal-cell share, divide one vote in each eligible vocabulary–prompt cell across its distinct recorded alternatives and average the cell fractions. Both outputs are exact rational strings. These descriptive shares apply no family weighting. The existing held-family and local-adjustment comparisons remain in the published study.

- In Japanese firewood, one unanalyzed and one compound alternative give `1/2` each. Both survive code 5. Romanian firewood contributes one phrasal alternative, with a full cell vote for phrase. Overall, the firewood compound share is `1/7` by words and `11/80` by equal cells. [Romanian WOLD record](https://wold.clld.org/word/74318482565876).
- Malagasy fisher gives `3/4` of its vote to derived and `1/4` to partly analyzable. The two Japanese fisher alternatives give one derived vote in the known-label sample and no eligible cell in the strict view. For the prompt overall, derived is `19/42` by words and `5/11` by equal cells.
- Indonesian fire retains its single unanalyzed vote after code 5 reduces its two eligible alternatives to one. The fire prompt has a supported zero for derived. Mapudungun `6-41` contributes one blank record and no analyzed vote. Teacher derived is `19/60` by words and `57/164` by equal cells. With code 5 those become `18/29` and `23/36`.

An observed zero has a positive eligible denominator. Empty analyzed cells report `no_eligible_cells` with null shares. The query also distinguishes a known WOLD prompt outside the C01 overlap from an unknown WOLD ID. The data contain no prompt in the overlap wholly without support in either analyzed cohort. These samples give no restriction on possible formations, no estimate of productive rule success and no production rates.

## Offline replay

Use Python 3.10 or later from the checkout root with the documented [C01 inputs](../C01/README.md) and the [pinned WOLD archive](../../morphology-research.md#reproduction). The checker verifies C01, applicability, and all three WOLD member hashes. It reconciles the exact prompt-to-comparison joins and per-prompt record counts against applicability and compares the rebuilt report byte for byte. The full report stores the highlighted profiles, a digest over all prompt profiles and the exact cell controls. The query takes a WOLD source prompt ID as written, including a zero-padded suffix such as `12-01`.

```sh
python3 -B docs/project/generator-baselines/FormationEvidence/formation.py
python3 -BO docs/project/generator-baselines/FormationEvidence/formation.py --prompt 1-88
python3 -B -m unittest discover -s docs/project/generator-baselines/FormationEvidence
python3 -BO -m unittest discover -s docs/project/generator-baselines/FormationEvidence
```

The versioned table contains derived counts, aggregate shares and identifiers for scope and traceability. The upstream tables and lexical forms stay in the local cache. WOLD attribution goes to Martin Haspelmath and Uri Tadmor, eds. (2009), *World Loanword Database*, Leipzig, Max Planck Institute for Evolutionary Anthropology, and the individual vocabulary contributors. [WOLD CLDF 4.2](https://zenodo.org/records/21415389) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) · [C01 source attribution](../C01/sources-v1.json).
