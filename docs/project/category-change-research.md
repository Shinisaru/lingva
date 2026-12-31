# Step 7.7 · Evidence for the evolution of grammatical distinctions

**31 December 2026.** One linguist reviewed categories of nouns and participants. The other reviewed predicates and clauses. They tested each other’s analyses against the loss of a distinction while its forms survive, and the introduction of a new distinction that an earlier example cannot resolve. Both recommend tracing the history of the grammatical function separately from the history of the form. See the [generation proposal](category-change-generation.md).

## What can happen to a distinction?

* **A value emerges.** [Lynch and Ozanne-Rivierre](https://uhpress.hawaii.edu/oceanic-linguistics-vol-40-no-1-2001/) reconstruct the attachment of numerals meaning two and three in the development of Oceanic pronouns for groups of exactly two and three. The reconstruction supplies a possible route. The ability to say “we two” alone cannot establish that the grammar distinguishes two from larger groups.
* **A value disappears while its forms survive.** In [Icelandic](https://www.cambridge.org/core/journals/language-in-society/article/abs/pronominal-address-in-icelandic-from-youtwo-to-youall/DBA76C221E688945D43915ADE5FD3EBF), older pronouns specifically for two became ordinary plurals. The older plurals acquired honorific functions. Follow both the range of group sizes and the social use.
* **A whole category disappears.** In [Karatsareas’s reconstruction of Cappadocian Greek, stage 4](https://doi.org/10.1111/j.1467-968X.2009.01217.x), historically neuter forms extended to modifiers and determiners of all nouns in both numbers. The analysis treats this as loss of nominal gender. Keeping a mandatory gender feature with one remaining value would misdescribe the outcome.
* **A new choice changes an old one.** [Bybee, pp. 238–240](https://www.unm.edu/~jbybee/downloads/Bybee1994GramtionOfZero.pdf#page=3) explains how the English progressive came to specialize ordinary descriptions of actions in progress. Compare “I am sewing now” with habitual “I sew every day.” By contrast, the availability of “used to” still allows the simple past to describe habits. Check whether an alternative restricts its predecessor.
* **A form acquires a wider function in some settings.** [Arkadiev and Wiemer, pp. 169–170](https://inslav.ru/sites/default/files/arkadievwiemer2020_baltslavperfect.pdf#page=49) describe how the inherited perfect served as the ordinary past in Old Novgorod birchbark letters while chronicles retained older narrative tenses and largely restricted the perfect to direct speech. Record the setting before generalizing across a variety.

## Does the source predict the outcome?

We grouped the 992 [MAGRAM records](https://github.com/cldf-datasets/magram/tree/50b8ecc53a9c2c4ba5e1c02d6d068458280601ed/cldf) by exact source field and inspected three examples. A gloss with extra conditions stays separate. The labels in the last column are the database’s own groupings.

| Exact source | Paths | Language IDs | Different target types |
| --- | ---: | ---: | ---: |
| DEMONSTRATIVE | 21 | 17 | 8 |
| 'go' | 25 | 17 | 7 |
| 'say' | 12 | 10 | 5 |

Of the four tense paths from 'go', records 215, 637 and 985 lead to future uses and 150 to a past use. Catalan *vaig cantar* means “I sang.” [Juge](https://doi.org/10.1075/dia.23.2.05jug) and [Cruschina and Kocher](https://revistes.uab.cat/catjl/article/view/v21-cruschina-kocher) examine its development. The result is a useful control even where the intermediate steps are debated. A new tense expression may compete with another way of expressing an existing value.

For each target type, count the four grades of obligatoriness of the resulting marker, from free through restricted and predominant to general. Number yields 4 / 5 / 9 / 8, aspect 52 / 23 / 32 / 24, tense 19 / 5 / 9 / 36 and evidential marking 7 / 1 / 1 / 2. A grade describes the marker in the recorded analysis. It cannot tell us whether the entire language requires that category in every clause. Paths may share sources and languages. These counts establish neither transition rates nor typical durations.

## Can a survey miss a historical change?

Yes. [Grambank GB031](https://grambank.clld.org/parameters/GB031) requires dual or unit-augmented forms across all persons. Old English and English both score zero. The [Old English record](https://grambank.clld.org/languages/olde1238) notes a dual for the first two persons. Compare the [historical pronouns in context](https://journals.pan.pl/Content/120264/2021-01-LINS-01-Krygier.pdf#page=3). Of 1,718 zero records, 79 comments mention “dual” or “duals”. Some explicitly deny a dual. A keyword match is a cue for review.

The [pinned Grambank sample](https://github.com/grambank/grambank/tree/v1.0.3) provides further checks. Each two-digit code gives the answers to the linked questions in order. One means yes. These comparisons leave the intermediate stages open.

| Earlier and later records | [Pronoun dual across persons](https://grambank.clld.org/parameters/GB031) and [productive noun dual](https://grambank.clld.org/parameters/GB043) | Core case on [non-pronouns](https://grambank.clld.org/parameters/GB070) and [pronouns](https://grambank.clld.org/parameters/GB071) | [Definite or specific articles](https://grambank.clld.org/parameters/GB020) and [common indefinite articles](https://grambank.clld.org/parameters/GB021) |
| --- | --- | --- | --- |
| Old English → English | 00 → 00 | 11 → 01 | 10 → 11 |
| Ancient Greek → Modern Greek | 11 → 00 | 11 → 11 | 10 → 11 |
| Latin → Italian | 00 → 00 | 11 → 01 | 00 → 11 |

Across the broader sample, join by language ID and omit missing and unknown answers separately for each comparison.

* All eight combinations occur among 1,951 records for GB031, GB043 and a [dedicated free dual marker in the noun phrase](https://grambank.clld.org/parameters/GB317). Only three have all three. No single site represents the whole system.
* All 16 combinations occur among 1,918 records for gender or noun-class agreement on [property words](https://grambank.clld.org/parameters/GB170), [demonstratives](https://grambank.clld.org/parameters/GB171), [articles](https://grambank.clld.org/parameters/GB172) and [numerals](https://grambank.clld.org/parameters/GB198). Exactly 118 show agreement at one site and 63 at all four. Among 1,877 records also scored for [independent third-person pronouns](https://grambank.clld.org/parameters/GB030), 125 show a pronoun distinction without agreement at any of those four sites. Check pronouns separately before declaring that all related contrasts disappeared.

## Reproduction

Run the [research script](category-change-research.py) from the workspace with Python 3.10 or later. It checks the source tables against pinned digests, uses the [Step 6.7 helpers](category-selection-research.py) and prints the underlying counts. The historical examples require the cited analyses.

```sh
mkdir -p .build/evolution-research .build/category-selection .build/morphology-research
curl -fsSL https://codeload.github.com/cldf-datasets/magram/zip/50b8ecc53a9c2c4ba5e1c02d6d068458280601ed -o .build/evolution-research/magram.zip
curl -fsSL https://raw.githubusercontent.com/grambank/grambank/v1.0.3/cldf/languages.csv -o .build/category-selection/gb-languages.csv
curl -fsSL https://raw.githubusercontent.com/grambank/grambank/v1.0.3/cldf/values.csv -o .build/morphology-research/gb-values.csv
python3 -B docs/project/category-change-research.py
```
