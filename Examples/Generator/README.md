# Generate and review families and isolates

Step 1 proposes the roots of a language map. A source is an author-defined group. Two roots in one source can be unrelated. An isolate has no established relatives. A family can later expand into branches. The draft contains the generation record and no finalized language files.

## Start a draft

From the repository root, use Bash with Swift 6.4 and Python 3. Use a fresh directory for each run. Each command reads the saved project again.

```bash
set -eu
swift build --product lingva
cli="$(swift build --show-bin-path)/lingva"
run=$(mktemp -d "$PWD/.build/step1.XXXXXX")
file="$run/world.lingva"
sources=Examples/Generator/G04Client/Sources/G04Client/Fixtures/sources.json
"$cli" list
"$cli" create "$file" --seed 42 --sources "$sources"
"$cli" run 1 "$file" > "$run/proposal.json"
python3 -m json.tool "$run/proposal.json"
```

The example supplies Humans, Elves and an unnamed source. Omit `--sources` for one unnamed source. The proposal records changes without applying them. Check the names, kinds, slots and findings before accepting.

```bash
token=$(python3 -c 'import json,sys; print(json.load(sys.stdin)["token"])' < "$run/proposal.json")
"$cli" accept "$file" --token "$token"
"$cli" inspect "$file" > "$run/accepted.json"
python3 -m json.tool "$run/accepted.json"
```

In slot order the three results are `FIFI / FFF / IFF`. Each F is a family and each I an isolate. Labels can repeat. Use the returned IDs to select a source or lineage.

## Retry only the second source

```bash
python3 -c 'import json,sys
source = json.load(sys.stdin)["sources"][1]
print(json.dumps({"sourceID": source["id"], "variant": "1"}))' < "$run/accepted.json" > "$run/retry.json"
"$cli" run 1 "$file" --input "$run/retry.json" > "$run/second.json"
review=$(python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])' < "$run/second.json")
"$cli" review "$file" --id "$review" > "$run/reopened.json"
python3 -m json.tool "$run/reopened.json"
```

Variant 1 offers `FFI` for the second source. Accept it with the new token or keep the earlier result with `discard`. For individual choices, use [the edit and decision formats](G04Client/README.md) and apply with the token returned by `decide`.

```bash
token=$(python3 -c 'import json,sys; print(json.load(sys.stdin)["token"])' < "$run/reopened.json")
"$cli" discard "$file" --token "$token"
"$cli" inspect "$file"
```

Automatic breadth ranges from 0 (Compact) to 100 (Wider). It retains protected and manually edited lineages and selects available positions before drawing kinds. Changing a lineage's kind proposes a removal and an addition with a new ID. To request a single isolate, supply the selected source ID and `"counts":{"exact":{"families":0,"isolates":1}}` in the input object. Exact counts can propose removing an incompatible edit with a warning. A protected lineage requires a separately reviewed unlock first.

A saved draft is a ZIP containing `generation.json`. Local writers check the original bytes under a sibling lock before replacement. If another writer saved first, reopen and inspect the newer draft before retrying. Keep the lock in place while using the project.

## Reproduce the checks

The [public Swift client](G05Client/Sources/G05Client/G05Client.swift) saves a pending retry, reopens and accepts it, then verifies all three sources. Its standard output is the original Swift snapshot for the independent G04 comparison. The CLI uses decimal strings for seeds and variants.

```bash
swift run --package-path Examples/Generator/G05Client G05Client "$run/swift.lingva" > "$run/swift.json"
swift run --package-path Examples/Generator/G04Client G04Client --snapshot "$run/swift.json"
python3 -B Examples/Generator/verify-step1.py "$cli"
```

The [CLI replay](verify-step1.py) checks an accepted rename and protection, a pending retry, discard, stale decisions and eight processes attempting to accept the same review. The [reference snapshot and pending review](step1-review.json) replace the project UUID and token nonce with fixed labels. Actual tokens must come from the opened project.
