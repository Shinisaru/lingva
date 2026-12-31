# How many diphthongs should an ancestor have?

**Step 6.1.8 ranges approved, 31 December 2026.** Both linguists independently recommended the same boundaries and compared their findings directly. Use flexible ranges for the number of distinct vowel movements treated as single phonemes. Authors can add or remove individual diphthongs. See [R55](requirements.md#approved-scope-from-the-project-owner) and [D91](architecture.md#decision-register).

| Questionnaire choice | Count | Example from a specific description | Share of the 321 records with a detectable entry |
| --- | ---: | --- | ---: |
| ⭐ Automatic | Engine chooses, including possibly none | Show the result and allow edits | — |
| None | 0 | No dedicated diphthong phonemes | Outside this comparison |
| Small | 1–2 | [Arabic, UZ 2157](https://phoible.org/inventories/view/2157) has /ai au/ under the counting rule below. | 86 (26.8%) |
| Medium | 3–5 | [German, UZ 2184](https://phoible.org/inventories/view/2184) has /aɪ aʊ ɔɪ/. | 133 (41.4%) |
| Large | 6 or more | [English, RP, EA 2252](https://phoible.org/inventories/view/2252) has eight. | 102 (31.8%) |

**What counts?** Imagine the vowel moving from *a* towards *i* in one syllable. If the language treats that movement as one vowel phoneme, it counts here. The reverse movement is a different choice. Long and nasal versions of the same movement share one place in the range. Show their additional contrasts separately. A sequence of existing vowels in one syllable, two syllables or a vowel followed by a glide belongs to the later syllable rules. Choosing None still allows similar sounds to arise that way. [WALS 2](https://wals.info/chapter/2) explains why analyses differ.

## Why these boundaries?

The median is four among the 321 records with a match. The lower and upper quartiles are two and six. One or two forms a useful small group, three to five centres the middle on four, and the upper range starts at six. Ties at the boundaries make the shares unequal. These are authoring choices. The data do not establish three natural classes.

| Distinct movements | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 or more |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Inventories | 34 | 52 | 73 | 46 | 14 | 23 | 10 | 16 | 13 | 40 |

Exactly one is a legitimate outcome. In [one Czech description](https://phoible.org/inventories/view/1140), /ou/ is the only qualifying entry once two marginal entries are excluded. [Another Czech description](https://phoible.org/inventories/view/2274) includes three. Examples describe the specific records.

Putting three into Small would put 159 of 321 records in that category alone. Keeping six in Medium would give 86 small, 156 medium and 79 large. The proposed split keeps the most frequent count, three, in Medium and leaves room for variation within Large. The largest detected count was 31. The Large range has no fixed upper bound. For Automatic, prefer observed counts over a uniform draw across the long upper range.

## Why the probability of None remains open

[PHOIBLE 2.0](https://phoible.org/) is a convenience sample. Of 3,018 coded inventories, 2,697 had no matching entry. A zero can reflect the language, its analysis or the source’s transcription practice. Of the 243 language codes with at least one positive record, 76 also have a zero record. For example, [German SPA 161](https://phoible.org/inventories/view/161) and [German EA 2398](https://phoible.org/inventories/view/2398) yield zero, while [German UPSID 304](https://phoible.org/inventories/view/304) and [German UZ 2184](https://phoible.org/inventories/view/2184) yield three. A [University of Texas guide](https://coerll.utexas.edu/dib/pho.php?k=5) illustrates the familiar movements in *Haus*, *Mai* and *deutsch*.

The two linguists compared the older surveys and their definitions.

- [Lindau, Norlin and Svantesson (1985), p. 39](https://escholarship.org/content/qt6z50c4zv/qt6z50c4zv_noSplash_859e77cbe156b8196971bc8fdea59064.pdf?t=krndfr#page=43) estimated about one third using a broader definition that includes vowel sequences in one syllable. The earlier estimate of two thirds without diphthongs applies only under that survey’s definition and sampling assumptions.
- [Maddieson (1984), section 8.6](https://kcr.digitalwords.net/media/txt/maddieson.i%3A1984%3Asounds.pdf#page=144) counted units treated as single phonemes. The reported totals are 23 languages and 83 units, but the listed breakdown adds up to 22 and 80. The studies draw on overlapping material.

Neither survey gives a reliable universal weight for None. To calibrate it, check a sample balanced across families and regions against descriptive grammars, separating explicit absence, single phonemes, sequences and unresolved analyses. Until then use the ranges as guidance and label the positive shares as conditional. Do not equate any of these estimates with rates of use in words or frequencies in ancestral languages.

## Method and sensitivity

The [reproduction script](diphthong-inventory-research.py) uses the [PHOIBLE 2.0 release](https://github.com/phoible/dev/releases/tag/v2.0) edited by Steven Moran and Daniel McCloy. Put the pinned [phoible.csv](https://raw.githubusercontent.com/phoible/dev/v2.0/data/phoible.csv) in the workspace research folder and run

```sh
python3 -B docs/project/diphthong-inventory-research.py .build/inventory-research/phoible.csv
```

Group records by InventoryID. Exclude two inventories without a Glottocode and rows explicitly marked marginal. Read only vowel phoneme labels, never neighbouring rows, spelling or allophones. Keep labels with exactly two different IPA vowel base letters in order. Count each ordered pair once per record. The script verifies the file hash and vowel alphabet.

This is a proxy for distinct movements. Removing diacritics can merge genuinely different qualities. Repeated base letters, three-vowel labels and consonant glides are outside the count. The method cannot decide the correct analysis of a language. The following comparisons test how definitions and repeated sources affect the result.

| Counting rule | Positive records | Small | Medium | Large | Median |
| --- | ---: | ---: | ---: | ---: | ---: |
| Ordered base pairs | 321 | 86 | 133 | 102 | 4 |
| Strip only length and nasal marks | 321 | 82 | 132 | 107 | 4 |
| Keep all distinct qualifying phoneme labels | 321 | 75 | 126 | 120 | 4 |
| Ordered pairs including marginal entries | 323 | 86 | 135 | 102 | 4 |

Dividing each language code’s weight equally among its positive inventories yields 27.1%, 39.4% and 33.5%. The ranking survives, but shared ancestry, geography and transcription conventions still affect the sample. The counts support a practical starting range. Numerical generation weights remain open.

## How often do complete sets recur?

Using the same ordered base pairs, compare inventories by the complete set of movements, ignoring the order in which the source lists them. The 321 inventories yield **239 distinct sets**, of which 204 appear in just one record. Within the medium range, 133 inventories yield 95 sets. Transcription differences can make similar inventories look distinct.

The movements /ai/ and /au/ occur together in 86 records. Eleven have exactly that pair. Thirty-one include /oi/ as well. One of those records, [inventory 1144](https://phoible.org/inventories/view/1144), lists exactly those three movements. Twenty-five contain /ai/, /au/ and /eu/ together, but all 25 also have other movements. A generator that selects just those three would create a set unseen in this sample even though the three occur together. Under [R57](requirements.md#approved-scope-from-the-project-owner), co-occurrence guides changes while the whole set determines whether the result counts as documented.

**Endpoints.** Under [R56](requirements.md#approved-scope-from-the-project-owner), /aɪ/ and /aʊ/ need no separate /a/. See [English RP, EA 2252](https://phoible.org/inventories/view/2252). In 116 of 321 records at least one endpoint lacked a matching standalone base letter under the same transcription filters. This is a label comparison, and analyses may differ.
