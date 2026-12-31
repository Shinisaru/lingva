# CLICS semantic links

This offline baseline replays the [Step 6.5 linguistic review](../../clics-review.md) under [R63](../../requirements.md#approved-scope-from-the-project-owner) and [D99](../../architecture.md#decision-register). [The frozen report](results-v1.json) keeps the eight individually reviewed pairs separate from the catalogue screen. Each pair retains both Concepticon comparison IDs and its CLICS pair ID. The result gives source IDs, derived counts and comparisons. Refer to the pinned local inputs for the actual forms, source labels and transcriptions.

## Coverage and direct evidence

The [C01 manifest](../C01/sources-v1.json) fixes the catalogue names, identities and input hashes. Of 1,317 C01 IDs, 1,261 match the 1,730 IDs in the CLICS concept table through exact numeric IDs. Coverage is unknown for the other 56 C01 IDs. Within the overlap, 34,509 published pairs link 121,843 form pairs, with identical ordered segment transcriptions in each link. The literal `Form` fields differ in 8,670 links. After the direct screen, 1,674 concept pairs have matches in zero recorded families, 26,840 in one and 5,995 in two or more.

A direct form has a nonempty `Local_ID` and an empty `ConceptInSource`. The denominator counts source varieties with at least one such form for each ID. A direct match requires a published link within one variety, two direct forms with distinct local source item IDs, and equal nonempty ordered segment transcriptions. Count each variety once. Counts of linked form pairs, variety-local source items, contribution datasets, source varieties, recorded Glottocodes and families are separate. If multiple descriptions share a Glottocode, each variety contributes to the variety count but the code counts once. Family and dataset counts describe the sample and give no measure of historical independence.

| Reviewed meanings | Concepticon IDs | CLICS pair | Published form pairs / varieties | Direct matches / covered varieties | Direct matching Glottocodes / families |
| --- | --- | ---: | ---: | ---: | ---: |
| Arm and hand | 1673, 1277 | 15853 | 596 / 536 | 217 / 944 | 176 / 47 |
| Hand and five | 1277, 493 | 16058 | 112 / 110 | 110 / 2,060 | 71 / 6 |
| Arm and five | 1673, 493 | 15854 | 13 / 13 | 13 / 1,016 | 11 / 2 |
| Wood and tree | 1803, 906 | 2308 | 323 / 319 | 319 / 1,012 | 256 / 58 |
| Forest and wood | 420, 1803 | 2195 | 22 / 22 | 22 / 703 | 20 / 8 |
| Forest and tree | 420, 906 | 2197 | 27 / 27 | 27 / 1,536 | 23 / 11 |
| Moon and month | 1313, 1370 | 2886 | 433 / 430 | 430 / 688 | 319 / 60 |
| Face and hundred | 1560, 1634 | 14520 | 6 / 6 | 6 / 868 | 6 / 1 |

A covered variety without a direct match has no qualifying published link. Its direct forms for both meanings establish coverage even if some other form links fail the screen. A pair with no published edge and a pair with an ID outside the CLICS concept table have different source statuses. Neither supplies evidence that speakers distinguish the meanings. The published binary values are excluded from coverage and match counts.

## Linguistic controls

- Hawaiian varieties `6` (WOLD) and `202` (IDS) both match moon and month. They are two descriptions of `hawa1245`. Dictionary evidence supports a related single expression in this setting. [Hawaiian dictionary entry for mahina](https://wehe.hilo.hawaii.edu/?q=mahina).
- Turkish variety `300` supplies one of the six face/hundred matches. All six matching varieties fall in one recorded family. The Turkish example has a published homonym analysis. Identical segments and separate source prompts alone give insufficient evidence for lexical identity. [Sultanzade's analysis, p. 191](https://www.tdkbelleten.gov.tr/tam-metin-pdf/1041/tur#page=27).
- Xuzhang variety `407` has two published arm/hand links involving the broader prompt. Rows `407-arm-1` and `407-hand-1` use the same local item ID. The separate `-2` rows cover both meanings and have different segments. Czech `279` instead has a direct segment match with distinct local items. [Published arm/hand edge](https://clics.clld.org/edges/1673-1277), [WALS 129 discussion](https://wals.info/chapter/129).
- Hawaiian `6` has direct links between each of arm, hand and five. The original source values group arm and hand and distinguish five. Dictionary and historical evidence require separate interpretation even when all three pairwise links are present. No link licenses transitive grouping or shared ancestry. [Hawaiian dictionary entry for lima](https://wehe.hilo.hawaii.edu/?l=&q=lima), [comparative evidence](https://acd.clld.org/cognatesets/30365).
- Hawaiian `202` wood/tree pair `2308` provides the selected conflict control. Value rows `2308-clics4-202` and `2308-202` give 1 and 0, respectively. The positive link has a direct witness in `202-tree-1` and `202-wood-1`. The same variety has four separately recorded direct forest forms and no published forest link with either tree or wood. Its recorded alternatives include a longer expression. The exact link screen supplies no prohibition against a related local expression. [Hawaiian dictionary entry for lāʻau](https://wehe.hilo.hawaii.edu/?q=l%C4%81%CA%BBau), [pinned CLICS tables](https://github.com/clics/clics4/tree/1ddece619d026d7fc11a4dcab3fa71ecd059efe7/cldf).

The full screen provides candidates for review. Each proposed grouping still needs evidence for the intended senses and context. Shared pronunciation can arise from several linguistic histories, and historical or lexical identity requires separate evidence. The reported fractions supply no generation weights.

## Offline replay

Run from the checkout root with Python 3.10 or later. Prepare the [C01 inputs](../C01/README.md) and five [pinned CLICS inputs](../../clics-review.md#reproduction) in `.build/clics-review/`. The frozen report pins all five files, with CRLF normalized to LF for `languages.csv` as in the published script. The command checks C01 and CLICS provenance and compares the rebuilt report byte for byte before returning any result. A pair query accepts two distinct canonical positive decimal IDs in either order. The query statuses distinguish a reviewed pair, a mechanically screened candidate, no published pair within the overlap, unknown CLICS coverage and an ID outside C01.

```sh
python3 -B docs/project/generator-baselines/SemanticLinks/links.py
python3 -BO docs/project/generator-baselines/SemanticLinks/links.py --pair 906 1803
python3 -B -m unittest discover -s docs/project/generator-baselines/SemanticLinks
python3 -BO -m unittest discover -s docs/project/generator-baselines/SemanticLinks
python3 -B docs/project/clics-review.py
```

Credit to Annika Tjuka, Robert Forkel, Christoph Rzymski and Johann-Mattis List for CLICS⁴ v1.0, and to its source contributors. The release identifies contribution datasets separately in `languages.csv`. The C01 manifest and [attribution index](../../../../data/common-concepts/sources.json) credit the comparison inventories. [CLICS v1.0 release and citation](https://zenodo.org/records/19608447).
