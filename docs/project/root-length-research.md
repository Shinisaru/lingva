# Step 6.5 · Root length and shape

**Research for the [generation proposal](ancestral-roots-generation.md#select-root-structure).** Two linguists compared vocabulary coverage and root structure. Count an independent root once even if it supplies several meanings or hundreds of inflected forms. Separate the frequency of a pattern among roots from how often people say particular words.

## Contrasting systems

| Evidence | What it supports |
| --- | --- |
| [Golston and Wiese, German, §§1 and 4.2, table 21](https://zimmer.fresnostate.edu/~chrisg/index_files/Golston%26Wiese.pdf#page=13) | Of 6,512 entries, 5,149 (79.1%) fall in the shortest, monosyllabic group. A further 1,227 have a full syllable plus a reduced one. The researchers filtered loans and made specific decisions about root boundaries and vowel alternations. |
| [Gouskova, Quechua, §3.1.1, table 6](https://www.gouskova.com/wp-content/uploads/2021/07/gouskova_root-affix_asymmetries_2021.pdf#page=7) and the [IPA root data](https://github.com/gouskova/inductive_projection_learner/tree/2db678fb21fda8960c52df967937782468e8f532/data/quechua/roots_ipa) | In the file, 2,320 of 2,479 roots (93.6%) have two syllabic positions. Both four and five sound positions are common. Using a single length in sounds would miss much of the pattern. |
| [Anonby, Mambay, §§5.1.1.1 and 7.1.1](https://www.academia.edu/30760907/Phonology_and_Morphology_of_Mambay_Niger_Congo_Adamawa_) | Two syllables predominate among simple native noun roots. All 307 canonical verb stems have one monosyllabic root. Of these, 225 are CVV, with the two vowel positions in one heavy syllable. The count excludes noncanonical stems. |

The studies analyse different languages, lexical classes and samples. They establish that contrasting systems occur. They cannot tell us how often to pick each system for a fictional world. A modern dictionary also includes material acquired throughout the history of the language. Its size gives no target for a partial ancestor.

## File audit

The [replay](root-length-research.py) counts distinct token sequences in two files from the [Gouskova and Gallagher research repository](https://github.com/gouskova/inductive_projection_learner). A token may contain several Unicode characters. The supplied `syllabic` feature assigns V to a syllabic token and C to a nonsyllabic one. This count measures positions in that transcription. For example, an analysis with two vowels in a single syllable needs separate handling.

| Input | Usable / total | One V | Two V | Three V | Four V | CVCV | CVCCV |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Quechua IPA | 2,479 / 2,479 | 15 | 2,320 | 124 | 20 | 1,024 | 1,074 |
| [Aymara roots](https://github.com/gouskova/inductive_projection_learner/tree/2db678fb21fda8960c52df967937782468e8f532/data/aymara/roots) | 1,818 / 1,845 | 6 | 1,552 | 242 | 18 | 901 | 533 |

The Quechua paper states 2,479. Its printed table totals 2,382 including the residual group. All eleven explicitly named counts match the IPA file. We use the complete file, where the unnamed shapes together account for 120 records. The Aymara file excludes 27 records from our shape counts because a token has no positive or negative syllabic classification. File choice matters. The repository has several versions and the counts apply only to the pinned inputs.

The two largest shape counts reverse order between the files. Position also matters within a shape. In the 1,024 Quechua CVCV entries the most frequent initial consonant is transcribed *m* (80 occurrences), while the most frequent second consonant is *r* (89). Treat these as evidence to check distributions by position. Copying these segment probabilities to unrelated inventories would assume unsupported correspondences.

## Worked example

Take the invented inventory with eight consonants and three vowels. Assume every consonant can fill every C slot, every vowel can fill every V slot, and only CV and CVC syllables are allowed. Ignore tone, length and additional restrictions for this calculation. A single CV gives 24 sequences and a single CVC gives 192.

For a **two-syllable** root, an illustrative profile derived from the Quechua file retains 2,118 entries. The counts below condition on both the requested length and legal shapes. Percentages are rounded.

| Shape | Invented example | Possible sequences | Observed entries | Conditional weight |
| --- | --- | ---: | ---: | ---: |
| CV.CV | *sa.ku* | 576 | 1,024 | 48.35% |
| CVC.CV | *nal.ku* | 4,608 | 1,074 | 50.71% |
| CV.CVC | *sa.kul* | 4,608 | 15 | 0.71% |
| CVC.CVC | *nal.kus* | 36,864 | 5 | 0.24% |

Uniform selection across all 46,656 strings would give the last row 79.0% of draws. To reproduce the reference tendency, draw a row by its observed count and then draw a legal sequence within that row. If adjacent consonants are prohibited across syllable boundaries, only the first and third rows remain, with relative weights 1,024 to 15. The separate choice of one versus two or more syllables must also reflect the available shapes. The example illustrates one reference profile. Other ancestors may favor a different row or length.

## Reproduction

Run from the workspace root with curl's URL globbing enabled. Keep the four upstream files under the ignored build directory. The [script](root-length-research.py) verifies the four digests and rejects unknown tokens and duplicate sequences. No upstream lexical files are bundled in LingvaKit.

```sh
curl -fsSL --create-dirs 'https://raw.githubusercontent.com/gouskova/inductive_projection_learner/2db678fb21fda8960c52df967937782468e8f532/data/{quechua/roots_ipa,aymara/roots}/{Features,LearningData}.txt' -o '.build/ancestral-roots/#1/#2.txt'
python3 -B docs/project/root-length-research.py
```
