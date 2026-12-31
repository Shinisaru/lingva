# How often should changes arise and how broad should they be?

**Step 7.3 · Research, 31 December 2026.** See the [generation proposal](evolution-generation.md) for the controls. [R71–R72](requirements.md#approved-scope-from-the-project-owner) cover independent controls, the exclusion of duration and the approved provisional magnitude probabilities. The branch counts remain experimental.

Two linguists independently reviewed sound and vocabulary change, and grammar and borrowing. They compared their findings, including the effect of applying the same opportunity count to every domain. Both recommend testing counts for a whole branch and choosing the scope of each proposal separately. The lead checked the arithmetic, simulated both scope settings and replayed the grammaticalization and loanword data below.

**The evidence is strongest for choosing among changes once the relevant conditions exist.** The studies count different things, including sound changes, cognates, constructions and recorded loans. None observes comparable undated branches with all five domains and the proposed magnitude classes. A fictional branch has no fixed length. Its frequency scale is a product setting. Assigning historical precision to a table of branch counts would be misleading.

## What the sources support

| Domain | Evidence | Consequence for generation |
| --- | --- | --- |
| Sound change | [Beguš, §4](https://www.cambridge.org/core/journals/phonology/article/estimating-historical-probabilities-of-natural-and-unnatural-processes/CAC83CE585B82836CBC0D3A4BCDF17EB) reports roughly 38 cases of intervocalic voicing including postvocalic voicing, 28 of postnasal voicing and 24 of final devoicing in the underlying survey. Those counts pool changes affecting different sets of stops. | Condition on the presence of the relevant sounds and positions. Use comparable directional evidence to rank possible changes. A pooled count cannot determine the scope of the next innovation. |
| Vocabulary | [Pagel, Atkinson and Meade](https://www.nature.com/articles/nature06176) found slower replacement of frequently used vocabulary in Indo-European. [Greenhill et al., p. 4](https://pure.mpg.de/rest/items/item_2486383/component/file_2486705/content#page=4) found no significant association between the two studies' estimated rates across 146 matched meanings, with methodological differences possible. | Prefer retaining frequent words when comparable usage evidence exists. Leave unknown usage neutral. A concept's presence in the starter catalogue supplies no usage count. |
| Morphology | [Cuskley et al.](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0102882) found 81 active English verb roots in their core sample and changes toward both regular and irregular forms. [Greenhill et al.](https://pubmed.ncbi.nlm.nih.gov/29073028/) estimated differing rates across features in 81 Austronesian languages. | Allow change in either direction. A tendency to change frequently says little about how widely one change applies. |
| Syntax | [Maurits and Griffiths, p. 3](https://cocosci.princeton.edu/lmaurits/RootsOfSyntaxWithBayesianPhylogenetics.pdf#page=3) estimated that a dominant subject–object–verb order was about 3.5 times as likely to shift to subject–verb–object as to verb–subject–object in their model. | Use the preference cautiously if those alternatives are both possible. A dominant order can change as speakers extend an existing alternative. The comparison supplies no probability that any particular branch changes order. |
| Contact | [Seifart](https://dare.uva.nl/id/5b4c8ba8-711b-405b-8177-e416e0bcc438) documents both direct and indirect routes to a borrowed affix. [WOLD](https://wold.clld.org/terms) distinguishes insertion, coexistence, replacement and unknown effects. | Permit a directly borrowed affix or a later extension from loanwords to native stems. Preserve the difference between borrowing a word and acquiring a productive rule. |

## Do different effects always travel together?

The [MAGRAM data](https://github.com/cldf-datasets/magram/tree/50b8ecc53a9c2c4ba5e1c02d6d068458280601ed) record eight dimensions of change along 992 paths by which expressions developed grammatical uses. We compared the change flags for each path, independently of the final form's grade.

| Pair of changes | Neither | First only | Second only | Both |
| --- | ---: | ---: | ---: | ---: |
| Semantic integrity and phonetic reduction | 142 | 687 | 22 | 141 |
| Bondedness and phonetic reduction | 675 | 154 | 73 | 90 |

For example, 687 paths show a change in semantic integrity without recorded phonetic reduction. A word can acquire a grammatical function while keeping its pronunciation. Check the conditioning for shortening, attachment and further spread separately. One recorded path may summarize several events. The number of changed flags cannot establish the number or magnitude of those events.

## What helps select possible loans?

We tested three ways to predict the recorded borrowing evidence in [WOLD 4.2](https://github.com/lexibank/wold/tree/v4.2). Use its own 1,460 core meanings. These differ from the project's 1,317 concepts. Match meanings explicitly before applying any evidence to a generated variety.

For each of 52,844 observed language–meaning pairs in 41 languages, average the [borrowed scores](https://wold.clld.org/terms) of distinct word IDs. Hold out each of 24 family labels in turn. Divide one unit of weight equally among each training family's observed pairs, then predict the held-out scores using the overall mean, the semantic field or the meaning. Back off to field and then overall when training observations are missing. Average squared error within each held-out family and then across families.

| Prediction | Mean squared error | Families improved over overall |
| --- | ---: | ---: |
| Overall | .144041 | — |
| Semantic field | .133052 | 19 of 24 |
| Individual meaning | .118359 | 21 of 24 |

Meaning improved on field in 22 of 24 families. This supports a preference for evidence about a specific meaning once contact and donor availability have been established. The scores reflect evidence for historical borrowing in recorded vocabularies. They cannot establish a probability per encounter, an event count or its exact date.

Among core form rows flagged as loans, 5,302 record insertion, 2,871 coexistence, 2,022 replacement and 4,770 no effect information. These are form rows and can repeat a word. Keep unknown effects unresolved. No automatic replacement of a native word follows from borrowing.

## Sensitivity of the proposed settings

The first sketch used 5, 15, 40 and 100 opportunities and a 70%, 24%, 5%, 1% mix from local through system-wide. Neither table has historical calibration. Both specialists proposed testing this sketch as a baseline. With independent Poisson draws and total mean λ, the chance of at least one proposal in a scope with probability p is `1 − exp(−λp)`. These calculations precede the checks for eligibility, author locks or contact.

| Average opportunities on the whole branch | No opportunities in one area at equal shares | At least one of the top two scopes at 6% | System-wide at 1% | System-wide at 0.1% |
| ---: | ---: | ---: | ---: | ---: |
| 5 | 36.79% | 25.92% | 4.88% | 0.50% |
| 15 | 4.98% | 59.34% | 13.93% | 1.49% |
| 40 | 0.03% | 90.93% | 32.97% | 3.92% |
| 100 | <0.01% | 99.75% | 63.21% | 9.52% |

Using 15 per area instead of 15 across five areas would raise the chance of a system-wide proposal from 13.93% to 52.76% at the original 1%. Even the lowest original setting leaves only a 0.67% chance of no proposals anywhere. A mean of one gives 36.79% if a test needs quieter branches. An entirely unchanged branch can also result from blocked proposals.

The [approved provisional distribution](evolution-generation.md#author-controls) transfers 0.9 percentage points from the highest scope to local changes. This keeps a direct system-wide proposal below one branch in ten even at a mean of 100. That is a design preference for testing. Several ordinary innovations can still combine into a substantial transformation.

In a seeded check of 50,000 branches per setting, the observed proportions with a system-wide proposal under the original mix were 4.94%, 13.92%, 32.66% and 63.32%. With the lower weight they were 0.57%, 1.49%, 3.96% and 9.28%. This tests the arithmetic of independent draws. It supplies no evidence that the generated events are historically plausible.

## Reproduction

Run the [research script](evolution-research.py) from the workspace root with Python 3.10 or later. It checks the MAGRAM construction-value table and uses the existing [WOLD digest checks](morphology-research.py). Keep the source archives in the ignored build directory. See the linked releases for attribution and licensing.

```sh
mkdir -p .build/evolution-research .build/morphology-research
curl -fsSL https://codeload.github.com/cldf-datasets/magram/zip/50b8ecc53a9c2c4ba5e1c02d6d068458280601ed -o .build/evolution-research/magram.zip
curl -fsSL https://codeload.github.com/lexibank/wold/zip/refs/tags/v4.2 -o .build/morphology-research/wold.zip
python3 -B docs/project/evolution-research.py
```
