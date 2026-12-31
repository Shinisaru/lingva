# Applicability evidence

This offline baseline for [Step 6.5](../../vocabulary-applicability.md) replays the [published applicability audit](../../vocabulary-applicability-research.md) for all 1,317 [C01 comparison IDs](../C01/README.md). [The frozen result](results-v1.json) contains derived counts and source IDs. The source definitions, editorial applicability under R61 and R85–86, and a community's local interpretation each require their own evidence. The index supplies comparison evidence only.

## Joins and denominators

The key is the exact Concepticon 3.5.0 ID. C01 membership comes from the union of IDS, Lingva M3 and Leipzig–Jakarta mappings. Key prompts retain their own namespace and document IDS coverage. C01 pins the source tables, checks the IDS–Key crosswalk and verifies a digest of the numeric ID set. Identical text creates no join. IDS prompts `5-440` and `5-450`, their two Key counterparts and WOLD core prompts `5-44` and `5-45` all remain separately addressable under ID `1833`. Its WOLD prompt counts are 27 and 35.

| Unit | Coverage |
| --- | ---: |
| C01 comparison IDs | 1,317 |
| WOLD core prompts | 1,460 |
| WOLD core prompts joined to C01 | 1,281 |
| C01 IDs joined to WOLD core prompts | 1,280 |
| Form records joined through those prompts | 57,095 |
| WOLD vocabularies with a joined record | 41 |
| Vocabulary–WOLD-prompt pairs | 47,176 |
| Vocabulary–comparison-meaning pairs | 47,155 |
| Vocabulary–word pairs | 51,862 |

Of the 179 WOLD core prompts outside the join, 178 map outside C01 and one has a blank Concepticon mapping. All 1,281 matched prompts have form records in this release. Of the 1,317 C01 IDs, 37 have no exact WOLD core prompt. ID `3203` is one. A matched prompt with zero records would retain its prompt ID and zero count. A match with recorded forms and blank assessment is different again, as ID `1130` shows. IDs outside C01 have no index evidence. Count pairs within their named scopes, for example word IDs within a vocabulary. One word can contribute distinct meaning or prompt pairs.

| WOLD salience assessment on the form record | JSON key | Form records |
| --- | --- | ---: |
| Blank | `blank` | 42,956 |
| Present in pre-contact environment | `pre_contact` | 7,314 |
| Present only since contact | `since_contact` | 3,748 |
| No information | `no_information` | 2,852 |
| Not present | `absent` | 195 |
| Not applicable | `not_applicable` | 30 |

Counts in each comparison row are sparse. For an ID with matched records an omitted assessment key means zero joined records with that assessment. A blank assessment is an actual empty source field. “No information” is an explicit assessment about the referent in the reported environment. It gives no evidence that speakers were unaware of it. “Not applicable” is a source assessment. Applicability in an authored setting is a separate editorial decision.

The 195 absent records cover 25 vocabularies, 124 comparison IDs, 187 vocabulary–meaning pairs and 184 vocabulary–word pairs. An uncontested presence witness is a vocabulary with exactly one of the three explicit presence states for an ID, pooling that vocabulary's prompts and forms. A second explicit presence state disqualifies that vocabulary for that ID. Blank, no information and not applicable contribute no presence state. There are 120 vocabulary–meaning pairs with competing explicit presence states and 93 IDs with separate uncontested witnesses for all three states.

## Controls for interpretation

- **Referents and expressions.** Hup form IDs `Hup-3-41-1`, `Hup-3-42-1`, `Hup-3-44-1` and `Hup-3-45-1` map to `615`, `936`, `938` and `1647`. All four have an explicit absence assessment and share one Hup word ID. Patience Epps's account explains that speakers knew of horses through pictures and secondhand reports. An absent referent can be discussable without an extra lexical root for each prompt. [Epps's Hup vocabulary](https://wold.clld.org/vocabulary/39).
- **Field spillover.** The 11 IDS fishing prompts touch fields with 80, 97 and 40 comparison IDs, 217 in all. Cannon or gun (`3203`) belongs to a touched field but is outside the 11 mapped IDs. Walking stick (`1296`) is the sole member of the Modern world field in the sample. This illustrates the limits of editorial field switches. The documented metal-fishhook comparison (`1074`) and a locally useful bone hook can both be represented by keeping the comparison and its local relationship separate. [Published field and local-meaning controls](../../vocabulary-applicability-research.md#why-the-catalogue-needs-local-interpretation).

These are documented forms in a pinned comparative sample. Missing records, explicit absence and presence counts provide neither availability rates for a fictional community nor a test of whether a community needs a meaning. The controls supply no generation defaults.

## Offline reproduction

Use Python 3.10 or later from the repository root with the [pinned C01 inputs](../C01/README.md) and `.build/morphology-research/wold.zip` from the [WOLD 4.2 contact study](../../contact-research.md#reproduction). The command verifies C01, the archive and three WOLD CSV members, then compares the rebuilt JSON byte for byte with the frozen result. `--id` takes one canonical decimal Concepticon ID. It distinguishes an exact indexed match, a C01 ID without overlap and an ID outside C01. Missing inputs or changed source or result bytes fail before any report is written.

```sh
python3 -B docs/project/generator-baselines/ApplicabilityEvidence/applicability.py
python3 -BO docs/project/generator-baselines/ApplicabilityEvidence/applicability.py --id 615
python3 -B -m unittest discover -s docs/project/generator-baselines/ApplicabilityEvidence
python3 -BO -m unittest discover -s docs/project/generator-baselines/ApplicabilityEvidence
```

[The C01 source manifest](../C01/sources-v1.json) and [attribution index](../../../../data/common-concepts/sources.json) credit Concepticon 3.5.0, IDS CLDF 4.4, Key, Tadmor's Leipzig–Jakarta list and the Lingva M3 editorial additions. WOLD attribution goes to Martin Haspelmath and Uri Tadmor, eds. (2009), *World Loanword Database*, Leipzig, Max Planck Institute for Evolutionary Anthropology, and the individual vocabulary contributors. The pinned release marks the data CC BY 4.0. [WOLD 4.2 CLDF and attribution](https://github.com/lexibank/wold/tree/v4.2) · [WOLD terms and salience](https://wold.clld.org/terms) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
