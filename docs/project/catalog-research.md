# C01b · Extended grammatical catalog

**Approved inventory · 2026-12-29.** The Product Manager approved all 34 grammatical categories and 160 values under [R36](requirements.md#approved-scope-from-the-project-owner). Each variety selects the distinctions it uses. The implementation examples below remain proposals.

**Inventory breakdown.** The two linguists compared their findings and challenged each other’s examples. Together with the original shortlist, their additions form the initial catalog. A category is a question, such as “How many?” A value is one possible answer, such as “exactly two.”

| Research material | Categories added | Values added |
| --- | ---: | ---: |
| [Original shortlist](grammatical-catalog-proposal.md) | 12 | 46 |
| [Nouns, pronouns and descriptions](catalog-nominal-research.md) | 12 | 63 |
| [Verbs, sentences and social distinctions](catalog-verbal-research.md) | 10 | 51 |
| **Total approved** | **34** | **160** |

Of the 114 additional values, 54 fill out existing categories and 60 belong to new ones. The total is higher than our preliminary category estimate because we counted questions that can vary independently. For example, when pointing to something, a language may distinguish how far away it is, whose position matters, and whether it is higher or lower. These are three choices in the catalog. No language has to use all three. [Examples and sources](catalog-nominal-research.md#pronouns-and-demonstratives)

## What changes for an author

| What you want to say | What the broader catalog can describe |
| --- | --- |
| “I went this morning” versus “I went yesterday” | A published description of Yagua distinguishes five degrees of past time. The first two distinguish a few hours ago from the previous day. The exact time boundaries belong to the language. [Dahl and Velupillai, WALS 66, table 1](https://wals.info/chapter/66) |
| “In the house,” “into the house,” “out of the house” | Finnish marks the difference on the noun itself, as *talossa*, *taloon* and *talosta*. All three refine **case**. A language using separate words can leave these endings out. [Finnish examples](https://universaldependencies.org/u/feat/Case.html) |
| “I heard it myself” versus “someone told me” | A language can mark **how the speaker knows** something in its grammar. In Tuyuca the example concerns a motor the speaker heard. In Lezgian it concerns a meeting the speaker heard about from someone else. [De Haan, WALS 77, examples 3 and 6](https://wals.info/chapter/77) |
| “Which person,” “which animal,” “which thing” | Some Polish masculine forms distinguish all three. Comparable Czech forms make a two-way distinction. Each variety chooses the contrasts it needs. [Polish and Czech examples](https://universaldependencies.org/u/feat/Animacy.html) |

## What the two linguists resolved

**A particular one or any one?** “I’m looking for a doctor” can mean I have someone specific in mind, or any available doctor will do. In Futuna-Aniwa, an article can indicate that a specific individual is meant even where English would use *a*. The linguists checked that this distinction stays separate from the choice between *a* and *the*. [Dryer, WALS 38, example 9](https://wals.info/chapter/38)

**Who is the story about?** The specialists compared the distinctions recorded on nouns with those recorded on verbs. They agreed to keep separate two questions that often arise together. When a story has two people described as “he” or “she,” which one is currently more prominent? Who acted on whom? A language may mark the first distinction on nouns and signal the direction of the action on the verb. Changing who acted need not change who the story is about. [Plains Cree examples, §3.2.3.1](https://borneolanguages.ling-phil.ox.ac.uk/sites/default/files/inline-files/Hemmings_Thesis_0.pdf#page=247)

**A category can apply more than once.** Hungarian *kutyájuk* means “their dog.” There is one dog and more than one owner. A single word can therefore need singular and plural simultaneously. Count **number** once in the catalog and keep track of what each use describes. Basque verbs give a second test because a verb can agree with several participants. [Universal Dependencies examples](https://universaldependencies.org/u/overview/feat-layers.html) · [UniMorph 4.0](https://aclanthology.org/2022.lrec-1.89/)

For a future implementation, try the Hungarian example with two local identifiers, one for the dog and one for the owners. Both should be able to refer to the same catalog definition. A conflict arises if two incompatible numbers are asserted for the same owner group in the same use. Different numbers for dog and owners are compatible. This is a proposed check for [C02–C03](toolkit-implementation-roadmap.md#1-grammatical-categories). The [current word record](../../LingvaKit/Models/Grammar/PreparedGrammaticalReading.swift) stores one feature per local key.

## Where the distinctions belong

A word can carry an ending, a phrase can require a particular form, and a pair of clauses can signal whether the same person performed both actions. A list of names cannot check all three in the same way. Keep these records attached to the part of the description that supplies the evidence.

| Question for an author | Examples of additional choices |
| --- | --- |
| What kind of group does a name refer to? | A set of similar things, or one named person together with their companions. |
| How do we describe something? | Whether the grammar compares it with something else, or changes the adjective ending according to the accompanying article. |
| Which person or thing do we mean? | Whether a particular individual is intended, which participant is prominent, whose viewpoint is reported, and where the referent is relative to the speaker or listener. |
| What does the verb say about the action? | Whether it is ongoing or habitual, who caused it, which participants it involves and how their roles are marked. |
| What does the sentence tell us about the speaker? | How they learned something, whether it surprised them and whom they are honoring. |
| How do two events connect? | Whether the subject continues or changes and whether the events overlap or happen in sequence. |

These choices are illustrated in the two research tables above. The distinction between shared terms and local rules is especially important for future generation. Choosing five past-time labels alone would tell us nothing about where a language draws the boundaries between them.

## What stays outside the shared list

Keep an extension route for documented categories. For example, Cavineña has verb endings for **movement associated with an action**. With the verb for seeing, *ba-ti-* places going before seeing, while *ba-kena-* puts it afterward. The order changes even when the main action stays the same. A local extension could describe this contrast as `associated-motion` with `go-before` and `go-after`. These two examples cover only part of the system. [Guillaume and Koch, 2021, p. 4, example 1](https://api.pageplace.de/preview/DT0400.9783110692099_A41313413/preview-9783110692099_A41313413.pdf#page=12)

Evidentiality is now in the built-in inventory, so use associated motion for the extension example. The [R36](requirements.md#approved-scope-from-the-project-owner) control still applies. Reject an invented category supported only by fictional examples. A human reviewer must check that the source documents an actual grammatical contrast.

## How to read the evidence

- The [Surrey Grammatical Features Inventory](https://www.smg.surrey.ac.uk/features/) helps distinguish features that affect word form, agreement and interpretation. The [World Atlas of Language Structures](https://wals.info/) provides language examples and counterexamples.
- [Universal Dependencies](https://universaldependencies.org/u/feat/index.html) and [UniMorph](https://aclanthology.org/2022.lrec-1.89/) offer ways to describe the distinctions. Their labels reflect particular analyses. The source beside each entry identifies the basis for the distinction.
- Count a category once, and each value once within its category. Exclude spelling variants, local examples, alternative analyses and the separate extension demonstration. This is a curated starting inventory. It makes no claim to list all possible contrasts or describe which combinations are common.
- For future language generation, preserve evidence about which distinctions occur together and where they apply. An item in the catalog alone provides no frequency or rule for combining it with others. Generation remains outside this research.
