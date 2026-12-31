# Which meanings does a community need?

Two linguists independently reviewed cultural relevance and historical change, exchanged counterexamples and reconciled their recommendations. This is evidence for the [Step 6.5 proposal](vocabulary-applicability.md). The [approved direction](vocabulary-applicability.md#approved-direction) permits generated exposure through contact. The evidence below establishes linguistic possibilities and leaves generation rates open.

## A thing can be absent while the meaning is useful

[Haspelmath and Tadmor, §4, p. 10](https://api.pageplace.de/preview/DT0400.9783110218442_A15268471/preview-9783110218442_A15268471.pdf#page=32) distinguish missing information, a meaning irrelevant to speakers and a relevant meaning with no direct lexical equivalent. Their Indonesian pasture example illustrates description by a phrase. These outcomes need separate treatment in a coverage report.

In [Patience Epps’s Hup vocabulary](https://wold.clld.org/vocabulary/39), horses were known largely through pictures and secondhand reports. [Four records](https://github.com/lexibank/wold/blob/v4.2/cldf/forms.csv#L7706) share the word ID for *kawádu*. Speakers can specify sex or age to distinguish a stallion, mare or foal. The [comparative prompt](https://wold.clld.org/meaning/3-41) illustrates a mounted police officer. Including the meaning “horse” carries no requirement to generate a police force, riders, four separate roots or even a horse in the local environment.

### Check against the reference catalogue

The [World Loanword Database 4.2](https://github.com/lexibank/wold/tree/v4.2/cldf) core list has 1,281 prompts matching 1,280 of our [1,317 comparison IDs](ancestral-roots-research.md#wider-coverage-review) by exact Concepticon ID. The table counts matching form records by the source’s [salience field](https://wold.clld.org/terms).

| Recorded assessment | Forms |
| --- | ---: |
| Blank | 42,956 |
| Present before contact | 7,314 |
| Present only since contact | 3,748 |
| No information | 2,852 |
| Absent | 195 |
| Not applicable | 30 |
| Total | 57,095 |

The 195 records marked absent cover **25 vocabularies and 124 comparison IDs**. They represent 187 vocabulary–meaning pairs and 184 vocabulary–word pairs. For 93 meanings, including horse, separate vocabularies witness all three presence assessments. For each of the three assessments we required a witness without a competing explicit presence assessment for that meaning.

These are records for documented forms. Several can represent one word, and most assessments are blank. This sample establishes that speakers can discuss absent things. It cannot tell us the probability that a fictional community needs a given meaning. A blank assessment, a missing form and an explicit statement of ignorance must stay distinct.

## Why the catalogue needs local interpretation

- **Review groups.** [Concepticon 3.5.0](https://github.com/concepticon/concepticon-data/blob/v3.5.0/concepticondata/concepticon.tsv) assigns the combined catalogue to 24 fields. Its only “Modern world” entry in our set is walking stick (1296). Eleven [IDS prompts](https://github.com/intercontinental-dictionary-series/ids/blob/v4.4/cldf/parameters.csv) concerning fish and fishing span three fields covering 217 IDs, including cannon or gun (3203). The eleven prompts are an illustrative selection. Using entire fields as switches would change unrelated meanings.
- **Material.** The [fishhook definition](https://concepticon.clld.org/parameters/1074) specifies metal. [Te Papa’s Māori matau](https://collections.tepapa.govt.nz/object/614663) is made of bone. A community may need a word for a hook made of bone while the exact metal comparison is outside scope. Preserve the comparison and record the local meaning and its relationship separately.
- **People.** The pinned definitions for person (683) and elf or fairy (3206) specify a human and a mythical being respectively. A fictional setting can distinguish humans, all persons and a living people called Elves. A family label cannot decide which of these speakers discuss.

## What changed during review

The cultural reviewer dropped the idea of using source fields as automatic switches. The historical reviewer separated a practice having existed from the knowledge available to later speakers. The reviewers agreed to preserve existing words while withdrawing unsupported present-day examples. A surviving idiom alone provides insufficient evidence for the literal sense. They also identified an ordering issue. Writing can affect the need for vocabulary before spelling conventions exist. Establish its presence and timing first and leave spelling to Step 8.1.

## Reproduction

From the repository root, prepare and verify the [catalogue sources](../../data/common-concepts/README.md#attribution-and-verification) and download the WOLD archive using the first download in [contact research](contact-research.md#reproduction). Run the [audit](vocabulary-applicability-research.py) with Python 3.10 or later. It reuses the catalogue union and the WOLD table hash checks. It reads no remote data.

```sh
python3 -B data/common-concepts/validate.py .build/m3-sources
python3 -B docs/project/ancestral-roots-research.py
python3 -B docs/project/vocabulary-applicability-research.py
```
