# C02 diphthong evidence

[Diphthong evidence v1](diphthongs-v1.json) records the positive movement sets and their counts from the published [diphthong inventory study](../../diphthong-inventory-research.md). It uses the pinned [C01 sound sources](../SoundSources/README.md) and supports the [C02 evidence work](../../generator-delivery-plan.md#c01c04-and-k01k05--evidence-and-model-support). The tables are descriptive. Generation, calibration and live editing remain separate.

## Count the movements

The published proxy groups PHOIBLE rows by inventory ID, excludes two inventories without a Glottocode and ignores explicitly marginal entries. Vowel entries with unknown marginality remain eligible. The study keeps labels with exactly two different IPA vowel base letters and counts each ordered pair once per description. Diacritics may distinguish transcribed qualities that the proxy merges. Repeated bases, three-vowel labels and consonant glides fall outside the rule. The proxy uses entries classified as vowels and cannot settle how a language analyses sequences, glides or syllable boundaries. [Published method and sensitivity](../../diphthong-inventory-research.md#method-and-sensitivity)

Of 3,018 coded inventories, 321 have at least one match and 2,697 have zero proxy matches. There are 2,184 codes, 243 with at least one positive record. Of those, 76 also have a zero record. The report retains the four published counting rules, the base-pair size histogram, and all 239 observed nonempty complete sets. The median positive size is four and the largest observed size is 31. The bands cover the positive descriptions.

| Band | Movements | Descriptions out of 321 |
| --- | ---: | ---: |
| Small | 1–2 | 86 |
| Medium | 3–5 | 133 |
| Large | 6 or more | 102 |

For the published sensitivity by code, each positive code contributes total weight one across its positive descriptions. The exact masses sum to 243. These denominators describe the surveyed records. A zero match can reflect an analysis or transcription that differs from the proxy. The zero-count category supplies no probability for choosing None. [Published discussion of None](../../diphthong-inventory-research.md#why-the-probability-of-none-remains-open)

## Compare a supplied set

Supply the complete set of ordered base-pair tokens with a single --movements option. Listing order among the tokens is immaterial. The direction within a token matters. For example, ai and ia are distinct. An exact match means the description has the same complete set **after applying the proxy**. Containment includes exact matches and descriptions with additional movements. Only an exact match supplies positive complete-set evidence under R57.

| Supplied set | Exact matches | Containing descriptions | Containing with additional movements |
| --- | ---: | ---: | ---: |
| ai au | 11 | 86 | 75 |
| ai au oi | 1 | 31 | 30 |
| ai au eu | 0 | 25 | 25 |
| ai au io | 0 | 6 | 6 |

The oi example is documented in [PHOIBLE inventory 1144](https://phoible.org/inventories/view/1144). The eu example has no exact match even though all three movements occur together in 25 descriptions. An eligible input with no exact or containing descriptions reports a sample zero. For example, ɶy uses permitted base letters and has no match. Query tokens require two different letters from the published vowel alphabet. Reject marks, out-of-alphabet letters, repeated bases, duplicate tokens and unknown entries. This query compares nonempty sets. Use the full replay to see study-level counts. [Published complete-set comparison](../../diphthong-inventory-research.md#how-often-do-complete-sets-recur)

The query requires no list of standalone vowels. In 116 of the 321 positive descriptions, an endpoint has no matching retained standalone base letter under the study's filter. For example, a is unmatched in the reference description that includes aɪ and aʊ. This observation concerns recorded base letters. The comparison keeps these movements eligible and makes no inference about which standalone qualities the language has. [English RP, PHOIBLE inventory 2252](https://phoible.org/inventories/view/2252) · [Approved R56 and R57](../../requirements.md#approved-scope-from-the-project-owner)

## Replay and attribution

Run from the checkout root with Python 3.8 or later. This verifier uses only phoible.csv from the supplied cache directory. It verifies the C01 source and study identities and the CSV hash. It checks the rebuilt aggregate against diphthongs-v1.json byte for byte before returning a report. The query output gives exact, containing and strictly containing counts and the positive denominator. Request comparisons consecutively to inspect the approved edit controls.

~~~sh
python3 -B docs/project/generator-baselines/DiphthongEvidence/diphthong_evidence.py .build/inventory-research
python3 -B -O docs/project/generator-baselines/DiphthongEvidence/diphthong_evidence.py .build/inventory-research
python3 -B docs/project/generator-baselines/DiphthongEvidence/diphthong_evidence.py --movements ai au oi
python3 -B docs/project/generator-baselines/DiphthongEvidence/diphthong_evidence.py --movements ai au eu
python3 -B -m unittest discover -s docs/project/generator-baselines/DiphthongEvidence -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/DiphthongEvidence -v
~~~

Credit Steven Moran and Daniel McCloy (eds.), *PHOIBLE 2.0* (2019), and the underlying inventory descriptions identified through the release. Keep upstream tables in the local build folder. [PHOIBLE](https://phoible.org/) · [PHOIBLE 2.0 release](https://github.com/phoible/dev/releases/tag/v2.0) · [C01 manifest](../SoundSources/sources-v1.json)
