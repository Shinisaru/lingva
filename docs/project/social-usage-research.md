# Step 8.3 · Register, politeness and social usage

**31 December 2026.** Two linguists compared forms of address with variation across situations and types of request. Each challenged the other to change one feature at a time. Could friends use familiar address during a formal proceeding? Could speakers show respect at home? Their joint recommendation is to vary these independently unless the local language links them. The [generation proposal](social-usage-generation.md) distinguishes frequent choices, explicit restrictions and missing context.

## Does a language need a special polite pronoun?

[Helmbrecht, WALS 45A](https://wals.info/chapter/45) studies politeness in second-person pronouns. Its last category describes a strategy of avoiding pronouns. [Grambank GB415](https://grambank.clld.org/parameters/GB415) asks whether contrasting second-person forms are available within a number category. A speaker can have a choice of pronouns and still prefer a title or a name.

The lead reproduced the politeness specialist’s comparison. In the first percentage column each WALS observation counts equally. In the second, average the shares within each of 85 WALS family labels, giving each label equal weight. The last two columns match each nonempty, unique Glottocode in this WALS sample to a Grambank language ID with an explicit yes or no.

| WALS 45A | Languages | Per language | Per family label | GB415 no | GB415 yes |
| --- | ---: | ---: | ---: | ---: | ---: |
| No contrast | 136 | 65.7% | 82.1% | 55 | 4 |
| Binary | 49 | 23.7% | 11.5% | 10 | 22 |
| Multiple | 15 | 7.2% | 2.1% | 1 | 10 |
| Predominant avoidance | 7 | 3.4% | 4.3% | 0 | 5 |

All five matched avoidance cases have a contrast in Grambank. Even excluding avoidance, 15 of 102 matches differ when comparing presence of a contrast. Coverage, analyses and the treatment of forms borrowed from other grammatical persons can differ. The Grambank table has 1,497 negative, 242 positive and 216 unknown rows. Missing or unknown answers supply no negative evidence.

The lead also compared [Dryer, WALS 101A](https://wals.info/chapter/101) on how simple clauses express pronominal subjects. Among 162 overlapping observations, six belong to the avoidance group. Five often leave pronominal subjects out. Indonesian generally expresses them overtly in this classification. Of 23 observations with frequent omission, 18 are outside the avoidance group. The chapters cover different environments. Give avoidance an available grammatical strategy, which could be a noun phrase. It cannot grant permission to drop a required argument.

The shift under family weighting, small overlap for some choices and geographic clustering discussed in WALS preclude treating these percentages as universal generation rates. A language with no dedicated polite pronoun can have extensive social distinctions elsewhere.

## What changes with the situation?

* [Biber and Conrad, §§1.3–1.3.2](https://assets.cambridge.org/97805218/60604/excerpt/9780521860604_excerpt.pdf#page=9) relate recurring linguistic features to situations of use. Identify the situation independently of the words being evaluated. A feature common in a setting can occur elsewhere.
* [Dixon, Jalnguy examples 1.1–1.2](https://api.pageplace.de/preview/DT0400.9783111464473_A62465251/preview-9783111464473_A62465251.pdf#page=27) shows how a Dyirbal avoidance register uses *ganba* for two distinctions made in ordinary usage, earlier and later today. Tense can distinguish the readings. Preserve both meanings even when one form serves both. [Dixon’s account](https://www.degruyterbrill.com/document/doi/10.1515/9783111464473/html) also motivates a supplied register that changes with who is present. No registry of kin is needed.
* [German *Sie*](https://grammis.ids-mannheim.de/systematische-grammatik/1623) uses a third-person plural verb with one or several addressees. In [French polite *vous*](https://vitrinelinguistique.oqlf.gouv.qc.ca/21705/la-grammaire/ladjectif/accord-de-ladjectif/accord-de-ladjectif-qui-qualifie-un-pronom-personnel/accord-de-ladjectif-avec-un-vous-de-politesse), the adjective remains singular for a single addressee. Check agreement separately at each target and preserve the actual number addressed.
* [Japan’s Agency for Cultural Affairs, chapter 6](https://www.bunka.go.jp/seisaku/kokugo_nihongo/kokugo_shisaku/keigo/chapter6/detail.html) contrasts *ukagau* and *mairu* in a visit. One choice can honor the person visited while another expresses courtesy toward the listener. Check which event participant is being honored. The listener, actor and target of respect can differ. Compare the [four existing Japanese examples](../lingvakit/register-politeness.md#japanese-listener-and-referent).

## Is a question the usual way to make a request?

[Zinken and Ogiermann, 2013, Table 1](https://d-nb.info/1126197297/34#page=7) compared ten hours of recorded domestic interaction per sample. Counts refer to how requests for objects began. Both formats below occur in both samples.

| Sample | Sequences | Simple imperative | Second-person yes/no question | All other formats |
| --- | ---: | ---: | ---: | ---: |
| British English | 87 | 2 | 35 | 50 |
| Polish | 131 | 61 | 13 | 57 |

The two imperative cells sum to 63, consistent with the table and 28.9% of 218. The adjoining prose gives 68. We use the table. The other five rows include nonverbal moves, so these counts cannot serve as a distribution over sentences. The sample starts from known requests. It gives no probability that a particular question is a request and no universal scale of courtesy. A generator can show which forms are usual in a particular example while retaining valid alternatives.

## Reproduction

Use the first two download commands and directory setup in the [morphology evidence](morphology-research.md#reproduction) for the pinned [WALS data](https://github.com/cldf-datasets/wals/tree/81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd) and [Grambank v1.0.3](https://github.com/grambank/grambank/tree/v1.0.3). Run the [comparison](social-usage-research.py) from the workspace with Python 3.10 or later. It checks input hashes, prints the counts in source code order and verifies the transcribed request table totals.

```sh
python3 -B docs/project/social-usage-research.py
```
