# G04 public Swift client and CLI contract

The separate Swift 6 package imports `LingvaGenerator`. It reads the seed 42 source and retry inputs, checks the retry through `StepOperation`, and compares the sampling slot and lineage kind at each position with the handoff's `FIFI / FFF / IFF` vector. The built-in snapshot is an authored fixture. The executable checks rejection when lineage kinds are reordered or only sampling slots are swapped or gapped. Generation and saved archive replay use the real project in G05.

From the assigned workspace root with Bash, use the frozen G00 environment.

```bash
source .build/G00/environment.sh G04/client
swift run --package-path Examples/Generator/G04Client "${options[@]}" G04Client
```

To compare an accepted library snapshot, pass `G04Client --snapshot PATH`. The file uses public `Snapshot` Codable encoding. `FamilyExpectation.check` can also inspect a public `Snapshot` directly. Project IDs, tokens, lineage labels and independently allocated IDs are outside this ordered comparison.

## CLI input and output

The CLI emits a single newline-terminated JSON value on stdout on success, including for a pending review. Failure emits only one JSON `GenerationError` on stderr. Status 2 indicates invalid arguments or input, 3 a missing prerequisite or stale review, 4 a file conflict, and 1 other failures. Mutating commands save to the opened path, or to the requested destination for creation, before returning success. A stale token or disk conflict must be resolved by the caller.

```sh
lingva list
lingva create world.lingva --seed 42 --sources sources.json
lingva inspect world.lingva
lingva run 1 world.lingva
lingva review world.lingva --id "$review_id"
lingva edit world.lingva --input edits.json
lingva decide world.lingva --input choices.json --token "$reviewed_token"
lingva apply world.lingva --token "$updated_token"
lingva accept world.lingva --token "$untouched_proposal_token"
lingva discard world.lingva --token "$reviewed_token"
```

The example files are in [Fixtures](Sources/G04Client/Fixtures). Omit `--sources` to let the project supply its automatic source. Omit `--input` for `run` to reuse current settings. Use IDs returned by the opened project. Options accept both `--option VALUE` and `--option=VALUE`. For an ID or token beginning with `--`, attach it with `=`, for example `--token=--opaque`. The retry fixture's ID is illustrative. `--seed` accepts unsigned ASCII decimal digits through `18446744073709551615`. A supplied JSON `variant` is a positive decimal string with the same upper bound. Snapshot `seed` and source `variant`, and review variant changes' `before` and `after`, are decimal strings in CLI responses. `create` and `inspect` return snapshots. `run`, `review`, `edit` and `decide` return reviews. `accept`, `apply` and `discard` return reports. `list` lists the active library catalogue with path, ID, title and input guide.

An edit file is an array of edit objects in requested order. Each object has one of these shapes.

```json
[
  {"addLineage":{"sourceID":"source-id","kind":"isolate","label":"A"}},
  {"protectLineage":{"lineageID":"lineage-id","isProtected":true}},
  {"removeLineage":{"lineageID":"other-lineage-id"}},
  {"renameLineage":{"lineageID":"lineage-id","label":"B"}},
  {"renameSource":{"sourceID":"source-id","label":"New source name"}}
]
```

Use `family` or `isolate` for `kind`. A choice file is an array with one record per explicitly chosen change. Each decision has one tag. `replace` takes one edit under `edit`, using the same shape as in the edit list. The response encodes recorded choices in the public `Decision` Codable shape.

```json
[
  {"changeID":"change-1","decision":{"accept":{}}},
  {"changeID":"change-2","decision":{"reject":{}}},
  {"changeID":"change-3","decision":{"replace":{"edit":{"protectLineage":{"lineageID":"lineage-id","isProtected":false}}}}}
]
```

Input files use UTF-8 generator JSON. Omit absent fields and supply each field and choice ID once. Diagnostic paths use zero-based array indices.

## G05 composition

Construct `CLIApplication(dispatcher: CLIDispatcher(create:open:))` in the executable composition. Conform the real project actor to the internal `CLIProject` protocol in that target, or return an adapter from the two closures. The create closure receives the seed and source specifications. It returns an unsaved project. The open closure receives the project URL. Its result must retain its opened baseline for the subsequent same-path save. The command layer calls `save(to:)` on that same session. Write only the response's populated stream and exit with its status. The command layer uses the library catalogue. G05 owns the executable entry point and production Step 1 activation.
