# Evidence for generating pronunciation rules

31 December 2026 · [Step 6.4 specification](pronunciation-generation.md)

Two linguists independently reviewed consonant alternations and the effects of vowels, stress and word boundaries. They compared their proposals directly. Both recommended testing each rule on legal words before generating vocabulary, then repeating those checks on actual forms. They agreed that a contrast can disappear in a specific context if it survives elsewhere, and that accepted alternatives must be distinguishable from conflicting rules.

## What the evidence can support

[Bybee and Easterday (2019), §§4.1–4.2, table 1](https://www.degruyterbrill.com/document/doi/10.1515/lingty-2019-0015/html) analysed over 800 reported processes in 81 languages. In a narrower comparison of how much a consonant obstructs airflow, they found 76 weakening processes across 43 languages and 31 strengthening processes across 21. A language can contribute to both groups. A process affecting a class of sounds can count once. This supports considering both directions and favouring weakening in comparable cases. It does not supply a probability for changing each individual sound.

About a quarter of the wider collection had qualifications such as optional use, fast speech or particular social contexts. Those conditions are different. A rule limited to rapid speech cannot automatically be treated as an unrestricted choice between two pronunciations.

[Byrd’s TIMIT analysis, pp. 8–9 of the PDF](https://linguistics.berkeley.edu/~kjohnson/papers/Byrd54_UCLAWPP.pdf#page=8) records an audible release in 59.7% of 1,130 sentence-final stops and no release in 40.3%. These figures pool different sounds, speakers and words. They motivate displaying alternatives. They cannot establish which reading of an individual fictional word is more frequent or how often to pick one in dialogue.

## How much information do inventories supply?

A check of the [PHOIBLE 2.0 data](https://github.com/phoible/dev/releases/tag/v2.0) found that five source collections have no usable allophone labels in the rows examined. Even a populated field may just repeat the inventory label. An allophone is one pronunciation of a sound in a language. A list of those pronunciations alone leaves the conditions for their use unknown.

| Source code | Inventories | Any allophone label | At least one row with multiple labels |
| --- | ---: | ---: | ---: |
| aa | 203 | 203 | 58 |
| ea | 389 | 0 | 0 |
| er | 391 | 0 | 0 |
| gm | 460 | 460 | 272 |
| ph | 389 | 389 | 315 |
| ra | 100 | 0 | 0 |
| saphon | 355 | 0 | 0 |
| spa | 197 | 197 | 193 |
| upsid | 451 | 0 | 0 |
| uz | 83 | 83 | 81 |
| Total | 3,018 | 1,332 | 919 |

Of 531 Glottocodes with multiple records, 316 have both a record with labels and a record without them. The records may reflect different analyses or varieties. The totals measure documentation coverage. In particular, 919/3,018 is unsuitable as an estimate of the share of languages with pronunciation variation.

[PBase](https://pbase.phon.chass.ncsu.edu/) can help locate processes. Its [query interface](https://pbase.phon.chass.ncsu.edu/query) distinguishes rules from restrictions on distribution. Verify examples in descriptive sources before treating a pattern as productive. No PBase entries are embedded in the project.

## Contrasts to preserve

| Observation | Consequence for the generator |
| --- | --- |
| [English aspiration, table 2](https://slam.lin.ufl.edu/wp-content/uploads/sites/589/2020/01/2019English-Sounds-in-Context_-The-Pronunciation-of-Phonemes-and-Morphemes.pdf#page=5) and [Thai stop contrasts](https://static1.squarespace.com/static/6463dc0cc0fa823cfe25e5fd/t/646e5a259e59ef7d18aa8fc4/1684953650633/LiskerAbramsonWord1964.pdf#page=14) | A puff of air after the first consonant in *pat* is absent after the *s* in *spat*. Thai can distinguish plain and aspirated stops at the beginning of a word. Check the inventory before applying a rule that could erase a distinction. |
| [German final devoicing, Roettger et al., p. 11](https://bodowinter.com/pdfs/roettger_2014_final_devoicing_incomplete_neutralization.pdf) | The endings of *Rad* and *Rat* are both broadly transcribed [t]. Their plurals *Räder* and *Räte* show the distinction. Broad categories can coincide while small acoustic differences remain. |
| [Korean final consonants, Kim and Jongman, §2.1](https://kuppl.ku.edu/sites/kuppl/files/documents/publications/Kim_Jongman_Journal_of_Phonetics_1996.pdf#page=3) | A word-final /s/ can surface as a stop. A contextual merger can affect how a consonant is made as well as voicing. Retain the original sound and its identity in the word. |
| [Barnes on Russian vowel reduction](https://www.bu.edu/linguistics/UG/barnes/Barnes%20VR%20final%20draft.pdf#page=4) | Stress and duration can both matter. A simplified unstressed vowel rule for a fictional language is categorical. Its suitability depends on an actual contrast between stressed and unstressed positions. |
| [Beddor on nasalization, §1](https://websites.umich.edu/~beddor/pubfiles/Beddor_ICPhS_2007.pdf) | An adjacent nasal consonant can affect a vowel by different amounts. Make the intended domain explicit when designing a categorical approximation. Do not infer a separate nasal vowel phoneme from that pronunciation. |
| [Welsh mutation](https://www.cambridge.org/core/books/abs/syntax-of-welsh/syntax-and-mutation/B574BA4A16E49E9F3776B2AB40C95AA7) and [French liaison](https://www.projet-pfc.net/le-projet-pfc-ef/le-francais-explique/la-liaison/types-de-liaisons/) | Identical surrounding sounds can give different results depending on grammatical or lexical identities. Test these processes once the relevant words, morphemes and phrases exist. |

The examples isolate individual properties. The [test cases](pronunciation-generation.md#acceptance-checks) use controlled fictional forms so a simplified rule never claims to describe a whole real language.

## Reproduction

Use the [pinned PHOIBLE CSV](https://raw.githubusercontent.com/phoible/dev/v2.0/data/phoible.csv) from Moran and McCloy (eds.), [PHOIBLE 2.0](https://phoible.org/). The [script](pronunciation-research.py) checks the digest and groups consonant and vowel rows by inventory ID, excluding missing Glottocodes and explicitly marginal entries. It counts distinct space-separated labels within each row, ignoring NA. It never treats a label as evidence of its frequency, environment or status as a free alternative.

```sh
python3 -B docs/project/pronunciation-research.py .build/inventory-research/phoible.csv
```
