# Syntax survey evidence

This offline C04 reference reproduces the [Step 6.8 syntax study](../../syntax-research.md) against the reviewed [GrammarSources manifest](../GrammarSources/sources-v1.json). [The frozen report](syntax-v1.json) retains 27 WALS and nine Grambank profiles, 22 family comparisons and selected source examples. It describes the survey frames. [R67 and D103](../../architecture.md#decision-register) require evidence about particular constructions and their alternatives for language design.

## Observations and eligibility

The two surveys have separate language registries. A WALS code for no dominant order is a recorded category. A Grambank question mark is a recorded unknown, a zero is explicit absence for its question, and several distinct questions can be positive in the same description. Missing source rows stay outside the observed intersection. Ordered registry masks show which axes have rows, including rows with an unknown answer. Sparse mask and code histograms omit combinations with count zero in the specified frame. An unsupported request carries no profile or count.

WALS 81A describes transitive declaratives with lexical subject and object. The intransitive subject–verb question (82A), the object–verb question (83A) and the two-order question for some descriptions without a single dominant order (81B) have their own units. Of 189 WALS 81A descriptions with no dominant order, 67 have a row for 81B. For the 186 also described in 83A, the object comes first in 24, the verb in 63 and neither dominates in 99. Acehnese `ace` has recorded no-dominant answers on both 81A and 83A, with 81B unrecorded in this snapshot. At the intransitive site, 457 of 487 SVO descriptions place the subject first, 13 place the verb first and 17 lack dominant order. [WALS 81](https://wals.info/chapter/81) · [WALS 82](https://wals.info/chapter/82) · [WALS 83](https://wals.info/chapter/83).

Grambank finds multiple neutral verb positions in 186 of 2,301 known descriptions for GB131–133. Among 1,785 descriptions with exactly one neutral position and a known GB136 answer, 613 are coded 0 on fixed order and 1,172 are coded 1. GB136 concerns permitted reordering under its own survey conditions. For example, Aneityum `anei1239` reports two neutral positions and a positive fixed-order answer. This combination leaves the conditions governing each position to the source description. [GB131](https://grambank.clld.org/parameters/GB131) · [GB132](https://grambank.clld.org/parameters/GB132) · [GB133](https://grambank.clld.org/parameters/GB133) · [GB136](https://grambank.clld.org/parameters/GB136).

## Ordering comparisons

A directional fit keeps only codes 1 and 2 on both axes. Orders outside those directions and cases without the relevant strategy remain visible in the full profile. The 83A/85A profile has 1,120 joint records and 981 eligible ones. The strongest comparison has counts 472 OV/postpositions, 14 OV/prepositions, 41 VO/postpositions and 454 VO/prepositions. Iraqw `irq` and Achagua `acg` exemplify the two minority patterns. At 85A, an answer without the queried direction supplies no direction vote. [WALS 85](https://wals.info/chapter/85).

The study holds out complete WALS families. Each training family contributes one total vote before conditioning, and unseen predictor values use the overall distribution. Published losses sum squared probability errors across outcome classes before averaging within held-out families, then equally across families. The report retains the original printed scores and family and sample digests. For each matched comparison, all three raw axes must have a directional answer before either predictor is projected.

| Outcome | Matched rows | Families | Overall | Object–verb cue | Local cue |
| --- | ---: | ---: | ---: | ---: | --- |
| Possessor side | 797 | 136 | .330388 | .205002 | Adposition side .170804 |
| Demonstrative side | 865 | 139 | .460076 | .441386 | Adjective side .369836 |
| Numeral side | 882 | 144 | .506475 | .497341 | Adjective side .282069 |

Tümpisa Shoshone `tsh` has a complete possessor triple `1/3/1` and stays outside both matched fits. Among the 805 directional records for adjective, demonstrative and numeral side, all eight profiles occur. Each modifier’s side leaves the relative order of two modifiers on the same side open. The separate fourteen-question intersection contains only 105 descriptions and 97 distinct code profiles. These counts describe the retained survey records. [Published matched and modifier comparisons](../../syntax-research.md#choose-the-more-informative-cue).

## Marking, predicates and linked clauses

- **Recoverable omission.** GB522 concerns the sole intransitive argument or the transitive actor under the survey conditions. Among 1,484 complete known records for it and four marking questions, 314 of 503 without the surveyed GB089–092 affixes or clitics allow omission. Of 981 with some marking, 196 disallow omission. The examples distinguish a coded unknown from a missing GB522 row. Object omission and the organization of any silent material require separate evidence. [GB522](https://grambank.clld.org/parameters/GB522).
- **Predicates.** WALS 105A's 189 indirect-object, 84 double-object, 65 secondary-object and 40 mixed records concern GIVE. Fijian `fij`, Grebo `grb` and Ainu `ain` illustrate distinct GIVE codes under the same full-noun-phrase alignment code. Of 386 descriptions joined for WALS 119A/120A, 175 report possible absence of an overt nominal copula. That possibility leaves the analysis of a silent element open. [WALS 105](https://wals.info/chapter/105) · [WALS 120](https://wals.info/chapter/120).
- **Questions and commands.** WALS 116A records 13 order-change and 173 intonation-alone responses. Within 1,652 known Grambank question-strategy records, 26 report special order and at least one of the recorded particle positions. Belhariya `belh1239` has a recorded unknown for special order, so its particle code does not put it in that cohort. GB139 separately reports 1,517 of 2,039 known descriptions with a prohibition distinction under that survey definition. [WALS 116](https://wals.info/chapter/116) · [GB260](https://grambank.clld.org/parameters/GB260) · [GB139](https://grambank.clld.org/parameters/GB139).
- **Linked clauses.** GB134 records 104 exceptions among 1,748 known descriptions to carrying all basic main-clause orders into subordinate clauses. A positive code can allow extra subordinate orders. Among 82 WALS descriptions with a subject gap and an oblique-relative response, 55 also use a gap, 17 retain a pronoun, eight lack that relativization and two report other strategies. Only 33 of 112 descriptions give the same answer across WALS 125–128. In Grambank, 372 of 1,241 known descriptions for GB327–331 have several positive answers. The codes give presence under several survey questions. Co-application on a token and the linking conditions need construction-specific evidence. [GB134](https://grambank.clld.org/parameters/GB134) · [WALS 122](https://wals.info/chapter/122) · [Published linked-clause results](../../syntax-research.md#what-else-needs-a-separate-choice).

## Offline replay

Use Python 3.10 or later with the four local WALS and Grambank paths in [GrammarSources](../GrammarSources/README.md#offline-verification). The checker verifies the manifest, source inputs, released syntax and category-selection scripts, and join and holdout signatures. It compares rebuilt JSON byte for byte before writing a report. A lookup takes a source namespace and one to fourteen literal feature IDs. Reordering those IDs leaves the published axes and predictor direction in the response.

```sh
python3 -B docs/project/generator-baselines/SyntaxEvidence/syntax.py
python3 -BO docs/project/generator-baselines/SyntaxEvidence/syntax.py --profile wals 83A 85A 86A
python3 -B docs/project/generator-baselines/SyntaxEvidence/syntax.py --profile grambank GB089 GB090 GB091 GB092 GB522
python3 -B -m unittest discover -s docs/project/generator-baselines/SyntaxEvidence
python3 -BO -m unittest discover -s docs/project/generator-baselines/SyntaxEvidence
```

The versioned file contains derived counts, released scores, frame digests and selected identifiers and codes. The upstream tables remain in the local cache. Credit Matthew S. Dryer and Martin Haspelmath (eds.), *The World Atlas of Language Structures Online*, the WALS chapter authors, and the Grambank team and contributors. [WALS pinned snapshot](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) · [Grambank v1.0.3 release](https://github.com/grambank/grambank/tree/v1.0.3).
