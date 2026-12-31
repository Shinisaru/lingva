# Evidence for syntax generation

**Step 6.8 · Research for the [syntax proposal](syntax-generation.md).** Two linguists investigated constituent order and predicate constructions independently. They exchanged counterexamples about omitted arguments, variable order and linked clauses. Both recommended choosing a construction and its participants before ordering the material that speakers express aloud. The lead reproduced their comparisons and tested competing predictors on matching samples.

## How much does a language-wide order tell us?

[WALS 81](https://wals.info/chapter/81) compares transitive declarative clauses with lexical arguments. In the pinned data, 564 of 1,376 have subject–object–verb as the dominant order, 488 subject–verb–object, 95 verb–subject–object, 25 verb–object–subject, 11 object–verb–subject, four object–subject–verb and 189 no dominant order. These counts describe the surveyed records. They give no sentence frequencies within a language.

* Among the 189, 186 also cover [object and verb](https://wals.info/chapter/83). In 24 the object generally comes first in that pair, in 63 the verb does, and in 99 neither order dominates. A language can have a stable ordering relationship even when the complete order varies.
* Of 487 subject–verb–object records also covering [intransitives](https://wals.info/chapter/82), 457 favor subject before verb, 13 favor the reverse and 17 lack a dominant order. Derive a candidate from the transitive pattern and test it separately.
* In Grambank, 186 of 2,301 known records allow more than one neutral verb position among [initial](https://grambank.clld.org/parameters/GB131), [medial](https://grambank.clld.org/parameters/GB132) and [final](https://grambank.clld.org/parameters/GB133). Of 1,785 with exactly one such position and known [flexibility](https://grambank.clld.org/parameters/GB136), 613 permit the surveyed reordering. Neutral position and permitted variation answer different questions.
* Only 105 records cover every WALS order question from 81A to 94A. They contain 97 distinct profiles. Drawing entire languages from this intersection would discard most observations.

## Which ordering clues travel across families?

The [Step 6.7 procedure](category-selection-research.md#which-choices-help-predict-others) holds out each WALS family in turn. Each training family contributes equal total weight before conditioning. Compare predicted answer probabilities with the withheld answers using summed squared error, averaged within each family and then across families. Lower scores indicate better predictions on the same rows. The last column counts families with a strictly better score.

The first four comparisons retain only codes 1 and 2 on both axes. They test **direction given the strategy**. For example, a language without adpositions has no preposition versus postposition choice. The remaining comparisons include all codes.

| Predictor → outcome | Records | Families | Overall | Conditional | Improved |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Object and verb](https://wals.info/chapter/83) → [adposition side](https://wals.info/chapter/85) | 981 | 164 | .415 | .101 | 151 |
| Object and verb → [adjective side](https://wals.info/chapter/87) | 1,118 | 169 | .441 | .444 | 98 |
| Object and verb → [external relative clause side](https://wals.info/chapter/90) | 665 | 109 | .377 | .292 | 73 |
| Object and verb → [initial or final subordinator word](https://wals.info/chapter/94) | 458 | 87 | .463 | .243 | 72 |
| Transitive → intransitive order | 1,368 | 203 | .352 | .163 | 181 |
| [Noun phrase alignment](https://wals.info/chapter/98) → [coding of GIVE](https://wals.info/chapter/105) | 138 | 74 | .635 | .636 | 42 |
| [Nominal versus locational predication](https://wals.info/chapter/119) → [possible absence of a nominal copula](https://wals.info/chapter/120) | 386 | 91 | .503 | .505 | 49 |
| [Subject relative strategy](https://wals.info/chapter/122) → [oblique relative strategy](https://wals.info/chapter/123) | 112 | 54 | .664 | .355 | 44 |
| [When](https://wals.info/chapter/126) → [reason](https://wals.info/chapter/127) clause verb form | 159 | 69 | .585 | .383 | 52 |
| [Purpose](https://wals.info/chapter/125) → [reported utterance](https://wals.info/chapter/128) clause verb form | 127 | 60 | .369 | .360 | 32 |

The strongest direction result still has 55 counterexamples. Among object-first records 472 use postpositions and 14 prepositions. Among verb-first records 41 use postpositions and 454 prepositions. Use this evidence to weight choices. Preserve both minority patterns.

### Choose the more informative cue

Here all three relevant questions must have directional answers in the same record. Each row compares two predictors on identical held-out families.

| Outcome | Records | Families | Overall | Object and verb | More local cue |
| --- | ---: | ---: | ---: | ---: | --- |
| [Possessor side](https://wals.info/chapter/86) | 797 | 136 | .330 | .205 | Adposition side .171 |
| [Demonstrative side](https://wals.info/chapter/88) | 865 | 139 | .460 | .441 | Adjective side .370 |
| [Numeral side](https://wals.info/chapter/89) | 882 | 144 | .506 | .497 | Adjective side .282 |

All eight combinations of adjective, demonstrative and numeral sides occur in the 805 directional records covering all three. Side alone leaves the ordering of two modifiers on the same side unresolved. [Dryer, 2018, table 1](https://www.lsadc.org/Files/Language/Language%202018/94.4_05Dryer.pdf#page=2) finds 18 of 24 complete orders in a separate sample of 576 languages, including all six orders with all three modifiers following the noun. Require evidence for coexistence and grouping before using such a pattern. Do not multiply overlapping surveys as independent evidence.

## What else needs a separate choice?

* **Who can remain unspoken.** Compare [recoverable omission](https://grambank.clld.org/parameters/GB522) with four forms of verbal marking, [GB089](https://grambank.clld.org/parameters/GB089), [090](https://grambank.clld.org/parameters/GB090), [091](https://grambank.clld.org/parameters/GB091) and [092](https://grambank.clld.org/parameters/GB092). Among 1,484 complete records, 314 of 503 without these affixes or clitics allow omission of the sole intransitive argument or the transitive actor. Conversely, 196 of 981 with some marking disallow it under the survey conditions. Object omission needs its own evidence.
* **What a predicate requires.** [ValPaL](https://valpal.info/database) compares predicate meanings through participant roles and coding frames. WALS 105 reports 189 indirect-object, 84 double-object, 65 secondary-object and 40 mixed records for GIVE. Other transfer senses need independent checks. WALS 120 also records 175 of 386 allowing nominal predicates without an overt linking verb. This leaves the analysis of any silent element open.
* **Questions and commands.** [WALS 116](https://wals.info/chapter/116) codes 13 of 955 records for a change of order and 173 for intonation alone in yes/no questions. Grambank permits several strategies in one record. Among 1,652 known across [special order](https://grambank.clld.org/parameters/GB260) and [initial](https://grambank.clld.org/parameters/GB262), [final](https://grambank.clld.org/parameters/GB263) or [other](https://grambank.clld.org/parameters/GB264) particle positions, 26 allow special order and at least one particle position. This cannot establish simultaneous use. [GB139](https://grambank.clld.org/parameters/GB139) finds 1,517 of 2,039 known records distinguishing prohibition from ordinary negation in some way.
* **How clauses connect.** [GB134](https://grambank.clld.org/parameters/GB134) records 104 exceptions among 1,748 known records to carrying all basic main-clause orders into subordinate clauses under its definition. A positive code permits extra subordinate orders. [German sentence fields](https://grammis.ids-mannheim.de/systematische-grammatik/1241) illustrate why the position of the finite verb needs a construction-specific rule.
* **What a linked clause can express.** Only 33 of 112 records give the same answer across WALS 125–128 about using independent-like versus specialized dependent verb forms. Among 82 records with a subject gap in WALS 122 and a known answer in 123, 55 also use a gap for oblique relatives, 17 retain a pronoun, eight lack that relativization and two use other strategies. Of 1,241 known across Grambank [327](https://grambank.clld.org/parameters/GB327), [328](https://grambank.clld.org/parameters/GB328), [329](https://grambank.clld.org/parameters/GB329), [330](https://grambank.clld.org/parameters/GB330) and [331](https://grambank.clld.org/parameters/GB331), 372 have several positive answers. These properties can overlap within a single construction.

## Reproduction

Use the first two CSV download commands in the [morphology instructions](morphology-research.md#reproduction), covering [WALS](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) and [Grambank v1.0.3](https://github.com/grambank/grambank/tree/v1.0.3). Run from the workspace root with Python 3.10 or later.

```sh
python3 -B docs/project/syntax-research.py
```

The [script](syntax-research.py) reuses the [digest and scoring helpers](category-selection-research.py). It joins language IDs within each dataset, requires complete answers for each comparison and excludes Grambank unknowns. Counts are raw. The comparisons are exploratory and partly share references, geographic histories and coding assumptions. They guide candidate selection. Validate the generated constructions against additional descriptions and independently reviewed examples before relying on them.
