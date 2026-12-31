# C02 segment evidence

[Segment evidence v1](segments-v1.json) records the exact-label PHOIBLE comparisons from the approved [sound inventory study](../../sound-inventory-research.md). It uses the PHOIBLE input and parsing rules from the pinned [C01 sound source baseline](../SoundSources/README.md). These are descriptive inventory comparisons for [C02](../../generator-delivery-plan.md#c01c04-and-k01k05--evidence-and-model-support). WALS counts use a separate sample and are outside this calculation.

## Co-listing in inventory descriptions

The observations are 3,018 inventory descriptions with Glottocodes, grouped by the 2,184 codes for the weighting comparison. Two uncoded descriptions and their 64 rows are excluded. In coded inventories, omit tone rows and explicitly marginal consonant or vowel rows. Keep consonant and vowel rows whose marginal status is unknown (NA), with that status reported separately from nonmarginal entries. Include all retained source rows in the row audit. An exact label contributes once to a description even when its source row repeats. A joint cell describes labels that are listed or unlisted after these filters. It makes no claim about sounds outside a description's transcribed label set.

| Exact pair | Both | First only | Second only | Neither |
| --- | ---: | ---: | ---: | ---: |
| b / ɡ | 1,596 | 283 | 73 | 1,066 |
| e / o | 1,668 | 163 | 146 | 1,041 |
| iː / uː | 859 | 96 | 22 | 2,041 |

For each pair the report gives counts and denominators in both directions. For example, 1,596/1,879 descriptions listing b also list ɡ, while 1,596/1,669 descriptions listing ɡ also list b. A conditional proportion measures how often the target is **listed** in descriptions with the selected predictor status. This remains the meaning when the supplied target is unlisted. For equal-Glottocode weighting, divide each inventory's weight by the number of coded inventories with that Glottocode. Descriptions keep their own label sets. Each code contributes a total weight of one across all four cells, even when its descriptions disagree. Counts, weighted masses and proportions are supplied as integers or exact rational strings. These co-listings describe membership anywhere in an inventory. They do not measure adjacency, historical gain or loss, or calibrated odds. [Approved co-listing comparison](../../sound-inventory-research.md#independent-check-using-individual-sounds)

The comparisons preserve the exact Unicode labels. ASCII g does not stand for IPA ɡ, i: does not stand for iː, and a marked vowel does not stand for its unmarked counterpart. Different transcriptions or phonological analyses can produce different labels.

## Five-quality length comparison

Supply a complete vowel-label list with all five exact base vowels a, e, i, o and u. Only their exact long counterparts may be present in addition. This is the study's narrow filter for comparison and does not define equivalent vowels or infer contrast from phonetic duration. Of 3,018 coded inventories, 276 match the premise. The remaining descriptions have missing base labels, other retained vowel labels, or both. The matching descriptions span 245 Glottocodes. The length table uses unweighted inventory counts.

The report preserves the eight observed long counterpart sets individually. Of the 276 descriptions, 157 list none of the long counterparts, 11 list some and 108 list all five. For example, three list exactly aː, iː and uː. A valid input with long eː alone has zero observations in the sample. This sample zero establishes no impossibility. When a base label is missing or any other vowel label is present, the predictor premise fails and the command omits the 276 denominator. For example, aː without a fails, as does adding ɛ alongside all five base vowels. [Approved length comparison](../../sound-inventory-research.md#vowel-length-in-a-five-quality-sample)

## Query and replay

Use complete consonant and vowel labels for a segment query or complete vowel labels for a length query. An exact label missing from a complete list is unlisted for that query. Keep partial or uncertain lists outside these comparisons. Run the two query types separately. The examples below show an exact-pair query, a recorded long set and a vowel set that fails the premise.

~~~sh
python3 -B docs/project/generator-baselines/SegmentEvidence/segment_evidence.py \
  --segments b ɡ a e i o u iː
python3 -B docs/project/generator-baselines/SegmentEvidence/segment_evidence.py \
  --vowels a e i o u aː iː uː
python3 -B docs/project/generator-baselines/SegmentEvidence/segment_evidence.py \
  --vowels a e i o u ɛ
~~~

Run from the checkout root with Python 3.8 or later. This verifier reads only phoible.csv from the supplied cache directory. It verifies the C01 source manifest and verifier identities, the raw CSV pin and the approved PHOIBLE controls. It compares the rebuilt report to segments-v1.json byte for byte before printing a result. The full C01 verifier and original sound study also use the WALS inputs.

~~~sh
python3 -B docs/project/generator-baselines/SegmentEvidence/segment_evidence.py .build/inventory-research
python3 -B -O docs/project/generator-baselines/SegmentEvidence/segment_evidence.py .build/inventory-research
python3 -B -m unittest discover -s docs/project/generator-baselines/SegmentEvidence -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/SegmentEvidence -v
~~~

Credit Steven Moran and Daniel McCloy (eds.), *PHOIBLE 2.0* (2019), and the underlying inventory descriptions identified through the release. The exact table and provenance pins are recorded in the C01 manifest. Keep the upstream table in the local build directory. [PHOIBLE](https://phoible.org/) · [PHOIBLE 2.0 release](https://github.com/phoible/dev/releases/tag/v2.0) · [C01 source manifest](../SoundSources/sources-v1.json)
