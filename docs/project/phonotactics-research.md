# Evidence for generating ancestral phonotactics

31 December 2026 · Research for the [Step 6.2 specification](phonotactics-generation.md).

Two linguists independently reviewed consonant patterns and syllable centres. They compared boundary cases directly. Both recommended choosing a broad structure before individual sequences, checking the complete word, and distinguishing a rare sequence from a prohibited one. Their discussion exposed a concrete limit. A check between two consonants cannot see a syllable boundary when one of the consonants is absent.

## What the surveys measure

[Ian Maddieson, WALS 12](https://wals.info/chapter/12) groups 486 descriptions by the combinations they permit. The data table has 61 simple, 274 moderately complex and 151 complex systems. Use the table consistently. The chapter's prose reports a slightly different total for complex systems.

The [reproduction script](phonotactics-research.py) joins [consonant inventory bands](https://wals.info/chapter/1) and syllable structure for 482 languages. Four entries with a syllable classification lack the matching inventory band. The last column gives each of the 315 genera equal total weight across the matched sample before conditioning on the band.

| Consonants | Simple | Moderate | Complex | Matched | Complex share | With genus weighting |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 6–14 | 23 | 42 | 11 | 76 | 14.5% | 15.4% |
| 15–18 | 13 | 70 | 18 | 101 | 17.8% | 18.4% |
| 19–25 | 15 | 100 | 62 | 177 | 35.0% | 33.4% |
| 26–33 | 4 | 40 | 33 | 77 | 42.9% | 44.7% |
| 34 or more | 5 | 21 | 25 | 51 | 49.0% | 53.4% |

The association survives that sensitivity check. All three possibilities occur in every band. This supports a tendency, with room for an author to choose otherwise. Geographic clustering, different analyses and the sampling of present-day languages limit what we can infer about fictional ancestors. WALS groups languages by **possibility**. Its counts cannot say what percentage of a language’s words should have clusters.

### Beginnings and endings differ

[Ian Joo and Yu-Yin Hsu, Phonotacticon, §§3–4.2](https://doi.org/10.1515/lingty-2023-0094) describe [516 Eurasian varieties](https://zenodo.org/records/10623743). In the [article](https://ianjoo.github.io/joo2025phonotacticon.pdf#page=11), a # represents an empty margin. The table marks 82 onset fields, 59 nucleus fields and 84 coda fields with a question mark. The 432 records with all three fields supplied include the following combinations.

| Recorded onset options | Only an empty coda listed | At least one filled coda listed |
| --- | ---: | ---: |
| Include an empty onset | 15 | 324 |
| Omit an empty onset | 5 | 88 |

Eleven records list exactly an empty coda, /n/ and /ŋ/ in that order. That is a useful candidate for a restricted ending pattern. A maximum length of one alone would also admit all the stops and fricatives.

Among 402 records with all three fields and explicit /p/ and /l/ inventory entries, the literal token **pl** occurs in 92 onset lists and four coda lists. **lp** occurs in eight onset lists and 26 coda lists. A record may contribute to more than one count. The check leaves class symbols and bracketed alternatives unexpanded. It demonstrates why the two positions and both orders need distinct evidence. It does not estimate the odds of licensing either sequence.

Use Phonotacticon for discovering candidate structures. Check the underlying analysis before admitting a reference pattern. The editors sometimes inferred syllable boundaries from word edges, expanded incomplete descriptions, represented inserted sounds or collapsed contrasts lost in a position. They split diphthongs for comparison. Their representation cannot determine the phoneme count for R55–R57. Keep these records separate from WALS counts.

## Restrictions by word position

[Kirsten Culhane, The prosodic foot, §4.3, pp. 99–101](https://doi.org/10.6094/UNIFR/243922) lists 16 varieties with coda inventories in Table 4.11 for native vocabulary in greater Timor. Four of those 16 (25%) allow syllables to end in a consonant only at the end of a word. They are Makalero, Dela, Welaun and Fataluku. Table 4.12 lists ten other varieties (10/16, 62.5%) with different sets of permitted consonants inside words and at their ends. For example, Midiki has internal /k/ and final /n/. Neither position can be described simply as a relaxation of the other.

These percentages use Table 4.11 as their denominator. They describe a regional comparison and do not estimate world prevalence. Neither WALS 12A nor the three constituent lists in Phonotacticon measure that exact distribution by word position. Use these examples to test [R58](requirements.md#approved-scope-from-the-project-owner). Do not use the regional shares as automatic generation weights.

## What can go wrong with simple rules

| Evidence | Implication for generation |
| --- | --- |
| [Darai and English, WALS 12 §2](https://wals.info/chapter/12) | Darai /bwak/ illustrates a two-consonant beginning with only /w/ in second position. English *split* and *texts* illustrate larger margins. A maximum does not license every sequence up to that length. |
| [Survey of 496 languages, table 2](https://www.degruyterbrill.com/document/doi/10.1515/lingty-2022-0038/html) and [Georgian /mdare/](https://www.cambridge.org/core/journals/journal-of-the-international-phonetic-association/article/sonority-sequencing-and-its-relationship-to-articulatory-timing-in-georgian/4C24E66E96F547FA272F7DDA66B3D9FE) | Sounds often grow more resonant near the vowel. Between 178 and 224 languages showed at least one reversal at a word edge depending on how researchers counted complex segments. Equal levels were distinct from reversals. Preserve documented departures, including initial /md/. |
| [Bičan on Czech syllabic liquids](https://ujc.cas.cz/wp-content/uploads/2025/02/bican_the-phonotactics-of-syllabic-liquids_offprint.pdf#page=5) | The /r/ in *prst* occupies the centre of a syllable. In *tráva* it precedes the vowel. One inventory member can have both roles. |
| [Campbell on Zenzontepec Chatino, §§2.1.6.1 and 4.2](https://www.linguistics.ucsb.edu/sites/secure.lsit.ucsb.edu.ling.d7/files/sitefiles/people/campbell/Campbell-2014-Phonology_Morphology_ZEN_Chatino-PhD_DISS.pdf#page=98) | A glottal stop can close the final syllable only. Its medial occurrence may instead begin the next syllable. A ban on every medial glottal stop would lose a legitimate analysis. |
| [Inga coda weight, WALS 16 §4.3](https://wals.info/chapter/16) | Two allowed endings can have different effects on stress. Hand the actual parse to prosody. |
| [Frisch, Pierrehumbert and Broe on 2,674 Arabic roots](https://www.phon.ox.ac.uk/jpierrehumbert/publications/similarity_OCP.pdf#page=7) | Similar consonants can be underrepresented to different degrees. A dictionary gap can arise by chance. Penalize a disfavoured combination without deleting legal roots. |
| [Gouskova on morphology and phonotactics](https://www.gouskova.com/wp-content/uploads/2018/02/gouskova_morphology_and_phonotactics_2018.pdf#page=16) | The nasal and following stop in English *hemmed* and *hanged* illustrate the effect of an affix boundary. Root patterns cannot simply be imposed on every completed word. |
| [Gordon on Finnish harmony](https://brucehayes.org/251VowelHarmony/Readings/GordonOnFinnishNeutralVowels1999.pdf#page=1) | *koulu-ssa* and *jälje-ssä* show suffix choice. Neutral vowels, stems containing only neutral vowels and compound boundaries require explicit analysis. A pair restriction alone cannot choose an affix. |

The examples isolate particular contrasts. They do not constitute complete descriptions to copy. No comparable global word-frequency corpus was used. Proposed weights below the broad complexity level are generation defaults and require independent evaluation.

## Reproduce the tables

Place the pinned [WALS values](https://raw.githubusercontent.com/cldf-datasets/wals/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd/cldf/values.csv) and [language metadata](https://raw.githubusercontent.com/cldf-datasets/wals/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd/cldf/languages.csv) in the first directory, and [Phonotacticon1_0.csv](https://zenodo.org/records/10623743/files/Phonotacticon1_0.csv?download=1) in the second. Use their original filenames. The script checks file digests, joins WALS parameters 1A and 12A by language ID, and counts literal space-delimited entries in the second source.

```sh
python3 -B docs/project/phonotactics-research.py .build/inventory-research .build/phonotactics-research
```

[WALS attribution and release](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) · Joo, Ian and Yu-Yin Hsu (2025), [Phonotacticon: a cross-linguistic phonotactic database](https://doi.org/10.1515/lingty-2023-0094), *Linguistic Typology* 29(2), 405–431. The raw survey files stay outside the package.
