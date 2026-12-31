# Step 7.5 · Evidence for vocabulary change

**31 December 2026.** One linguist examined changes in meaning and the survival of older uses. The other examined replacement, new formations and contact. They challenged each other’s proposals with a word surviving only in poetry, a borrowed meaning, a reused compound stem and a later addition to an ancestor. They agreed that coverage depends on the situation in which speakers need an expression. The [proposed procedure](vocabulary-change-generation.md) applies that result.

## What survives when a word is replaced?

Latin *testa* ‘earthen pot’ gained a playful use for the head. Its descendant became the ordinary term in Italian. The older competitor survives as *capo* in expressions such as *mal di capo* and also means ‘chief’. A shift in everyday preference, the loss of a particular use and the disappearance of a word are distinct outcomes. [François, §4.3 and Table 6](https://doi.org/10.1515/zfs-2021-2041)

A community can borrow a meaning while keeping its own word. Polish *mysz* gained the computer sense of English *mouse*. That analysis requires the device, a donor use and contact. A speaker coining a new word independently from material borrowed long ago needs no fresh contact. [Witalisz on semantic loans](https://pbc.up.krakow.pl/Content/5198/Alicja%20Witalisz%2C%20English%20semantic%20loans%20in%20Polish.pdf#page=7) · [WOLD definitions](https://wold.clld.org/terms)

## How many directions can we recover?

[DatSemShift](https://datsemshift.ru/shifts) distinguishes historical changes from related senses recorded together, derivations, borrowing and cognates. The [2024 Lexibank snapshot](https://github.com/lexibank/datsemshift/tree/783be8651466abebeff53b8a7308d807f0e0e9d9) contains 32,031 raw example rows. Of these, 23,595 are labelled polysemy and 370 semantic evolution. Of the latter, 256 have accepted status. We retained the 197 marked forward and reversed the 13 marked backward. The other 46 lack a single direction. This is a conservative test of one evidence type.

In the 210 directional examples, we joined each endpoint to a unique exact source gloss in the mapping table. The numeric IDs in the example file do not reliably match row numbers in that table. We compared the resulting Concepticon IDs to the [1,317 reference IDs](ancestral-roots-research.md#wider-coverage-review).

| Mapping screen | Source in catalogue | Target inside | Target outside | Target unresolved |
| --- | ---: | ---: | ---: | ---: |
| All unique glosses with IDs | 117 | 73 | 24 | 20 |
| Also require mapping certainty field 100 | 92 | 48 | 17 | 27 |

The 73 rows yield 47 distinct directed pairs with different IDs. Their sources cover just 46 catalogue IDs. In example 2310, *food* and *meat* both match. In 22117, Latin *caput* and French *chef* illustrate *head* to *chief*. The target mapping 2930 falls outside the list. A related catalogue prompt may still cover the intended sense. Review exact definitions before adding anything. A mapping score cannot settle an analysis. In example 18049 the target label denotes spruce while the recorded gloss says fir.

These data offer examples for reviewing productive patterns. They are too sparse for an exclusive list of permitted shifts. Neither a shared form in [CLICS](clics-review.md) nor a path through several linked meanings establishes direction. No automatic import or redistribution of examples is proposed.

## Which item should be selected?

Using [WOLD 4.2](https://github.com/lexibank/wold/tree/v4.2), keep the 1,460 core meanings and count distinct language, meaning and word ID triples. The 63,880 links cover 52,844 language–meaning pairs and 57,554 language–word pairs. Of the latter, 5,050 link to several meanings. Of the former, 8,236 link to several words.

Drawing uniformly from all links gives the 15.59% of language–meaning pairs with several words **30.17%** of draws. Select an eligible meaning directly when the event concerns a meaning. Several IDs do not guarantee interchangeable synonyms. The [study of 167 content items](https://doi.org/10.1371/journal.pone.0147924) supports investigating competition where genuine alternatives exist. The [earlier comparison](evolution-research.md#what-the-sources-support) cautions against universal replacement rankings. Leave unknown usage frequency neutral.

## How does dictionary size affect the trial schedule?

Under [R76](requirements.md#approved-scope-from-the-project-owner) the size measure is active lexemes. WOLD word IDs illustrate the difference between words and meanings but lack a direct measure of activity in a fictional stage. Use synthetic counts for this test. Compare the original [Step 7.3](evolution-generation.md#draw-and-apply-changes) fixed mean of three vocabulary opportunities on Moderate with a trial rate of three per 1,000 active lexemes. Use the same scope probabilities. These are illustrative workloads before eligibility checks.

| Active lexemes | Fixed mean | Scaled mean | Local proposals per 100 lexemes, fixed mean | Same, scaled |
| ---: | ---: | ---: | ---: | ---: |
| 500 | 3 | 1.5 | 0.4254 | 0.2127 |
| 1,000 | 3 | 3 | 0.2127 | 0.2127 |
| 1,500 | 3 | 4.5 | 0.1418 | 0.2127 |
| 5,000 | 3 | 15 | 0.0425 | 0.2127 |

Hold the number of meanings at 1,500. With 1,500 active lexemes the scaled mean is 4.5 opportunities. With 3,000 active lexemes it is 9. Adding a sense to an existing word leaves the scale unchanged.

Scaling increases the review workload. It also increases the chance of at least one system-wide vocabulary proposal, from 0.300% to 1.489% at 5,000 meanings under the trial Poisson schedule. One pattern can affect many expressions. These numbers measure neither elapsed time nor a target share of words replaced. The absolute frequency still needs testing.

## Reproduction

Use Python 3.10 or later from the workspace root. Obtain the two [catalogue sources](../../data/common-concepts/README.md#attribution-and-verification) and the [WOLD archive](morphology-research.md#reproduction) as indicated below. The [script](vocabulary-change-research.py) verifies the external input tables. Credit Zalizniak and colleagues, Database of Semantic Shifts (2024), and the [Lexibank conversion, CC BY 4.0](https://doi.org/10.5281/zenodo.11041625).

```sh
mkdir -p .build/vocabulary-change .build/m3-sources .build/morphology-research
curl -fsSL https://codeload.github.com/lexibank/datsemshift/zip/783be8651466abebeff53b8a7308d807f0e0e9d9 -o .build/vocabulary-change/data.zip
curl -fsSL https://raw.githubusercontent.com/concepticon/concepticon-data/v3.5.0/concepticondata/conceptlists/Tadmor-2009-100.tsv -o .build/m3-sources/lj.tsv
curl -fsSL https://raw.githubusercontent.com/intercontinental-dictionary-series/ids/v4.4/cldf/parameters.csv -o .build/m3-sources/ids.csv
curl -fsSL https://codeload.github.com/lexibank/wold/zip/refs/tags/v4.2 -o .build/morphology-research/wold.zip
python3 -B docs/project/vocabulary-change-research.py
```
