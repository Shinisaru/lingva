# Step 6.5 · Evidence for ancestral roots and meanings

**Research, 31 December 2026.** Two linguists compared the vocabulary and word-formation evidence. Both recommend using meanings to check coverage and testing each selected root in a pronounceable word. [Generation proposal](ancestral-roots-generation.md)

## Coverage

The existing [91 everyday meanings](../../data/common-concepts/README.md) help describe people, meet needs, arrange a meeting and hold a conversation. Comparing their Concepticon IDs with the [Leipzig–Jakarta 100](https://github.com/concepticon/concepticon-data/blob/v3.5.0/concepticondata/conceptlists/Tadmor-2009-100.tsv) gives 34 shared IDs, 57 unique to Lingva and 66 unique to the comparative list.

The union of 157 IDs overstates the number of separate needs. For example, comparative ID 2121 covers the arm or hand. Lingva already distinguishes those parts with two prompts. Reviewing overlaps by meaning prevents introducing a third requirement by accident.

[Tadmor, Haspelmath and Taylor](https://benjamins.com/catalog/dia.27.2.04tad) surveyed borrowing in 41 languages. Their [ranking, table 8](https://cdstar.eva.mpg.de/bitstreams/EAEA0-8123-2F91-AFE5-0/Tadmor2009.pdf) also considers age, how widely an item is represented and whether it is built from simpler parts. Use the list to find gaps. It supplies neither a required vocabulary size nor a probability of inheritance for a fictional family.

The first proposal added these eight editorial candidates. The wider review below shows why stopping at 99 would leave important gaps. Each needs its own stable Lingva ID if adopted. The source IDs identify comparative prompts.

| Area | Candidate meanings and Concepticon IDs | Check before including |
| --- | --- | --- |
| Body | eye (1248), mouth (674), blood (946) | A capacity to see or eat alone does not establish a species' anatomy. |
| Environment | rain (658), wind (960), stone or rock (2125), leaf (628) | Allow a community to know something absent from its immediate home. Distinguish a plant leaf from a sheet of material. |
| Knowledge | know (3626) | Check whether knowing a fact, a person and a skill call for different expressions. |

## Wider coverage review

The [IDS v4.4 table](https://github.com/intercontinental-dictionary-series/ids/blob/v4.4/cldf/parameters.csv) contains 1,310 prompts across 22 chapters with 1,308 distinct Concepticon IDs. Combining it with Lingva and Leipzig–Jakarta gives **1,317 distinct comparison IDs** before sense review. Preserve the source rows and their narrower definitions. For example, *tree* appears under both the physical world and cultivation. One ID can serve both checks.

| Candidate list | Distinct IDs | Exact IDS matches | Matches in the [animal chapter](https://ids.clld.org/chapters/3) (96) |
| --- | ---: | ---: | ---: |
| Lingva | 91 | 88 | 0 |
| Lingva plus eight | 99 | 95 | 0 |
| Lingva plus all Leipzig–Jakarta | 157 | 148 | 6 |

An exact match measures alignment. A missing match can reflect a different distinction, as with arm and hand. To check for real gaps, try specific situations. The following 29 comparison IDs are absent from the 99. Even the 157 omit 21 of them. These are editorial tests, with no requirement for each world to adopt the same animals, abilities, technologies or counting system.

| Situation | Missing prompts and comparison IDs |
| --- | --- |
| Notice the sky changing | sun 1343, moon 1313, sky 1732, star 1430, cloud 1489 |
| Count three birds in a tree and find food | tree 906, bird 937, fish 227, three 492, animal 619, seed 714, fruit 1507 |
| Travel on foot and cross water | walk 1443, foot 1301, flowing water 3311, swim 1439, mountain or hill 2118 |
| Make a shelter | wood 1803, cut 1432, tie 1917, build 1840 |
| Describe an injury | bone 1394, head 1256, tooth 1380, finger 1303 |
| Find fuel after rain | ash 646, wet 1726, dry 1398 |
| Compare quantities | many 1198 |

Under [R64](requirements.md#approved-scope-from-the-project-owner), assess the whole catalogue and include all vocabulary applicable to the culture and period. A community that travels by boat can need a richer set of water terms from the outset. A tax collected at a border might first arise in one daughter language. The presence of a prompt in a reference list says nothing about when its meaning entered the fictional world.

## Why the number of roots varies

| Evidence | Implication |
| --- | --- |
| [WALS 129A](https://wals.info/chapter/129) groups 228 of 617 descriptions under one term for hand and arm, including Czech. The other 389 differentiate them. | Keep both prompts available. A shared expression can cover both without forcing the ancestor to draw the English distinction. |
| [WALS 39A](https://wals.info/chapter/39) reports separate inclusive and exclusive forms in 63 of 200 descriptions. Lavukaleve also marks groups of two. | One prompt for “we” can require four forms. The number of independent roots depends on how those forms are built. |
| [WALS 112A](https://wals.info/chapter/112) records a negative affix in 395 of 1,157 descriptions. | A grammar rule can express statement negation. Check negative replies separately. |
| [WALS 20, example 2](https://wals.info/chapter/20) shows Modern Hebrew *šamar-ti* and *ʔe-šmor*. The consonants recur while vowels and affixes vary. | Test a root within an actual word. A root consisting of separated consonants need never stand alone. |

The WALS features use different samples. Use the contrasts as test cases. The counts do not establish joint sampling weights or the features of any particular ancestor.

## Evidence for related meanings

The [CLICS⁴ review](clics-review.md) screens the approved catalogue and checks sources for selected cases.

[CLICS](https://clics.clld.org/) records cases in which the same form covers several meanings, including accidental matches. In the [network example by Rzymski and colleagues](https://www.nature.com/articles/s41597-019-0341-x), hand connects to both arm and five. Evidence for two separate pairs does not establish a single term for all three.

Before offering an automatic grouping, check the exact senses and the language-specific analysis. Compare only varieties with evidence for all the relevant meanings, retain the number of independent families and inspect borrowing, shared inflection and accidental matches. Prefer reviewed examples of the entire grouping. Without such evidence, keep the senses independently expressible and allow author changes. A shared modern form alone establishes neither a common ancestral root nor the direction of a meaning change.

See the separate [root-length audit](root-length-research.md) for what happens after the independent bases have been identified.

## Reproduction

Follow the [M3 data instructions and attribution](../../data/common-concepts/README.md#attribution-and-verification). Save the [pinned WALS values](https://raw.githubusercontent.com/cldf-datasets/wals/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd/cldf/values.csv) as `.build/inventory-research/pinned-values.csv`. See the [WALS source and attribution](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd). From the workspace root run

```sh
python3 -B data/common-concepts/validate.py .build/m3-sources
python3 -B docs/project/ancestral-roots-research.py
```

The [comparison](ancestral-roots-research.py) checks source digests, counts exact ID matches, checks that the eight candidates and the broad arm/hand prompt occur only in the comparative list, audits the IDS overlaps and scenario gaps, and counts WALS codes once per language and feature. The choice of examples and the assessment of overlap require editorial judgement.
