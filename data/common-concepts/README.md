# Starter list of everyday concepts

**Postponed M3 checkpoint.** The project is completing the language-modeling toolkit before deciding how generation will use it. This data and its validation are preserved for that later decision. [Project roadmap](../../docs/project/roadmap.md#m3-common-concepts)

This M3 list describes 91 meanings people can use in recurring situations across a range of settings. A language description can express each meaning with a word, a phrase, or a grammatical construction. Two meanings can share one expression in a language. The English glosses here are labels for the intended senses.

## Files and identifiers

- [concepts.tsv](concepts.tsv) is the UTF-8 data, with one concept per row. The `id` is a stable Lingva reference. Preserve it when editing a gloss, moving a row, or updating an external alignment. Assign a new ID when adding a distinct meaning.
- `domain` is the primary coverage area. `gloss` identifies the intended sense and `everyday_use` explains why it is here. These are Lingva editorial additions.
- The `source` and `entry` pair identifies the exact upstream row. Join `source` to [sources.json](sources.json) for the release, citation, and pinned source table. Substitute `entry` in its `entry_url` template for a readable entry.
- `concepticon_id` identifies the comparative sense in Concepticon 3.5.0. It is separate from the Lingva ID and the source entry ID. Live source pages may advance independently of the pinned tables.

## Selection and coverage

The hand-curated pilot is `m3-001` through `m3-012`. It used three Leipzig–Jakarta concepts in each domain. Comparing its meanings and source alignments found no duplicates. Trying to use it in the scenarios below exposed gaps in locating and identifying people, conveying needs, scheduling, and taking both sides of an exchange.

Expansion started with the remaining Leipzig–Jakarta candidates and added IDS senses to fill those gaps. The source split is 34 Leipzig–Jakarta concepts and 57 IDS additions. Source rank played no role in the Lingva ordering. The list excludes specialized technologies and institutions.

| Domain | Count | Scenario used to check coverage |
| --- | ---: | --- |
| People and relationships | 16 | Identify a person and explain whom they are related to. A person's child in relation to a parent and a young child have separate IDs. |
| Basic needs and actions | 34 | Look for water, report finding it, drink, eat and rest. A search can fail. The list keeps searching and finding separate. |
| Place and time | 22 | Ask where a path leads or where a person is. Arrange whether to meet now, today or tomorrow. |
| Everyday interaction | 19 | Ask a question, make a request, respond, and offer help. Affirming or rejecting a proposition is separate from negating the proposition itself. |

The broad Leipzig–Jakarta prompt for the arm or hand (Concepticon 2121) was left out in favor of the separate IDS entries for arm and hand. A language can still use the same expression for both. Likewise, the source links for the two meanings of asking are separate. Shared English labels therefore do not determine the identity of a concept.

## Attribution and verification

Leipzig–Jakarta entries are from Uri Tadmor's 2009 list as aligned in [Concepticon 3.5.0](https://github.com/concepticon/concepticon-data/releases/tag/v3.5.0). IDS entries are from Mary Ritchie Key and Bernard Comrie's *Intercontinental Dictionary Series*, checked against [IDS CLDF v4.4](https://github.com/intercontinental-dictionary-series/ids/releases/tag/v4.4). The [Concepticon data](https://concepticon.clld.org/download) and [IDS data](https://ids.clld.org/providers/ids) are distributed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The list selects and aligns entries and supplies new glosses and examples. It contains no language-specific word forms or copied source definitions.

To repeat the checks from the repository root, save the four pinned source tables under the indicated names. The source tables are local verification inputs and stay outside the tracked data.

```sh
mkdir -p .build/m3-sources
curl -fsSL https://raw.githubusercontent.com/concepticon/concepticon-data/v3.5.0/concepticondata/conceptlists/Tadmor-2009-100.tsv -o .build/m3-sources/lj.tsv
curl -fsSL https://raw.githubusercontent.com/intercontinental-dictionary-series/ids/v4.4/cldf/parameters.csv -o .build/m3-sources/ids.csv
curl -fsSL https://raw.githubusercontent.com/concepticon/concepticon-data/v3.5.0/concepticondata/conceptlists/Key-2016-1310.tsv -o .build/m3-sources/key.tsv
curl -fsSL https://raw.githubusercontent.com/concepticon/concepticon-data/v3.5.0/concepticondata/concepticon.tsv -o .build/m3-sources/concepticon.tsv
python3 data/common-concepts/validate.py .build/m3-sources
```

The check verifies row structure, uniqueness, release-table mappings, active Concepticon IDs, Leipzig–Jakarta priority where the sense overlaps, and coverage anchors. Semantic equivalence and everyday relevance also need editorial review.
