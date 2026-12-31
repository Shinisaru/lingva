# Step 7.6 · Evidence for historical changes in morphology

**Research, 31 December 2026.** One linguist examined inflection and changes by analogy. The other examined word formation and how expressions acquire grammatical functions. They compared a single reinterpreted word with a reusable pattern and challenged the effect of adding thousands of names to a branch. Both recommend scheduling morphology by branch intensity. Lexical membership matters when choosing an eligible word. The number of entries alone gives little reason to change a tense system. See the [generation proposal](morphology-change-generation.md).

## Can a word move away from the dominant pattern?

Yes. [Cuskley and colleagues](https://doi.org/10.1371/journal.pone.0102882) found shifts in both directions in American English simple past forms. The preference moved from *smelt* towards *smelled* and from *lighted* towards *lit*. The study’s term “active” describes variation in its sample. R76 counts lexemes in current use irrespective of variation.

We compared the irregular share in the first and last decades in [File S3](https://doi.org/10.1371/journal.pone.0102882.s003), covering the 1830s through 1980s. Of 5,789 root labels, 1,352 had numeric shares in all 16 decades. For *smell* the share went from 91.3% to 2.3%. For *light* it went from 31.8% to 87.8%.

| Required observations | Roots | Rise of at least 50 percentage points | Fall of at least 50 percentage points |
| --- | ---: | --- | --- |
| Every decade | 1,352 | light, quit | smell, spill |
| Both endpoints, gaps allowed | 1,672 | light, quit, wed | smell, spill |

We treated a hash mark as missing. For example, *spell* has no numeric initial share. Lowering the threshold to 25 points also includes *dwell* on the falling side in both samples and *sneak* on the rising side in the larger one. This endpoint test differs from the authors’ classification of six major transitions. The cutoffs are sensitivity checks. The corpus cannot establish a universal rate or show that every competing form disappeared.

[Experiments with invented Dutch verbs](https://doi.org/10.1515/flih.2014.005) found one dominant pattern and differences in how readily speakers extended several minority patterns. Test the ability to form a new word independently from the number of old words showing the pattern.

## Can one part of a word gain a new function?

Dutch *boer* means farmer. In compounds such as *krantenboer* it can instead identify the seller of newspapers. This supports a meaning restricted to a particular compound pattern. A changed interpretation of one word, extension to new compounds and a changed meaning of the independent noun can each have a separate history. [Reinterpretation, §9.3](https://pure.uva.nl/ws/files/61405154/Chapter_9.pdf#page=5)

A marker can also arrive through contact. [Seifart](https://dare.uva.nl/id/5b4c8ba8-711b-405b-8177-e416e0bcc438) distinguishes direct transfer of an affix from recognizing and reusing a pattern in previously borrowed words. Test both routes with separate timing and donor requirements.

## Does a required marker have to become an affix?

We compared the changes in attachment and in how obligatory a marker is for the 992 paths in [MAGRAM](https://github.com/cldf-datasets/magram/tree/50b8ecc53a9c2c4ba5e1c02d6d068458280601ed/cldf). Match the change flags for bondedness and paradigmatic variability by construction ID.

| Attachment changed | Obligatoriness unchanged | Obligatoriness changed |
| --- | ---: | ---: |
| No | 518 | 230 |
| Yes | 105 | 139 |

Of 15 constructions labelled exactly `Gram: FUTURE`, the target is classified as a lexical root or free form in nine and an affix in six. Records 215 and 637 both start with a source glossed “go” and end at general obligatoriness. In Even (215) the result is an affix with a change in attachment and no recorded change in phonetic reduction. In Virgin Islands Dutch Creole (637) the result is free with reduction and no change in attachment. These are database classifications. They supply neither a mandatory sequence of stages nor independent probabilities for a fictional branch.

## When two forms coincide, what remains?

[WALS 28](https://wals.info/chapter/28) reports that Central Yup’ik distinguishes two cases in the singular while they share forms in the dual and plural. [WALS 29](https://wals.info/chapter/29) describes German *machen* for both first and third person plural, alongside distinct singular forms.

Match features 28A and 29A by language ID. Exclude value 1 in either feature to compare systems with sufficient marking. Treat 28A values 2 and 3 and 29A value 2 as shared forms. Of 53 records, 18 show sharing in neither domain, 14 in case alone, six in verbal subject marking alone and 15 in both. These observations test possible outcomes. They cannot establish which system changed first. Preserve grammatical distinctions and check remaining agreement and syntax separately when endings merge.

## Reproduction

Run the [research script](morphology-change-research.py) from the workspace with Python 3.10 or later. It checks input hashes, reads the published root table and the pinned MAGRAM tables, and reuses the [category comparison loader](category-selection-research.py). The earlier [Step 7.3 analysis](evolution-research.md#do-different-effects-always-travel-together) covers other pairs of MAGRAM change flags.

```sh
mkdir -p .build/morphology-change .build/evolution-research .build/inventory-research
curl -fsSL 'https://journals.plos.org/plosone/article/file?type=supplementary&id=10.1371/journal.pone.0102882.s003' -o .build/morphology-change/roots
curl -fsSL https://codeload.github.com/cldf-datasets/magram/zip/50b8ecc53a9c2c4ba5e1c02d6d068458280601ed -o .build/evolution-research/magram.zip
curl -fsSL https://raw.githubusercontent.com/cldf-datasets/wals/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd/cldf/values.csv -o .build/inventory-research/pinned-values.csv
python3 -B docs/project/morphology-change-research.py
```
