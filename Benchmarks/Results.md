# I02 preparation results

Measured on 2026-12-30 using the schema 32 package baseline `c907e5f` at planning revision `8fdccc6`. The client and library were built in Release. The host was a MacBook Pro (Mac14,10), Apple M2 Pro, 12 cores (8 performance and 4 efficiency), 32 GB RAM, arm64, macOS 27.2 (26B123). Apple Swift was 6.4.4 (`swiftlang-6.4.4.3.6`).

The main sweep ran from 10:24:57 to 10:25:16 UTC. The 1-, 5-, and 15-minute host load averages were 43.50/31.22/21.61 at the start and 37.90/30.73/21.65 at the end. The small repeat ended at 10:25:19 UTC with 36.07/30.46/21.61. This assignment's builds, package tests and independent client runs had finished before recording. Other worktrees were active during the assignment. The measurements reflect shared host load. The data does not attribute load to particular processes.

## Measured medians

Each column is entries per variety. The two-variety schema 32 files were 484,281 bytes, 3,836,047 bytes and 15,417,487 bytes respectively. Each cell gives milliseconds per operation, normalized per call for batched APIs, from nine samples after two warm-ups. The raw tables include every sample and its range.

| Operation | 128 | 1,024 | 4,096 |
| --- | ---: | ---: | ---: |
| `fixture.setup` | 2.841833 | 22.946542 | 98.213750 |
| `file.save` | 13.369000 | 59.853000 | 231.299083 |
| `file.load` | 30.440958 | 193.624041 | 786.337875 |
| `usage.view.build` | 0.237312 | 1.924833 | 8.233292 |
| `ordinary.entry.hit` | 0.015764 | 0.106826 | 0.428931 |
| `ordinary.spelling.hit` | 0.035417 | 0.264681 | 1.049931 |
| `ordinary.speech.hit` | 0.030347 | 0.218715 | 0.915521 |
| `ordinary.entry.miss` | 0.000375 | 0.002334 | 0.009021 |
| `ordinary.spelling.miss` | 0.034938 | 0.261312 | 1.114521 |
| `ordinary.speech.miss` | 0.023166 | 0.170208 | 0.694354 |
| `explicit.reused.entry.hit` | 0.015896 | 0.107312 | 0.420438 |
| `explicit.reused.spelling.hit` | 0.035361 | 0.264680 | 1.094306 |
| `explicit.reused.speech.hit` | 0.030639 | 0.222090 | 0.876681 |
| `explicit.reused.entry.miss` | 0.000375 | 0.002354 | 0.009021 |
| `explicit.reused.spelling.miss` | 0.034604 | 0.260834 | 1.049562 |
| `explicit.reused.speech.miss` | 0.023250 | 0.170479 | 0.682062 |
| `usage.saved.check` | 0.209792 | 1.649146 | 7.274520 |

[Main sweep raw samples](Results.tsv) · [Small repeat raw samples](Repeat.tsv) · [Workload and commands](README.md)

## Scaling observations

- The largest file saved in 231 ms and loaded in 786 ms by median. Its load range was 735–872 ms. At size 128 the main load range was 23.7–34.1 ms, and the same size in the small repeat gave 23.7–24.8 ms. The two runs show how much a small-file reading can vary on this host.
- A saved usage check selects one rule for one occurrence at every size, yet grows from 0.210 to 7.275 ms as the full set of stored definitions and links grows. On the baseline this public call validates the reading and builds the stored restriction and link index on each invocation. The smaller repeat reproduces the growth from 0.211 to 1.635 ms when the corpus grows from 128 to 1,024 entries per variety. View construction grew from 0.236 to 1.911 ms in that repeat.
- The reused explicit usage view and ordinary dictionary queries show similar scaling here. At 4,096 entries, spelling hits took about 1.05 ms ordinary and 1.09 ms with the reused view by median. Entry misses are much cheaper than spelling and speech misses. The baseline entry miss can return before the dictionary scan is built. At the two largest sizes, every median increased by 3.83–4.41× for a 4× input increase. This sweep gives a scale-sensitive cost worth checking for lookup and saved usage during integration.

## Limits

These are sequential warm-cache measurements on one shared host. Repeated file operations use the same path and ordinary filesystem buffering. Load includes reading, decoding and validating. Save includes encoding and the public atomic write. The workload keeps the number of registered readings and selected usages fixed. It uses simple synthetic phonology, one form per entry and mostly unique spelling and speech targets. Different evidence density, larger interpretation registries, cold storage, host contention or distribution of hit positions can change the results. The sample ranges are observed variability for this run. Package tests compare correctness without latency thresholds. Optimization choices and formal I02 acceptance remain for the later review.
