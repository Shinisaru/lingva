# Step 6.5 · Which meanings can share an expression?

**Linguistic review, 31 December 2026.** Two linguists checked contrasting examples and compared conclusions. The lead screened the approved [reference catalogue](ancestral-roots-research.md#wider-coverage-review) against [CLICS⁴ v1.0, Tjuka, Forkel, Rzymski and List](https://zenodo.org/records/19608447). The Product Manager approved using linguistically reviewed patterns in generation under [R63](requirements.md#approved-scope-from-the-project-owner).

**Approved approach.** Keep the meaning IDs separate. Use the evidence to suggest cases where a community might use a single expression. Check the actual senses, forms and context before treating them as one word. A claim about a shared ancestral root requires additional historical evidence.

## What the sources establish

- **One expression with related uses.** In Hawaiian, [*mahina*](https://wehe.hilo.hawaii.edu/?q=mahina) can refer to the moon and a month. WOLD and IDS independently record the match in CLICS source varieties 6 and 202. Both describe Hawaiian. A fictional community reckoning months by the moon could use this pattern.
- **Same sound, different meanings.** Turkish [*yüz*](https://clics.clld.org/edges/1560-1634) occurs for both face and a hundred. [Sultanzade, p. 191](https://www.tdkbelleten.gov.tr/tam-metin-pdf/1041/tur#page=27) treats these as homonyms. All six matching records belong to one family. Preserve independent lexical identities in this example.
- **A single ambiguous question.** In [Xuzhang](https://clics.clld.org/edges/1673-1277), rows 407-arm-1 and 407-hand-1 share one local source item asking about arm or hand. The two separately elicited records ending in -2 have different forms. Treat the broad prompt as insufficient evidence of sharing. In contrast, the separate Czech prompts in record 279 yield *ruka*, consistent with [WALS 129](https://wals.info/chapter/129).
- **Three equal forms still need interpretation.** The Hawaiian [*lima* entry](https://wehe.hilo.hawaii.edu/?l=&q=lima) groups hand and arm under a noun sense and lists five separately as a numeral. The original values in record 6 mark the distinction even though the transcriptions coincide. [Historical comparative evidence](https://acd.clld.org/cognatesets/30365) raises additional questions about morphology. Neither a shared transcription nor a chain of pairwise links decides ancestry.
- **An exact match can miss a relationship.** The Hawaiian [*lāʻau* entry](https://wehe.hilo.hawaii.edu/?q=l%C4%81%CA%BBau) covers tree, wood and forest. Record 202 matches tree and wood, but its forest answers include a longer expression and alternatives. A generator should allow a common base, a compound or a different term. An absent edge cannot prohibit an author's choice.

## Catalogue screening

Of 1,317 comparison IDs, 1,261 occur in the pinned CLICS concept table. The other 56 have unknown coverage there. For 34,509 published pairs inside that overlap, all 121,843 linked form pairs share their ordered segment transcription. In 8,670 pairs the literal form fields differ. Matching written strings would miss them. Normalization can also hide distinctions in the original records.

For this screen, a direct record has a local source ID and no broader source concept marked in `ConceptInSource`. Require two distinct source IDs within a single source variety. Count a variety once per pair even with several matching forms. Of the 34,509 pairs, 5,995 retain direct matches in at least two recorded families, 26,840 in one and 1,674 in zero recorded families. These are counts of candidates for review. A qualifying record can still represent homophony, shared transcription conventions, contact or an ambiguous translation.

The eight checks below show how coverage affects interpretation. The denominator counts source varieties with direct records for both meanings. Glottocodes group repeated descriptions of the same language where identified. Family counts capture breadth and do not establish independent historical events.

| Meanings | Published form pairs | Source varieties matching before screening | Direct matches / covered varieties | Matching Glottocodes | Matching families |
| --- | ---: | ---: | ---: | ---: | ---: |
| Arm and hand | 596 | 536 | 217 / 944 | 176 | 47 |
| Hand and five | 112 | 110 | 110 / 2,060 | 71 | 6 |
| Arm and five | 13 | 13 | 13 / 1,016 | 11 | 2 |
| Wood and tree | 323 | 319 | 319 / 1,012 | 256 | 58 |
| Forest and wood | 22 | 22 | 22 / 703 | 20 | 8 |
| Forest and tree | 27 | 27 | 27 / 1,536 | 23 | 11 |
| Moon and month | 433 | 430 | 430 / 688 | 319 | 60 |
| Face and hundred | 6 | 6 | 6 / 868 | 6 | 1 |

**Data caution.** In the [v1.0 tables](https://github.com/clics/clics4/tree/v1.0/cldf), the binary values for Hawaiian variety 202 and wood/tree pair 2308 include both 1 and 0. The positive observation has a direct witness. The screen therefore uses the linked positive pairs and derives coverage from forms. It never uses a zero as evidence that speakers distinguish two meanings. The [CLICS methods paper](https://aclanthology.org/2025.iwcs-main.1/) describes an earlier release. All figures here use the pinned release with 3,447 source varieties.

## Consequences for generation

1. Prioritize recurring matches for linguistic review. Retain the source variety, original labels and source forms alongside the comparison IDs. Treat unsupported or conflicting cases as unresolved.
2. Where a dictionary or analysis supports the grouping, record the circumstances in which it makes sense and the alternatives. Check the entire grouping if more than two meanings are involved. A culture-specific extension can supply the relevant context.
3. Preserve separate options for a shared word, related words built from a common base, unrelated homophones and a longer expression. Respect author edits. Keep origin, direction of change and timing explicit in the lineage.
4. Never turn the fractions above into generation probabilities. The full catalogue was screened mechanically. The case studies received individual linguistic review. Apply the same linguistic review to further groupings before using them in generation.

## Reproduction

Prepare the [catalogue sources](../../data/common-concepts/README.md#attribution-and-verification). Fetch the five upstream files from the exact v1.0 revision into the ignored workspace directory. The [review script](clics-review.py) checks file digests, normalizing line endings for the language table, and verifies the indexed source witnesses and contradictory values. Run from the workspace root with Python 3.10 or later.

```sh
mkdir -p .build/clics-review
curl -fsSL 'https://raw.githubusercontent.com/clics/clics4/1ddece619d026d7fc11a4dcab3fa71ecd059efe7/cldf/{languages.csv,concepts.csv.zip,forms.csv.zip,colexifications.csv.zip,values.csv.zip}' -o '.build/clics-review/#1'
python3 -B data/common-concepts/validate.py .build/m3-sources
python3 -B docs/project/ancestral-roots-research.py
python3 -B docs/project/clics-review.py
```

The upstream files remain local research inputs. The screen cannot replace dictionary and historical checks.
