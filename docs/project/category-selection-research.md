# Evidence for selecting grammatical categories

**31 December 2026 · Research for the [Step 6.7 proposal](category-selection.md).** Two linguists investigated noun phrases and participant reference, and predicate and clause systems. They exchanged counterexamples and compared predictions. Both recommended testing each distinction where it occurs. The lead replayed the WALS comparisons and extended the family tests to Grambank.

## Which choices help predict others?

For each pair, leave one reference family out at a time. Predict the second survey answer first from its overall distribution and then from the distribution given the first answer. Within the training set each family has total weight one, divided among eligible rows before conditioning. Fall back to the overall distribution for an unseen condition. Sum squared probability errors over outcome classes, average within the held-out family, then average equally across families. **Lower is better** within a row. The last column counts families with a strictly smaller error.

| WALS predictor → outcome | Records | Families | Overall | Conditional | Improved |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Pronoun clusivity](https://wals.info/chapter/39) → [verb clusivity](https://wals.info/chapter/40) | 200 | 103 | .738 | .614 | 65 |
| Same, with person marking in the surveyed verb position | 130 | 78 | .636 | .314 | 65 |
| [Alignment of full noun phrases](https://wals.info/chapter/98) → [verbal person alignment](https://wals.info/chapter/100) | 188 | 95 | .741 | .765 | 34 |
| Same, with verbal person marking | 142 | 79 | .636 | .656 | 35 |
| [Dedicated imperatives](https://wals.info/chapter/70) → [negative commands](https://wals.info/chapter/71) | 476 | 115 | .705 | .696 | 63 |
| [Perfective versus imperfective](https://wals.info/chapter/65) → [presence of perfect](https://wals.info/chapter/68) | 222 | 85 | .455 | .457 | 43 |
| [Past tense](https://wals.info/chapter/66) → [inflectional future](https://wals.info/chapter/67) | 222 | 85 | .507 | .535 | 44 |
| [Evidence source distinctions](https://wals.info/chapter/77) → [marking strategy](https://wals.info/chapter/78) when present | 237 | 70 | .577 | .563 | 33 |

Of 63 records with an inclusive and exclusive *we*, 28 distinguish both in the surveyed verb position and 27 lack person marking there. The other eight have different patterns. WALS 40 excludes consistent auxiliary-only marking. Of 32 records with ergative alignment on full noun phrases, 12 have accusative verbal alignment and three have ergative verbal alignment. Choose verbal marking first. Use pronouns as a guide to clusivity when marking exists. Leave verbal alignment independently selectable.

Only 39 records cover all 23 WALS measures examined. The four time and aspect questions share 222 records with 35 different answer combinations. Collapsing each to presence or absence gives all 16 combinations, including 12 with none and 18 with all four. Perfect and perfective ask different questions. For evidence source, WALS 77 and 78 share 181 absence codes. Including them would reward predicting the same recorded fact twice.

## Cross-checks in Grambank

Each row counts records with both answers known. The four counts give neither, first alone, second alone and both, in that order. The prediction test uses the same method as above on these binary outcomes.

| First → second | Known | Counts | Families | Overall → conditional | Improved |
| --- | ---: | --- | ---: | ---: | ---: |
| [Dual or unit augmented across persons](https://grambank.clld.org/parameters/GB031) → [productive noun dual](https://grambank.clld.org/parameters/GB043) | 2,256 | 1,619 / 460 / 49 / 128 | 296 | .202 → .184 | 220 |
| Core case on [non-pronouns](https://grambank.clld.org/parameters/GB070) → [pronouns](https://grambank.clld.org/parameters/GB071) | 2,187 | 1,121 / 68 / 322 / 676 | 293 | .503 → .294 | 236 |
| Noun class agreement on [property words](https://grambank.clld.org/parameters/GB170) → [demonstratives](https://grambank.clld.org/parameters/GB171) | 2,065 | 1,514 / 67 / 110 / 374 | 268 | .353 → .218 | 230 |
| Number agreement on [property words](https://grambank.clld.org/parameters/GB184) → [demonstratives](https://grambank.clld.org/parameters/GB185) | 1,811 | 846 / 182 / 280 / 503 | 245 | .486 → .411 | 172 |
| [Bound comparative](https://grambank.clld.org/parameters/GB275) → [free comparative](https://grambank.clld.org/parameters/GB276) | 1,263 | 650 / 208 / 356 / 49 | 173 | .392 → .382 | 84 |
| Dedicated overt verb marking for [past](https://grambank.clld.org/parameters/GB083) → [future](https://grambank.clld.org/parameters/GB084) | 2,214 | 882 / 339 / 186 / 807 | 292 | .476 → .375 | 218 |
| Grammatical [direct](https://grambank.clld.org/parameters/GB322) → [indirect](https://grambank.clld.org/parameters/GB323) evidence | 1,365 | 960 / 29 / 207 / 169 | 205 | .481 → .375 | 156 |

The past and future result changes with the question. Grambank asks about dedicated overt marking on verbs for both. WALS compares a grammatical past distinction with an inflectional future. The datasets also sample different languages. Use Grambank's result only when proposing that particular marking strategy.

All 16 combinations of the four agreement questions occur among 1,768 complete records. Only 300 have all four. Of 1,773 complete records for number agreement and [productive noun plural](https://grambank.clld.org/parameters/GB044), 78 have both agreement targets without that noun marking. Likewise, [clause chaining](https://grambank.clld.org/parameters/GB150), [switch-reference](https://grambank.clld.org/parameters/GB151) and [relative time](https://grambank.clld.org/parameters/GB152) occur in all eight combinations among 1,242 records. Coexistence within a language leaves open which features occur together in one construction.

## How to use the evidence

* Use the [morphology procedure](morphology-generation.md#2-draw-compatible-grammatical-patterns) on small groups with compatible definitions. Give the strongest relationships above a role in weighting candidates. Retain alternatives, including asymmetries. Treat marginal improvements such as imperative type predicting prohibition as inconclusive.
* Where sample support is weak, back off to the broader distribution and reviewed descriptions. Record the source, eligible sample, conditioning choices and limits of each weight. With no comparable survey, use a documented pattern and identify the gap in prevalence evidence. Never convert an unknown answer to absence.
* Test concrete values against descriptions. [WALS 30](https://wals.info/chapter/30) counts 24 of 257 records with five or more genders. The count cannot supply class assignments. [WALS 41](https://wals.info/chapter/41) illustrates why the location of the listener can matter in a three-way demonstrative system. [WALS 116](https://wals.info/chapter/116) codes 173 of 955 records for questions marked by intonation alone.
* These comparisons explore associations. Related analyses, geography, unequal documentation and different coding rules limit transfer. No estimated frequency is a universal ban, a causal account of change or a calibrated probability for a fictional world. A final evaluation needs independent examples beyond the comparisons used to choose these predictors.

## Personal names

[WALS 50](https://wals.info/chapter/50) documents differences in case marking across nominal classes, including personal names. [WALS 36](https://wals.info/chapter/36) distinguishes name-based groups from ordinary plurals. Finnish uses forms such as *Bachin* and *Bachiin* for a [foreign name](https://kielitoimistonohjepankki.fi/ohje/nimien-taivutus-vieraskieliset-nimet/). This illustrates local inflection. [Te Aka](https://maoridictionary.co.nz/search?idiom=&keywords=william&loan=&phrase=&proverb=) records Māori *Wiremu* as a borrowed personal name. The [historical record for John](https://dmnes.org/name/John) illustrates transmission through several languages. The [roadmap](roadmap.md#personal-names) separates these cases.

## Reproduction

Use the first two CSV download commands in the [morphology reproduction instructions](morphology-research.md#reproduction) for [WALS](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) and [Grambank v1.0.3](https://github.com/grambank/grambank/tree/v1.0.3). Run from the workspace root with Python 3.10 or later.

```sh
mkdir -p .build/category-selection
curl -fsSL https://raw.githubusercontent.com/grambank/grambank/v1.0.3/cldf/languages.csv -o .build/category-selection/gb-languages.csv
python3 -B docs/project/category-selection-research.py
```

The [script](category-selection-research.py) checks four file digests, joins IDs within each source, excludes unknown Grambank answers per comparison and uses WALS family labels or Grambank family IDs. Where Grambank gives no family ID, use the language ID as its own group. See the linked releases for attribution and licensing. The catalog check verifies the 34 category IDs against the plan and the total of 160 values in the current Swift data. It requires the present declaration format.
