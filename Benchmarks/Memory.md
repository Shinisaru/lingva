# Schema 33 memory and repeated-operation benchmark

Run from the repository root on macOS with the project’s Swift toolchain.

```sh
mkdir -p .build/i02-memory
zsh Benchmarks/run-memory.sh 5 8 128:16:1,1024:16:1,128:512:1,128:512:4 \
  > .build/i02-memory/raw.tsv 2> .build/i02-memory/run.log
python3 Benchmarks/summarize-memory.py .build/i02-memory/raw.tsv
```

The first argument gives measured trials per case. The second gives repeat batches inside each query and saved-usage row. Each case is `entries-per-variety:readings-per-variety:selections-per-reading`. Select three or more entries and readings and one to four selections. For a small smoke run, use `zsh Benchmarks/run-memory.sh 2 2 4:6:1,4:6:4`. The original [breadth benchmark](README.md) remains available.

## Workload

Every case has two varieties with separate vocabulary, restrictions and interpretations, overlapping local IDs, one form per entry and a fixed attached family hierarchy. Version 33 is checked on the warm-up trial. Each entry has eight links to four rules, with both entry-wide and exact-form scopes. A reading selects one occurrence and the first one to four rules. The two varieties produce distinct register outcomes. The registry cycles through entries while the number of writing links follows vocabulary size. This permits reading count and selection count to vary at fixed vocabulary breadth.

| Phase | Measured work |
| --- | --- |
| `fixture.construct` | Generate and validate both varieties and the attached hierarchy. |
| `file.save` | Encode and atomically save the configuration to the case path. |
| `file.load` | Load and validate the saved configuration in a fresh process. |
| `ordinary.*` | Repeated entry, reading, spelling and speech calls on both reopened varieties. |
| `usage.saved.check` | Recheck the first, middle and last registered interpretation in each variety per repeat. |
| `usage.view.build` | Build and validate an explicit view for each variety after ordinary queries and saved checks. |
| `explicit.reused.*` | Repeat the same query batches with those prebuilt explicit views. |

Each query batch uses the first, middle and last ID and one absent ID per variety. The raw table records calls and summed result counts. It reports elapsed monotonic time per call. Trial zero runs the same phases to warm caches, then checks the exact v33 round trip and representative results against direct scans outside the timing and memory snapshots. Omit trial zero from summaries. It can warm filesystem and OS caches while later trials still start fresh processes. Bounded XCTest controls additionally compare ordinary and explicit evidence and scope on all four public query paths.

## Memory and reproducibility

Each trial starts one construction-and-save process and then a separate load-and-operation process. The saved source fixture is therefore absent from the loader’s address space. The table records the process RSS immediately before and after each operation from Darwin `MACH_TASK_BASIC_INFO.resident_size` and the cumulative lifetime peak RSS from `getrusage(RUSAGE_SELF).ru_maxrss`. All four memory columns are bytes. Memory sampling runs outside the stopwatch while the phase result is live. Configurations remain live for the experiment and explicit views remain live through reused queries.

Construction can share Swift value storage for identical usage-selection arrays. Reload decodes the authored records independently.

An after-phase RSS is a snapshot of the whole live process, including allocator slack, loaded images and bookkeeping. Query and check results are reduced to counts before the post-phase sample. The snapshot describes retained process state at the batch boundary. It cannot attribute bytes to a dictionary index or a specific object. The lifetime peak may have been reached in an earlier phase. If the peak increases, it is a new process high-water mark somewhere between the samples. A flat peak does not isolate a phase’s temporary allocations. Report absolute before and after values rather than treating a difference as a per-operation allocation.

The script keeps binaries, fresh trial fixtures and tool caches under `.build/i02-memory`. The fixture path is reused within each case. Filesystem caches stay enabled. The Release client and library use Swift 6. The recorded data describes a synthetic workload and one host. Use the same dimensions, toolchain, run order and cache policy in before-and-after comparisons, and record concurrent load. See the [baseline results](MemoryResults.md).
