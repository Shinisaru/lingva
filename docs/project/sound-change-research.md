# Step 7.4 · Evidence for generating historical sound changes

**31 December 2026.** The two linguists reviewed sound systems and individual words separately, then challenged each other’s examples. They agreed to distinguish where a change comes from, how far it spreads and what a descendant inherits. See the [generation proposal](sound-change-generation.md).

## Can a word change on its own?

Yes. The exchange of adjacent sounds in the history of English *bird* and *wasp* illustrates sporadic change. We can describe which sounds exchanged places even if we cannot establish why those words changed. That supports [R73](requirements.md#approved-scope-from-the-project-owner). It supplies no general rate for random substitutions. [Essentials of Linguistics, §14.3](https://socialsci.libretexts.org/Bookshelves/Linguistics/Essentials_of_Linguistics_2e_%28Anderson_et_al.%29/14%3A_Historical_Linguistics/14.03%3A_Phonological_change)

A change can also spread through a vocabulary one word at a time. [Krishnamurti’s Gondi study](https://doi.org/10.1017/S0954394500001289) examines initial *s* changing to *h* and subsequent loss. Allow old and new pronunciations to coexist and spread to stop. A reduced pronunciation tied to a phrase, such as Brazilian Portuguese *deixa eu* followed by a verb, needs its phrase context. [Bybee and colleagues, §5.2](https://doi.org/10.1017/langcog.2016.19)

The specialists tested the idea of changing frequent words first. In New Zealand English, [medial /t/ weakening](https://www.lsadc.org/Files/Language/Language%202016/92.2_04Hay.pdf) favoured frequent words while [three vowel shifts](https://doi.org/10.1016/j.cognition.2015.02.012) progressed faster in less frequent words. Use frequency only with evidence for the process and relevant usage data. The concept list supplies neither.

## Does the sound environment matter?

We compared the [Tukanoan reconstruction tables](https://github.com/lingpy/tukano-paper/tree/612b8bd5c856367c8d3376ffb6fcb7fd9fbe24b1) by Chacon and List. For eight ancestral consonants in 21 columns, compare the outcomes at the start of a word and between vowels. Treat slash-separated labels as sets and preserve the authors’ transcription, including absence as an outcome.

| Comparison within a daughter variety | Count |
| --- | ---: |
| Identical outcomes | 95 |
| No shared outcome | 68 |
| Partial overlap | 5 |

For ancestral *t*, four columns give *d* between vowels and none initially. For *k*, three give *g* between vowels and none initially. A generator that selects only a source and replacement would lose this distinction.

The 33 source and context rows contain 693 cells. We set aside 19 with multiple outcomes and found shortest directed paths using the matching number, ancestral sound and context in the change table. Of the remainder, 234 retained the source label, 329 took one step and 111 needed several steps in this reconstruction (76 two, 30 three, five four). Preserve intermediate stages and test the order of changes. Shortest paths need not be unique or describe the actual chronology. Related daughters share history. These counts cannot estimate independent event probabilities. [Beguš on comparable opportunities and scope](https://www.cambridge.org/core/journals/phonology/article/estimating-historical-probabilities-of-natural-and-unnatural-processes/CAC83CE585B82836CBC0D3A4BCDF17EB)

## Can a small change reshape a sound system?

A vowel may already sound nasal before a nasal consonant. If that consonant disappears, the nasal quality may survive and distinguish words or disappear too. The system specialist raised this as a counterexample to always preserving the distinction. [Beddor on nasalization](https://eric.ed.gov/?id=EJ878382) · [Kiparsky on the emergence of contrasts](https://web.stanford.edu/~kiparsky/Papers/PhonologizationHandbook_final.pdf#page=2)

We tested the consequence of requiring a documented diphthong set after each change. Using the [Step 6 counting convention](diphthong-inventory-research.md#method-and-sensitivity) on [PHOIBLE 2.0](https://github.com/phoible/dev/releases/tag/v2.0), we found 239 distinct nonempty sets. For each set with at least two movements, remove each movement in turn, as if it merged with an existing single vowel. Look up the remaining set in the entire sample.

| Starting unit | Single losses tested | Remaining set documented | Absent from sample |
| --- | ---: | ---: | ---: |
| Each distinct set once | 1,342 | 72 | 1,270 |
| Each inventory once | 1,562 | 138 | 1,424 |

For example, the [German inventory numbered 2184](https://phoible.org/inventories/view/2184) gives /aɪ aʊ ɔɪ/ under this convention. Removing /ɔɪ/ leaves a documented pair. Removing /aʊ/ leaves /aɪ ɔɪ/, absent from the sample. This hypothetical test gives larger inventories more possible losses. It measures the reach of the filter. It predicts neither the history of German nor how frequently plausible changes produce unseen sets.

## Reproduction

Run from the workspace root with Python 3.10 or later. The [script](sound-change-research.py) checks the two extracted tables and the inventory data against pinned hashes. Only the data tables are read from the archive.

```sh
mkdir -p .build/sound-change .build/inventory-research
curl -fsSL https://codeload.github.com/lingpy/tukano-paper/zip/612b8bd5c856367c8d3376ffb6fcb7fd9fbe24b1 -o .build/sound-change/tukano.zip
curl -fsSL https://raw.githubusercontent.com/phoible/dev/v2.0/data/phoible.csv -o .build/inventory-research/phoible.csv
python3 -B docs/project/sound-change-research.py
```
