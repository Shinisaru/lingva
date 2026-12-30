# I02 P3 large-file reload profile

This investigation uses package baseline `d71dc9a` with Apple Swift 6.4.4 on an arm64 macOS 27.2 shared host with 12 logical CPUs. It reproduces the `broad` case from the software review using the existing `MemoryFixture`. Each v33 file contains two varieties with shared local entry, form, reading and rule IDs, one family hierarchy, and four selections per interpretation. Each reading selects one detailed word. These are synthetic inputs. [Review record](../docs/project/toolkit-review/report.md)

## Reproduce

Run from the checkout root with Python 3.10 or later. The default matrix spans 128, 1,024 and 2,048 entries and readings per variety independently. It includes a 512 by 512 diagonal control. Every case keeps four selections per reading. Use repeatable `--case ENTRIES:READINGS` flags for a subset. Each dimension is bounded at 2,048, and trials are bounded to 3–12.

```sh
python3 Benchmarks/run-reload-profile.py
python3 Benchmarks/run-reload-profile.py --phase project
bash Benchmarks/profile-reload-coverage.sh
```

The runner writes under `.build/i02-reload-profile/measurements` and the coverage replay writes under `.build/i02-reload-profile/coverage`. The project and coverage phases use the fixtures prepared by the matrix. The coverage replay uses the 128 by 2,048 and 2,048 by 2,048 files. The matrix builds a Release library and compiles an optimized Swift 6 public client. To reuse an existing Release build, pass `--products` with its module and library directory.

The runner optionally starts macOS process sampling with the same prepared inputs.

```sh
python3 Benchmarks/run-reload-profile.py --phase profile
```

On this host, `sample` could not examine the child process. An Instruments attempt also failed while creating its cache. This run uses the optimized public projection control and a separate instrumented execution-count replay for attribution. The instrumented run contributes no elapsed-time measurements to the matrix.

## Whole-file reload

Five measured samples per case followed one discarded round. Each sample spawned a fresh client and timed its one public `LanguageConfiguration.load(from:)` call. Case order rotated between rounds. Fixture creation, byte comparison and correctness checks ran separately. CPU time is the client process's user plus system time over the load. RSS was sampled with the loaded configuration alive. Peak is the largest lifetime RSS observed in the five measured processes. Neither RSS measure isolates allocations attributable to a particular method. The OS file cache was left in its normal state.

| Entries per variety | Readings per variety | File bytes | Median wall ms (range) | Median CPU ms | Median RSS MiB | Max peak MiB |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 128 | 128 | 1,195,310 | 78.6 (76.2–96.1) | 76.9 | 15.9 | 16.9 |
| 128 | 1,024 | 5,439,462 | 389.2 (376.1–415.5) | 384.6 | 29.0 | 29.2 |
| 128 | 2,048 | 10,297,894 | 740.7 (727.4–952.2) | 733.9 | 44.9 | 45.8 |
| 512 | 512 | 4,771,886 | 412.6 (400.8–546.0) | 406.5 | 34.4 | 34.5 |
| 1,024 | 128 | 5,294,478 | 344.5 (337.2–404.1) | 337.5 | 40.5 | 40.9 |
| 1,024 | 1,024 | 9,541,806 | 1,149.8 (1,090.8–1,413.8) | 1,090.7 | 58.3 | 59.5 |
| 1,024 | 2,048 | 14,403,414 | 2,052.4 (1,934.5–2,352.1) | 1,979.5 | 78.4 | 79.5 |
| 2,048 | 128 | 10,015,118 | 648.5 (612.2–765.1) | 635.9 | 67.0 | 69.7 |
| 2,048 | 1,024 | 14,262,446 | 1,978.1 (1,873.4–2,116.5) | 1,908.5 | 87.1 | 87.8 |
| 2,048 | 2,048 | 19,128,494 | 3,418.7 (3,338.5–3,810.6) | 3,346.5 | 106.5 | 107.4 |

Increasing both dimensions from 1,024 to 2,048 roughly doubled file size and tripled median wall and CPU time. The review previously observed 1.05 and 3.26 seconds on the same fixture dimensions. Holding entries at 128, adding readings from 128 to 2,048 added 662 ms. At 2,048 entries the same reading increase added 2,770 ms. The difference between those increases was 2,108 ms wall and 2,054 ms CPU. This measures interaction between dimensions, whose variations also change file size and the numbers of writing records and selections.

One-minute system load averages immediately before measured launches ranged from 14.49 to 17.88. Other developers were active on this shared host. Pre-load RSS ranged from 5.48 to 5.55 MiB. The raw `samples.tsv` records sample order, wall and CPU times, resident and peak RSS before and after the load, and host load before and after each process. The host, input shape and measurement procedure limit comparisons with other runs. Use the ranges and CPU times when interpreting the wall-time medians.

## Repeated lexical work

The audited detailed path validates each registered reading through the prepared-reading pass, the clause pass and the writing pass. All three enter `WordStructure.validateReferences`, which rebuilds an entry dictionary for any reading with a lexical reference. The clause pass also calls `lexicalFeatureValues`, which builds a separate entry-offset dictionary even with the fixture's empty feature-category list. Each map iterates the variety's full vocabulary while the reading names one lexical entry. [Description validation](../LingvaKit/Models/Language/Configuration/LanguageDescription.swift) · [Reference validation](../LingvaKit/Models/Grammar/WordStructure%2BValidation.swift) · [Feature values](../LingvaKit/Models/Grammar/WordStructure%2BFeatureChecks.swift) · [Writing validation](../LingvaKit/Models/Writing/WritingDescription%2BValidation.swift)

LLVM coverage from one independent instrumented load per case confirmed 12,288 reference-map builds and 4,096 feature-map builds in each file. The reference check reached the branch that constructs the dictionary on every call. The same-line map closure counters at reference validation line 72 and feature values line 259 counted the entry visits below.

| Entries per variety | Readings per variety | Reference map entry visits | Feature map entry visits | Total entry visits |
| ---: | ---: | ---: | ---: | ---: |
| 128 | 2,048 | 1,572,864 | 524,288 | 2,097,152 |
| 2,048 | 2,048 | 25,165,824 | 8,388,608 | 33,554,432 |

These counts cover the two identified map sites. The D71 retained usage index already supplies the four saved checks with indexed rule and link data.

The optimized projection control ran `words.project` over the same 4,096 detailed readings at fixed reading count. It compared the original lexical references with a copy that preserved the phrase, word IDs and morpheme spans and omitted the lexical selection. Each median uses five paired rounds after one discard, alternating the order. The projection entry point exercises one of the three reference-validation passes and the paired change covers the whole lexical-reference branch, including the vocabulary map, form and sense checks.

| Entries per variety | Linked projection median ms (range) | Unlinked projection median ms (range) |
| ---: | ---: | ---: |
| 128 | 60.5 (59.3–63.0) | 12.8 (12.5–16.2) |
| 2,048 | 757.7 (705.9–799.6) | 13.4 (12.9–14.2) |

With the same reading count, the lexical-reference branch's measured contribution to this projection control grew by about 697 ms across those vocabulary sizes. This supports investigating vocabulary work on a per-reading path. These deltas are from isolated projections. Full reload also decodes file data, checks strict fields, builds the language and validates clauses, writing and usage. Its elapsed time cannot be apportioned by subtracting the projection deltas.

## Correctness and next measurements

All ten files reopened to matching authored entries and family declarations, preserved their two distinct lexical owners and resaved byte for byte. Direct controls checked entry uses, reading selections and all four saved outcomes at selected positions, spoken candidates, and spelling associations. The asymmetric cases exercise the fixture's reading-to-entry modulo mapping and repeat spoken form IDs when readings outnumber entries. The empty explicit view kept its own scope. The focused suite passed 56 tests and the full suite passed 986. Release built successfully. Six affected public examples and a dictionary compatibility client produced matching Debug and Release outputs.

1. Reuse an owner-local, validated vocabulary lookup across the three lexical-reference passes and the clause feature pass. Start with one shared ID-to-offset representation. Offsets can resolve entries from the existing ordered array. Consider a validation-local index before retaining another index in every finished description. Measure the same matrix and retained RSS, and replay missing references and cross-variety ownership and field paths.
2. Measure remaining prepared, clause and writing validation after removing the confirmed map rebuilds. Where the saved reading and its coverage already match, evaluate passing validated evidence across the stages. Keep per-occurrence and per-interpretation checks attached to their own inputs.
3. Attribute remaining load time to strict byte scanning, typed decoding, and remaining validation with a stack sampler on a permitted host. Repeat on a quieter host before setting expectations for reload latency or comparing memory across builds.
