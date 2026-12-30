# I02 public API performance benchmark

Run from the repository root on macOS with the project's Swift toolchain.

```sh
mkdir -p .build/i02-performance
zsh Benchmarks/run-performance.sh 128,1024,4096 9 \
  > .build/i02-performance/run.tsv 2> .build/i02-performance/run.log
```

The script builds LingvaKit in Release and compiles the standalone client with Swift 6 and optimization. It uses SwiftPM's Apple build backend and keeps its artifacts and temporary files under `.build/i02-performance`. The two arguments give comma-separated entries **per variety** and the number of measured samples. Each size and the sample count must be at least three. Build and compile messages go to stderr. The client prints tab-separated measurements to stdout. [Recorded results](Results.md)

## Workload

Each size generates two varieties. Each variety has one lexical form, one spelling, one spoken form, one named restriction, and two restriction links per entry. The links overlap at entry and exact-form scope. The two varieties reuse all local IDs and have distinct glosses and register requirements. Each variety has one detailed reading targeting its last entry and one saved usage selection. Their supplied register produces a fit in one variety and a conflict in the other. The placeholder phonology and register labels are synthetic. Lexical breadth increases while interpretation count and phonological complexity stay fixed.

The runner checks schema 32, configuration equality after reopening, and resaved bytes outside the timed sections. It checks hits and misses against scans of authored public records and compares explicit usage evidence and saved outcomes. The bounded XCTest suite covers additional inputs. Ordinary dictionary checks compare record identities and retain compatibility with packages that attach usage evidence to ordinary results.

| Operation | Measured work |
| --- | --- |
| `fixture.setup` | Generate and validate the two-variety fixture. |
| `file.save` | Save the full configuration using the public atomic write to the same temporary filename. |
| `file.load` | Load and validate the same full configuration using the ordinary loader. |
| `usage.view.build` | Make one validated explicit usage view per reopened variety. |
| `ordinary.*` | Inspect an entry or look up spelling or speech in a reopened description. |
| `explicit.reused.*` | Query the same reopened inputs with one prebuilt explicit view per variety. |
| `usage.saved.check` | Recompute saved selected usage once per variety on the registered reading. |

Each hit batch calls the public method once for the first, middle and last ID in each variety, six calls total. Each miss batch uses the first absent ID in both varieties, two calls total. Keys and captured views are prepared outside the timing. Each operation has two discarded warm-up samples and then the requested measured samples. Times use a monotonic clock and are divided by calls per sample. The TSV includes every normalized sample, the minimum, median and maximum in milliseconds, and an accumulated result count, including warm-up, to retain a use for the results. The rows use a fixed operation order. They capture elapsed time under the current scheduling and cache conditions.

For a small repeat of a scaling comparison, use:

```sh
zsh Benchmarks/run-performance.sh 128,1024 5
```

For schema 33 measurements with larger reading registries, repeated operations and process RSS, see the [memory benchmark](Memory.md). The [reload profile](ReloadProfile.md) varies vocabulary size and reading count independently and counts repeated entry lookups.
