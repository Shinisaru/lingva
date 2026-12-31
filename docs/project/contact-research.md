# Step 7.9 · Evidence for borrowing and contact

**31 December 2026.** The two linguists reviewed vocabulary and donor histories alongside sound adaptation, names and productive word formation. They challenged each other’s proposals with a single contact, multiple overlapping contacts and a productive affix acquired without a series of borrowed words. Both favour a recipient’s own borrowing schedule with diminishing returns from additional relevant contacts. The [proposal](contact-generation.md) distinguishes that design choice from the observations below.

## Does the subject help identify the donor?

The [Step 7.3 comparison](evolution-research.md#what-helps-select-possible-loans) asked which meanings showed more evidence of borrowing. Here we start with a recorded loan and ask which immediate donor supplied it.

We joined [WOLD 4.2](https://github.com/lexibank/wold/tree/v4.2) core forms flagged as loans to their source records by target form ID. The 14,965 forms represent 13,952 distinct recipient and word ID pairs. Counting each pair once, 10,415 have immediate source records only, 2,758 have both immediate and earlier records, 641 have earlier records only and 138 have neither. A source record can be uncertain. For example, [Ross’s Takia vocabulary](https://wold.clld.org/vocabulary/29) records *presiden* under form `Takia-23-31-1`. Source rows 1538 and 13008 give Tok Pisin as immediate donor and English as an earlier source. The [WOLD definitions](https://wold.clld.org/terms) also distinguish repeated contact with the same donor at different stages.

For prediction, require one semantic field and at least one immediate source record, all immediate records certain and identifying the same nonempty donor code. This retains 12,226 words in 41 recipient languages. The 38 recipients with at least two donor codes contribute 11,461 words.

Hold out each word in turn. Estimate donor shares from the remaining words in that recipient. Compare with the shares in the held-out word’s field, adding a small number of observations distributed according to the overall training shares. For a field with no examples, this gives the overall prediction. Sum squared errors across donors for each word, average within each recipient and then give each recipient equal weight.

| Prediction | Mean squared error, lower is better | Recipients improved over overall |
| --- | ---: | ---: |
| Overall donor shares | .523248 | — |
| Field with weight 5 on overall shares | .485868 | 29 of 38 |
| Field with weight 10 | .485697 | 30 of 38 |
| Field with weight 20 | .489789 | 34 of 38 |

Field information helps distinguish donors already represented in a vocabulary. Use it to guide selection among plausible contacts. These fields only approximate social activities. Related words, periods, families and documentation practices can overlap between training and test. This test cannot establish how often contact results in a loan, how strong contact was or whether an unrecorded donor was available.

## What can cross the boundary?

* **Meanings and forms.** [Polish *mysz*](https://pbc.up.krakow.pl/Content/5198/Alicja%20Witalisz%2C%20English%20semantic%20loans%20in%20Polish.pdf#page=7) acquired the computer sense of English *mouse*. Preserve the local word and identify the transferred sense. [Te Aka](https://maoridictionary.co.nz/word/1059) records *Hēmi* as a borrowed personal name. Local naming use and reference to a visitor require separate evidence.
* **A sound in a new position.** [Shaw](https://bpb-us-w2.wpmucdn.com/campuspress.yale.edu/dist/e/1695/files/2017/04/SHAW_ICPhS_2007-21l0aux.pdf#page=1) contrasts the older Japanese adaptation of *team* with later loans retaining a distinction before /i/ already available elsewhere. Check whether a sound is new or its permitted environments have expanded.
* **A reusable marker.** [Seifart, §3.1](https://www.lsadc.org/Files/Language/Language%202015/91.3_02Seifart.pdf#page=6) presents evidence for direct borrowing of the Visayan ordinal prefix *ika-* in Chavacano, as in *ika-dos*. Alternatively, speakers can recognize a pattern in previously borrowed words and apply it to local stems. No universal minimum number of prior loans follows.
* **Forms of contact.** [Thomason](https://public.websites.umich.edu/~thomason/papers/typech.pdf#page=2) describes language shift with phonological effects and few loanwords. A high volume of traded goods alone gives little evidence of knowledge of a donor’s word formation. Use exposure relevant to the specific process.

## Can one contact have different sound outcomes?

[Grossman, Eisen, Nikolaev and Moran’s SegBo](https://aclanthology.org/2020.lrec-1.654/) records borrowed sounds and their distribution. In the [v1.0.0 source table](https://github.com/segbo-db/segbo/tree/f43c823f0ba7e5061c3f7306175ae3f4161f7522/data), 1,666 observations cover 531 inventory IDs. Among 867 rows labelled new phoneme, 746 are marked as occurring only in loans, 50 mostly in loans, 46 also elsewhere and 25 unknown.

Restrict to a single donor code of four lowercase letters and four digits. Of 381 inventory and donor pairs, 40 include both loan-only and wider distributions. Keeping only rows classified as a new phoneme, a previously predictable sound becoming contrastive or another distribution change gives 33 of 331 pairs. In inventory 1, the Abau entries attributed to Tok Pisin include a loan-only affricate and a previously predictable [t] acquiring contrastive status. Such pairs may span several encounters. Neither the sample nor the subset of classified records represents all attempted loans.

## How much should another contact change the outcome?

[D114](architecture.md#decision-register) records the approval of A. The numerical settings below remain illustrative. Compare three trial schedules with a mean of three borrowing opportunities at Moderate, equal contact strength of one and all prerequisites met. The values are expected events before any final validation failures. One event can affect more than one word.

| Equally strong eligible contacts | A · Diminishing returns | B · Strongest sets the total | C · Separate schedules |
| ---: | ---: | ---: | ---: |
| 0 | 0 | 0 | 0 |
| 1 | 1.5 | 1.5 | 1.5 |
| 2 | 2 | 1.5 | 3 |
| 5 | 2.5 | 1.5 | 7.5 |
| 20 | 2.86 | 1.5 | 30 |

A uses the sum of relevant contact weights, B the maximum. For either, a weight of W gives uptake probability W / (1 + W). C applies this separately to each contact with its own scheduled draws. With just one contact all three respond to changing strength. At weights 0.25, 1 and 4 the means are 0.6, 1.5 and 2.4. The formula and strength values are illustrative design parameters. None is a measured historical rate or a target loan percentage.

## Reproduction

Run the [research script](contact-research.py) from the workspace with Python 3.10 or later. It checks hashes for the input tables and reuses the [WOLD loader](morphology-research.py). See [WOLD attribution](https://wold.clld.org/) and [SegBo data and CC BY-SA 4.0 licence](https://github.com/segbo-db/segbo/tree/f43c823f0ba7e5061c3f7306175ae3f4161f7522). The tables above are derived summaries.

```sh
mkdir -p .build/contact-research .build/morphology-research
curl -fsSL https://codeload.github.com/lexibank/wold/zip/refs/tags/v4.2 -o .build/morphology-research/wold.zip
curl -fsSL https://codeload.github.com/segbo-db/segbo/zip/refs/tags/v1.0.0 -o .build/contact-research/segbo.zip
python3 -B docs/project/contact-research.py
```
