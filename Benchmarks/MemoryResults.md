# Schema 33 memory baseline

Recorded on 2026-12-30 from package baseline `bf5e2d6` at planning revision `38d106d`. The library and standalone client used Release on a MacBook Pro (Mac14,10), Apple M2 Pro, 12 cores (8 performance and 4 efficiency), 32 GB RAM, arm64, macOS 27.2 (26B123), and Apple Swift 6.4.4 (`swiftlang-6.4.4.3.6`).

The recording ran from 12:08:46 to 12:09:19 UTC. System load averages (1, 5 and 15 minutes) were 23.54/19.42/10.89 before and 29.47/21.61/12.05 after. This assignment’s builds, tests and native smoke runs had finished before recording. The measurements reflect shared host load. The load figures do not attribute activity to specific processes.

## Measured medians

Each case has two varieties, five measured trials, one discarded warm-up and eight repeated batches per query or saved-check row. The three case dimensions are entries per variety, readings per variety and selected rules per reading. Memory values are process-wide MiB (1,048,576 bytes). Timings are milliseconds per call, except construction and load, which are per file workload. The final peak is the loader process high-water mark after all repeated phases.

| Entries / readings / selections | File bytes | Construct ms | Post-construct RSS MiB | Load ms | Post-load RSS MiB | Ordinary reading ms | Saved check ms | Final peak MiB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 128 / 16 / 1 | 646,238 | 10.956 | 9.56 | 44.444 | 13.09 | 0.205 | 0.519 | 14.80 |
| 1024 / 16 / 1 | 4,745,406 | 67.854 | 16.84 | 584.135 | 30.16 | 3.622 | 6.706 | 35.25 |
| 128 / 512 / 1 | 2,399,750 | 149.846 | 10.98 | 192.932 | 18.81 | 0.513 | 0.625 | 20.86 |
| 128 / 512 / 4 | 3,014,150 | 237.613 | 11.09 | 531.612 | 20.73 | 1.905 | 1.406 | 22.56 |

The raw table includes trial zero, exact call counts, result counts, and before and after RSS and cumulative peaks in bytes. The summary includes medians and ranges for timings, after-phase RSS and after-phase peaks. [Raw samples](MemoryResults.tsv) · [Full summary](MemorySummary.tsv) · [Methods and commands](Memory.md)

## Observations

- At fixed vocabulary and one selection per reading, expanding from 16 to 512 readings per variety increased median post-load RSS from 13.09 to 18.81 MiB. Increasing only vocabulary breadth to 1,024 entries raised it to 30.16 MiB. These are fresh-process RSS snapshots after public load and validation.
- With 512 readings per variety, increasing selected rules from one to four raised the file size from 2,399,750 to 3,014,150 bytes and post-load RSS from 18.81 to 20.73 MiB. The corresponding saved-check medians were 0.625 and 1.406 ms per interpretation. Each call checks the authored selection count for that interpretation.
- Timing variation was pronounced. The 1,024-entry load ranged from 414 to 952 ms, and the 512-reading, one-selection view build ranged from 0.525 to 45.015 ms. The two 512-reading cases address the same query positions, and even their query times differed under shared load. The ranges matter when comparing changes on the combined candidate.

The workload uses synthetic phonology, fixed writing link density per entry and only four shared rules. The file paths repeat across warm-cache trials. Phase peaks are cumulative within each child process. The RSS snapshots and peaks describe the process, including allocator behavior and runtime memory. They cannot isolate the bytes used by a particular index. These measurements provide the starting point for the combined run and the later formal I02 review.
