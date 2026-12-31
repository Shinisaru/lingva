# Step 7.8 · Evidence for syntactic evolution

**Research, 31 December 2026.** One linguist examined historical word and phrase order. The other examined changes to sentence patterns, participant roles and clause links. They tested their proposals against surviving alternatives, pronouns under negation and constructions whose interpretation changes while the words stay in place. Both recommend distinguishing what speakers can say, which pattern they usually choose and how they interpret it. See the [generation proposal](syntax-change-generation.md).

## Does every object move at the same time?

[Wallenberg, Bailes, Cuskley and Ingason, §2](https://linguist.is/wp-content/uploads/2021/03/languages-06-00060.pdf#page=7) compare two orders with a finite auxiliary. The object can come between the auxiliary and the main verb or after both. We used the same contrast in an independent check of the [Universal Dependencies conversion of IcePaHC](https://universaldependencies.org/treebanks/is_icepahc/). The conversion and filters differ from the original study.

The table gives objects **before** the main verb out of all matching examples. Compare *auxiliary – object – main verb* with *auxiliary – main verb – object*. The order of the auxiliary relative to both stays fixed.

| Source date | Noun or proper name | Pronoun | All | Equal weight per text |
| --- | ---: | ---: | ---: | ---: |
| Before 1500 | 242/922 (26.2%) | 199/407 (48.9%) | 441/1,329 (33.2%) | 34.5% |
| 1500–1799 | 173/743 (23.3%) | 180/515 (35.0%) | 353/1,258 (28.1%) | 28.8% |
| 1800 onward | 23/498 (4.6%) | 18/375 (4.8%) | 41/873 (4.7%) | 5.2% |

The early difference between pronouns and nouns nearly disappears in the last group. Restricting the sample to narratives yields 33.8%, 20.4% and 5.6% overall. The middle estimate is particularly sensitive to the texts selected. A language-wide change applied uniformly to every clause would obscure these differences.

**Method.** Read all 44,029 sentences across 61 source labels in the three released splits. Retain a lexical verb tagged VB, VBN or VAN with an infinitive, supine or participle feature. Require exactly one direct dependent of each type `nsubj`, `aux` and `obj`, no `iobj`, and a finite auxiliary preceding both the main verb and the object. Require the whole object subtree to be contiguous and on one side of the main verb. Group by the head’s part of speech. This gives 3,460 examples across 24, 20 and 17 texts. Using the head position alone adds one example. Relaxing the explicit nonfinite feature check while retaining the original tags gives 33.9%, 29.4% and 5.0%.

The bands are descriptive. Genre, text length, conversion errors, lexical choices and differing contexts limit the comparison. A rare pattern may occur in special contexts. An absent pattern in a sample supplies no grammatical prohibition. These counts establish neither the pace of a fictional change nor a probability for generating it.

## What else can change independently?

* **Phrase order.** [Roadman](https://revistes.uab.cat/isogloss/article/view/v11-n5-roadman) reports a decline in adjectives preceding nouns in French texts spanning the 14th to 21st centuries. A separate comparison found differences in texts reflecting contact with English, especially for subjective evaluations. Check the adjective class and text sample before extending a preference to an entire phrase type.
* **Object placement.** [Aldridge](https://www.ling.sinica.edu.tw/upload/researcher_manager_result/70a3f147da022c837165cb22da8325a3.pdf#page=2) describes fronting of pronouns in Late Archaic Chinese negative clauses. Which pronouns move depends in part on the negator. Compare an ordinary noun object and change the negator separately.
* **Participant roles.** The [history of English experiencer verbs](https://www.cambridge.org/core/books/abs/categories-constructions-and-change-in-english-syntax/me-likethlotheth-but-i-louehate-impersonalnonimpersonal-boundaries-in-old-and-middle-english/AD483B83542D919AE822390B4F075485) includes competing analyses of older impersonal patterns. A person’s grammatical relation can change while the person experiencing a feeling stays the same. Use case and agreement to test an analysis. The order of the participants alone may be ambiguous.
* **Questions and negatives.** [Work on English auxiliary *do*](https://www.cambridge.org/core/journals/journal-of-germanic-linguistics/article/rise-and-fall-of-constructions-and-the-history-of-english-dosupport/69D2D4714DB8098FBE0937283634B6CA) distinguishes six environments. Use increased in several question and negative contexts while one affirmative use declined. In [French negation](https://academic.oup.com/book/25921/chapter-abstract/193663912), *pas* developed from a noun meaning step. Colloquial use of *pas* alone coexists with *ne … pas*. A single negation can have two spoken parts.

## Which shortcuts fail across languages?

We joined [Grambank v1.0.3](https://github.com/grambank/grambank/tree/v1.0.3) records by language ID, dropping missing and unknown answers separately per comparison. These are possible outcomes. The survey does not show how one became another.

* Among 1,913 records, 417 lack [morphological core case on non-pronouns](https://grambank.clld.org/parameters/GB070) and permit variation under the [fixed-order test](https://grambank.clld.org/parameters/GB136). Case loss alone cannot determine a new order.
* Select only records with [medial](https://grambank.clld.org/parameters/GB132) as the sole surveyed neutral verb position among [initial](https://grambank.clld.org/parameters/GB131), medial and [final](https://grambank.clld.org/parameters/GB133). All eight combinations occur among 487 complete answers on [subordinate order](https://grambank.clld.org/parameters/GB134), fixed order and [polar question order](https://grambank.clld.org/parameters/GB260). Old English and English both qualify. Their first two answers differ. The same neutral position can conceal other changes.
* Of 1,962 records covering [verb modification](https://grambank.clld.org/parameters/GB107), [inflecting words](https://grambank.clld.org/parameters/GB298) and [uninflected words](https://grambank.clld.org/parameters/GB299) in standard negation, 440 report at least two strategies. The answers alone cannot establish whether markers alternate or combine. Of 776 records reporting only the third strategy and answering the [prohibition question](https://grambank.clld.org/parameters/GB139), 589 distinguish negative commands from negative statements.
* Of 1,083 records for complements of thinking or knowing, 430 report a marker [before](https://grambank.clld.org/parameters/GB421) only, 123 [after](https://grambank.clld.org/parameters/GB422) only and five both. The remaining 525 lack both surveyed markers. Check the actual construction before drawing conclusions about embedding.

## Reproduction

Run the [research script](syntax-change-research.py) from the workspace with Python 3.10 or later. It checks four input hashes. Use the three top-level splits from [UD Icelandic-IcePaHC r2.15](https://github.com/UniversalDependencies/UD_Icelandic-IcePaHC/tree/r2.15) by Arnardóttir and colleagues, based on the Icelandic Parsed Historical Corpus, licensed [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The script derives aggregate counts from the annotations. The Grambank check reuses the [Step 6.7 helpers](category-selection-research.py).

```sh
mkdir -p .build/syntax-change .build/morphology-research
curl -fsSL https://codeload.github.com/UniversalDependencies/UD_Icelandic-IcePaHC/zip/refs/tags/r2.15 -o .build/syntax-change/icepahc.zip
curl -fsSL https://raw.githubusercontent.com/grambank/grambank/v1.0.3/cldf/values.csv -o .build/morphology-research/gb-values.csv
python3 -B docs/project/syntax-change-research.py
```
