# Independent toolkit reviews, 2026-12-30

**Changes requested on `d71dc9a`.** The [I02 and I03 reviewers](../toolkit-implementation-roadmap.md#9-integrated-acceptance) worked independently on the same candidate. The lead reproduced all three P2 findings using clean builds. Both reviews remain open. The Product Manager authorized the [parallel follow-up](#parallel-follow-up) after reviewing the findings. Schema 33 remains current.

## I02 · Numeric positions and counts

A mixed schema 33 collection names `example-grammar` at entry 1. Change only `data/1/description/readings/0/morphemes/2/spans/0/wordIndex` from `1` to `1.000000000000000000000001`. Loading succeeds and a subsequent save writes `1`. Replacing the same field with `1.5` fails without identifying the variety or field. The root schema version checks passed.

In each build the independent client tested six fields in single and mixed files, including schema 33. All 18 integer controls passed. All 36 fractional values just above or below the integer loaded. Another 36 fractions and overflowing integers failed without the expected location. These cases overlap the broader 706-input sweep. A separate [lead client](Coordinates.swift) creates a schema 33 collection through the public API, reverses entry order and reproduces both failure modes across five fields.

**Correction criteria.** Validate discrete counts and indices before rounding can occur. Cover [word and segment positions](../../../LingvaKit/Models/Language/Configuration/LanguageDescription+GrammarRecords.swift), mora indices and counts, and intonation anchors. Check comparable fields in the [loader](../../../LingvaKit/Models/Language/Configuration/ConfigurationKeyValidator.swift). Return the precise owner and path in both entry orders. Preserve valid bytes, duplicate precedence and D70 header checks. The payload fields tested by the lead also accept mathematically exact `1.0` and `1e0`. Extending D70's notation restriction beyond the header would change that behavior.

## I02 · Time to validate an incomplete word form

The [synthetic form](Bundles.swift) begins with two choices. Three later markers each require one distinct category from a set of three. One of the initial choices consumes a category they need, so only the other choice works. Intervening markers have their own unrelated choices. Both the original and a control omitting the impossible choice validate and reopen correctly.

The [completion search](../../../LingvaKit/Models/Grammar/Grammar+FeatureValidation.swift) remembers every earlier category, so irrelevant choices multiply the work needed to rule out the impossible option. The lead measured the following median load times over three Release calls on a shared host.

| Independent choices | File bytes | Original, ms | Control, ms |
| ---: | ---: | ---: | ---: |
| 11 | 8,548 | 21.02 | 0.70 |
| 13 | 9,508 | 95.70 | 0.61 |
| 15 | 10,468 | 427.52 | 0.81 |

The reviewer independently measured 438.03 ms and 0.70 ms at 15. Construction also slowed down. These are sample times. The independent choices produce 32,768 different prefixes at 15, with the same remaining constraint.

**Correction criteria.** Avoid revisiting equivalent remaining choices. Preserve the viable alternatives used to explain missing information, stack safety and the exact diagnostic paths. Compare with the independent 3,375-case enumeration, repeat both orders and report scaling without a machine-specific time limit.

## I03 · Grammatical queries on whole words

The reserved B01 evidence was recorded at `548b106`. Its SHA-256 remained `c81c5e58a4ec8da9626998c202d7a8c22830516d0d6da0ccc1e523e106289ec4`. The [published Basque examples 9–11](https://www.ehu.eus/HEB/KEPA/Erdocia10_encabezado.pdf#page=7) support two readings of *Emakumeak gizonak ikusi ditu*. The woman sees the men in one reading. The man sees the women in the other. The [independent client](Holdout.swift) supplies both interpretations. Sound positions are placeholders. The altered controls are synthetic.

- One spelling retained both readings, the nominal endings, word orders, selected values and distinct event participants after reversing declaration order and reopening. The subject and object were compared with the auxiliary through separate explicit feature queries on the detailed reading. Changing only the selected auxiliary isolated the expected subject conflict. A second control isolated an object conflict.
- Exchanging role labels changed only the intended interpretation. A reference to the other reading's argument failed at the correct indexed role link. All 17 valid files per build reopened and saved byte-identically. The two damaged files failed as expected.
- With no internal segmentation, the isolated noun retains its entry, two possible analyses and no selection. The dictionary correctly lists both links. [Paradigm inspection](../../../LingvaKit/Models/Grammar/WordStructure+Paradigms.swift) and [feature checks](../../../LingvaKit/Models/Grammar/WordStructure+FeatureChecks.swift) use detailed validation, which throws before answering. There is no equivalent operation that accepts validated whole-form coverage. The same limitation prevents the explicit comparisons on a mixed reading.

**Correction criteria for M01, C03 and F02–F03.** Preserve strict detailed validation. Allow the same queries with explicit, validated whole-form evidence before and after reload. With no case or number supplied, both candidates should remain possible and the checks should report insufficient information. Adding only plural should narrow the result to one candidate, leave it unselected, satisfy number and leave case unresolved. Repeat the two independent agreement contrasts. Invalid coverage and foreign references must still fail at their source. Keep omitted and explicitly unknown evidence distinct. No automatic interpretation is required.

## Other evidence

Apple Swift 6.4.4 passed 340 focused tests, 986 package tests, 124 separate client tests, Release, 47 guide programs and the integrated I01 workflow. B02 and B03 compatibility checks, both v25 snapshots, the v26–33 guide files and the known header regressions passed.

Per build, software checks covered 12 byte-stable files spanning v23–33, 38 bare entry round trips, all 4,096 four-family graphs, 8,145 selections, a 65,536-family chain, 3,375 partial forms and 1,944 usage judgments. The broader input sweep located 433 unknown fields and 102 invalid references. Its numeric failures are included in the first finding.

**P3 follow-up.** With both vocabulary and reading counts increasing from 1,024 to 2,048 per variety, the reviewer measured a Release reload increase from 1.05 to 3.26 seconds. The 19 MB file preserved its bytes. Profile validation before assigning a cause. The earlier malformed benchmark argument issue is separate.

## Parallel follow-up

The Product Manager approved the following work on 2026-12-30. All four developers start from the same commit containing this report. Each can reproduce the assigned behavior independently. Keep the original probes unchanged for comparison.

| Developer | Branch | Assignment and boundaries |
| --- | --- | --- |
| 1 | `dev/i02-payload-numbers` | Correct payload number validation in the configuration loader. Preserve previously accepted exact integral values, including equivalent decimal and exponent forms where allowed. Add dedicated file tests. |
| 2 | `dev/i02-bundle-validation` | Correct the search for compatible feature bundles in `Grammar+FeatureValidation.swift`. Verify results against direct enumeration and measure both construction and reload. |
| 3 | `dev/i03-whole-form-queries` | Extend paradigm inspection and feature checks to accept explicit whole-form coverage. Keep the existing detailed operations available. Supply dedicated tests and a runnable public example. |
| 4 | `dev/i02-reload-profile` | Investigate reload scaling with independent variations of vocabulary size and reading count. Own separate benchmark files, controls and a report. Measure the causes before recommending production changes. |

Each developer follows the [review workflow](../project-manager-handoff.md#review-and-reporting). The lead will repeat the relevant software and linguistic checks against the combined corrections. A separate approval is required to commit the results.

## Integration follow-up

The [integration record](../status.md) covers the three corrections and the [reload investigation](../../../Benchmarks/ReloadProfile.md). The observations above describe `d71dc9a`. The original clients remain unchanged. The linguistic client exercises the original detailed calls and prints its historical gap message unconditionally. Use the [new whole-form queries](../../lingvakit/whole-form-queries.md) to evaluate an unsegmented reading. The acceptance replay tests those operations separately.

## Replay the three findings

Run from the root on macOS with the Swift toolchain used for the package. The standalone programs import the public library and write their outputs to a fresh directory inside `.build`.

```bash
base="$PWD/.build/acceptance-replay"
mkdir -p "$base"/{tmp,clang,modules}
export TMPDIR="$base/tmp" CLANG_MODULE_CACHE_PATH="$base/clang" SWIFTPM_MODULECACHE_OVERRIDE="$base/modules"
options=(--scratch-path "$base/out" --cache-path "$base/cache" --config-path "$base/config" --security-path "$base/security" --disable-sandbox)
swift build -c release "${options[@]}"
bash docs/project/toolkit-review/replay.sh "$(swift build -c release "${options[@]}" --show-bin-path)"
```

On `d71dc9a` the linguistic client prints the detailed outcomes and the whole-form query errors. The timings are observational. The numeric regression runs last and exits 1 with 20 failed expectations across the two orders. On the integrated package the numeric regression should exit 0. The [whole-form query tests](../../../Tests/LingvaKitTests/WholeFormQueryTests.swift) cover the new calls and the detailed operations remain strict.

Full local evidence is in `.build/i02-review/` and `.build/i03-review/`. The lead's clean builds, replays and verification logs are in `.build/acceptance-d71dc9a/` and `.build/i02-lead-d71dc9a/`.
