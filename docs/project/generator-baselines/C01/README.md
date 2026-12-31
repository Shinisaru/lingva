# C01 comparison source baseline

This source baseline pins the 1,317 comparison IDs approved under R61. Membership is the union of the Concepticon 3.5.0 IDs referenced by IDS v4.4, Leipzig–Jakarta and the Lingva M3 list. The Key crosswalk and Concepticon register supply provenance and validation. C03 uses this evidence for later semantic review and catalogue work. [Requirements](../../requirements.md#approved-scope-from-the-project-owner) · [Wider coverage review](../../ancestral-roots-research.md#wider-coverage-review) · [C01 and C03 delivery scope](../../generator-delivery-plan.md#c01c04-and-k01k05--evidence-and-model-support)

The [version 1 manifest](sources-v1.json) records exact input byte digests, pinned releases, table URLs, row keys, ID namespaces and observed mappings. Its attribution keys refer to the pinned [M3 citation index](../../../../data/common-concepts/sources.json). See the [M3 release and license notes](../../../../data/common-concepts/README.md#attribution-and-verification) for the existing author and dataset citations.

| Table | Rows | Identity and provenance |
| --- | ---: | --- |
| Concepticon register | 4,166 | Concept set IDs, including 66 retired IDs and their replacements. Every membership mapping resolves to an active ID. |
| IDS v4.4 parameters | 1,310 | IDS parameter IDs map to 1,308 distinct comparison IDs. |
| Key-2016-1310 | 1,310 | Alignment row IDs remain separate from the IDS_ID join keys. All 1,310 joins have agreeing comparison IDs and prompt labels. |
| Lingva M3 | 91 | Lingva IDs link to 34 Leipzig–Jakarta and 57 IDS rows. Editorial glosses, domains and everyday-use notes stay with their Lingva records. |
| Leipzig–Jakarta | 100 | Tadmor-2009-100 row IDs each map to a distinct comparison ID. |

IDS keeps two separate parameter IDs for comparison ID 906 (1-420 and 8-600) and two for 1833 (5-440 and 5-450). The associated Key prompts also retain their individual row identities. The three membership sources share 50 exact prompt-label groups. Keep each row and its original fields even when labels or comparison IDs repeat. The eight proposed prompts in the research note remain covered by their existing source rows.

## Verify the pinned sources

Use Python 3.8 or later from the workspace root with the four files under `.build/m3-sources/` named in the [M3 input instructions](../../../../data/common-concepts/README.md#attribution-and-verification). The other inputs are the tracked M3 list and attribution index.

```sh
python3 -B docs/project/generator-baselines/C01/verify.py
python3 -B -O docs/project/generator-baselines/C01/verify.py
python3 -B -m unittest discover -s docs/project/generator-baselines/C01 -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/C01 -v
```

The verifier checks file bytes, row-key uniqueness, source joins, active targets and manifest expectations. It writes one JSON summary on success and exits with a diagnostic on failure. The earlier M3 and ancestral-root checks can also be rerun using the [research reproduction instructions](../../ancestral-roots-research.md#reproduction). That research replay includes its own WALS input.

## Digest formats

- **Comparison IDs** use ascending numerical order and canonical ASCII decimal IDs with one LF per ID. SHA-256 `15abe06ffcf1bdb422f74ce65115a53aa03aa53428ea2f08c8b0e88ef383f164`.
- **Provenance** uses all 6,977 rows from the five tables, in lexicographic source-key and then row-key order. Each row is a UTF-8 JSON array `[source key, row key, complete field dictionary]` with sorted field names, compact separators, literal Unicode and one LF. Field strings preserve the CSV or TSV values. The register's 56 omitted trailing replacement fields are JSON null. Explicit empty fields are empty strings. SHA-256 `d7c373b220279ea95f79f8492d66388eb922b8854119b05a8fd4a952f5f5bcf1`.

Keep the upstream tables and generated evidence in the local build directory.
