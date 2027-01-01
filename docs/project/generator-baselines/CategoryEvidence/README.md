# Category selection evidence

This bounded C04 reference replays the [Step 6.7 study](../../category-selection-research.md) using the reviewed [GrammarSources manifest](../GrammarSources/sources-v1.json). [The frozen report](categories-v1.json) covers the released two-, three- and four-feature joins, 15 family comparisons and coverage across the 23 selected WALS and 18 selected Grambank features. It describes survey observations under their own eligibility rules. Selecting categories for an actual stage requires evidence of the local distinctions, constructions and controller relationships described in [Step 6.7](../../category-selection.md).

## Coverage and family comparisons

WALS and Grambank use separate registry IDs and feature definitions. WALS has 3,573 registry IDs, 1,419 with a partial record and 39 with all 23 answers. Grambank has 2,467 registry IDs, 344 with partial records and 2,116 with all 18 rows. Only 530 of those have all 18 known codes. Grambank `?` is a recorded unknown, `0` is explicit absence and `1` is presence under the question. A missing row is outside the joint observation denominator. The report's registry masks follow the released feature order. A `1` in a mask means a row is observed, including one with a coded unknown. The reported code distributions use literal source axes, and a known combination absent from the sparse counts has a sample count of zero in that supported profile.

For each eligible comparison, the published holdout puts all records from one source family on the same side of the split. WALS uses literal family labels, and Grambank uses `Family_level_ID` with `Language_level_ID` as fallback. Each training family gets one total vote before conditioning. An unseen predictor falls back to the overall distribution. Squared probability error is summed across outcome classes and averaged within each held-out family, then across families. The report links each released score to the exact eligible records and grouping digests. The displayed losses retain the original printed precision. These exploratory scores supply no generator weights.

| WALS frame | Joint rows | Eligible for comparison | Families |
| --- | ---: | ---: | ---: |
| 39A / 40A, all observed | 200 | 200 | 103 |
| 39A / 40A, with person marking in the surveyed position | 200 | 130 | 78 |
| 98A / 100A, all observed | 188 | 188 | 95 |
| 98A / 100A, with verbal person marking | 188 | 142 | 79 |
| 77A / 78A, both present | 418 | 237 | 70 |

- The clusivity comparison contrasts independent pronouns with the specific verbal person position in WALS 40A. Consistent auxiliary-only marking is outside that survey position. Ainu `ain` is coded `5/5`. Araona `ana` is `5/1` and belongs to the full frame. Outcome code 1 excludes it from the person-marking frame. Among 63 descriptions with both inclusive and exclusive pronouns, 28 have both in the surveyed verb position and 27 have no person marking there. [WALS 39](https://wals.info/chapter/39) · [WALS 40](https://wals.info/chapter/40).
- Full noun phrase alignment and verbal person alignment use different constructions. Hanis `coo` shows ergative full noun phrases and accusative verbal marking (`4/2`), while Lak `lak` is ergative in both (`4/3`). Araona's `4/1` remains in the full frame and is excluded from the marking-restricted comparison. Conditioning on full noun phrase alignment raised the mean error in both published frames. [WALS 98](https://wals.info/chapter/98) · [WALS 100](https://wals.info/chapter/100).
- Evidentiality uses the full descriptive join but excludes code 1 on either axis for prediction. The 181 double-absence observations include Abipón `abi`. Abkhaz `abk` contributes `2/2` to the present-only frame. This prevents matched absences from driving the reported comparison. [WALS 77](https://wals.info/chapter/77) · [WALS 78](https://wals.info/chapter/78).

## Time and aspect

The WALS four-way profile orders perfective–imperfective, grammatical past, inflectional future, and perfect. There are 222 complete descriptions and 35 literal answer combinations. The study also collapses each source code to its presence predicate using absence codes `2/4/2/4`, yielding all 16 combinations, including 12 descriptions in `0000` and 18 in `1111`. Abipón `abi` and French `fre` illustrate the endpoints. Bagirmi `bag` has the aspect distinction alone in this comparison. The separate 65A→68A prediction retains the raw 65A distinctions and predicts perfect presence only. Perfect and perfective ask different questions. [WALS 65](https://wals.info/chapter/65) · [WALS 68](https://wals.info/chapter/68).

The WALS past and inflectional future frame has 222 descriptions across 85 families. Its overall and conditional losses are `0.507282` and `0.534708`. The Grambank dedicated overt verb past/future frame has 2,391 joined rows, of which 2,214 are known across 292 families. Its losses are `0.476221` and `0.375262`. These comparisons have different questions and different samples. Gooniyandi is WALS `goo` (`1/1`) and Grambank `goon1238` (`0/1`), where the narrower past question is coded zero with past described as zero-marked. Fijian is WALS `fij` (`1/2`) and Grambank `fiji1243` (`1/1`), with free markers discussed in the Grambank notes. These documentary comparisons keep source IDs separate and do not enter either statistical join. [WALS 66](https://wals.info/chapter/66) · [WALS 67](https://wals.info/chapter/67) · [GB083](https://grambank.clld.org/parameters/GB083) · [GB084](https://grambank.clld.org/parameters/GB084).

## Agreement and other combinations

The Grambank four-way frame orders noun-class agreement on property words and demonstratives, then number agreement on those two targets. It has 2,200 descriptions with four recorded rows and 1,768 with four known answers. All 16 known combinations occur. Mungbam `abar1238` is among the 300 with all four. Ashéninka Perené `ashe1272` is `1100` and Abkhaz `abkh1244` is `0011`. Cicipu `cici1237` is `11?0` and stays outside the known table. The two agreement pair comparisons have 2,065 and 1,811 known records respectively. In the separate 1,773-record number agreement and productive noun plural frame, 78 report both agreement targets with no productive bound noun plural. Mungbam illustrates this combination. A positive code on two questions gives no specific evidence of co-application, a shared controller or identical values on a token. [GB170](https://grambank.clld.org/parameters/GB170) · [GB171](https://grambank.clld.org/parameters/GB171) · [GB184](https://grambank.clld.org/parameters/GB184) · [GB185](https://grambank.clld.org/parameters/GB185) · [GB044](https://grambank.clld.org/parameters/GB044).

The report retains the other released profiles and their own denominators. For example, all eight known configurations of clause chaining, switch-reference and relative time occur among 1,242 descriptions, with 2,381 having all three rows. Specific clause systems still require evidence for where each relation occurs. [GB150](https://grambank.clld.org/parameters/GB150) · [GB151](https://grambank.clld.org/parameters/GB151) · [GB152](https://grambank.clld.org/parameters/GB152).

## Offline replay

Use Python 3.10 or later with the four local inputs in [GrammarSources](../GrammarSources/README.md#offline-verification). The checker verifies the pinned files, released script, join and holdout signatures, then compares the rebuilt JSON byte for byte. `--profile` takes one source namespace and two to four literal feature IDs. Reordering those IDs leaves the published axes and predictor direction in the response. An unsupported request carries a reason without counts. Altered evidence produces an error before a report is written.

```sh
python3 -B docs/project/generator-baselines/CategoryEvidence/categories.py
python3 -BO docs/project/generator-baselines/CategoryEvidence/categories.py --profile wals 39A 40A
python3 -B docs/project/generator-baselines/CategoryEvidence/categories.py --profile grambank GB170 GB171 GB184 GB185
python3 -B -m unittest discover -s docs/project/generator-baselines/CategoryEvidence
python3 -BO -m unittest discover -s docs/project/generator-baselines/CategoryEvidence
```

The versioned file contains derived counts, released scores, frame digests and selected source identifiers and codes. The upstream tables remain in the local cache. Credit Matthew S. Dryer and Martin Haspelmath (eds.), *The World Atlas of Language Structures Online*, the WALS chapter authors, and the Grambank team and contributors. [WALS pinned snapshot](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) · [Grambank v1.0.3 release](https://github.com/grambank/grambank/tree/v1.0.3).
