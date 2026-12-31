# K05 core compatibility baseline

This synthetic fixture uses the public Swift API and existing schema 33 at `fd47f7a`. It records the current behavior before the decision about where to store transcription, writing roles, naming conventions and usage preferences. The files are regular LingvaKit configurations. The proposed package layout groups the two daughter dialects together and keeps River in a separate language file. [D130](../../architecture.md#decision-register) and [package boundaries](../../generator-planning-decisions.md#package-and-language-boundaries)

## What survives a split and reopen

| Evidence | North and Coast dialects | River stage |
| --- | --- | --- |
| Spoken form and local writing | Both record the sequence /ma/ for a use of the verb “greet”. The local spellings are `ma` and `mah`. Both retain an alignment from the vowel unit to /a/. Coast explicitly records silent `h`. Each writing record includes a reading-linked spelling and a separate speech-only link for the same spelling and spoken form. | The fixture designates River as unwritten and supplies a spoken form and lexical reading. River has no writing description or spelling hits. |
| Lexical ownership | The dialects reuse entry, sense, form, spoken form, reading, script, spelling link and rule IDs. Dictionary inspection follows each variety's local lexical selection. A speech-only link does not select an entry or a sense. | River reuses the greeting's local IDs. Its distinct personal-name entry and spoken ID are present in the full file and its own split. An ordinary local lexical reference elsewhere cannot address them. |
| Local name evidence | Separate local entries hold spoken forms for the synthetic personal names Na and Ni. Neither has a recorded spelling link even though both dialects have writing systems. | River has local speech evidence for the name Ne. Its lack of a writing record applies to the whole description. |
| Usage | Both store a form-specific restriction named `register`. With the same explicitly supplied formal context, North fits and Coast conflicts. When register is omitted, both checks return insufficient information. The dictionary reports the authored links, and the saved check evaluates the selected context. | The local entry and reading remain queryable. No usage check is selected. |

The combined fixture carries family ancestry and explicit variety relations. The daughter dialect file preserves North's reference to River's variety ID even while River is absent. The Coast singleton likewise retains its dialect relation to North. These are stored variety relations. They supply no external dictionary lookup. A reused local ID selects the local record. Replacing the Coast lexical reading's entry ID with `river-name` or its local name-form target with `river-name-speech` fails even when River is present in the same file. Two further controls damage a local writing link and a local usage link. Each fails with Coast as owner and the exact field path in both mixed and single files.

Both grouped and singleton splits reopen with the same local queries. Each file resaves byte for byte, and both reassemblies match the original capture. The fixture supplies family and legacy-label records in ID and label order respectively, which is the order reassembly emits. A differently ordered original can produce the same descriptions and ancestry with different hierarchy array order.

## Open K05 decisions

- A phonological sequence and a local spelling leave a readable author transcription and its key open. The River absence is known from the fixture's designation. An absent writing record on arbitrary input establishes only that the file supplies no writing description.
- A saved writing system can carry its direction, units, alignments and conventions. These examples do not assign author-transcription, primary or secondary roles. Explicit silent `h` and missing spelling evidence stay distinct. Neither represents permission to omit a spoken vowel, tones or other units from an orthography.
- A stored name form does not establish a productive local naming convention, a conventional counterpart in another variety, a common historical origin or identity of the bearer. Reused IDs and language ancestry are separate evidence.
- A stored usage restriction can explain a fit, conflict or missing cue for a supplied style. These records do not rank alternatives or establish which permitted form a generator should prefer.

See the [capability audit](../../generator-capability-audit.md#decisions-and-sequencing) for the open storage alternatives.

## Replay

From the checkout root, run the following in Bash with Apple Swift 6.4.4. The client imports only Foundation and LingvaKit. Both modes use private build and replay paths inside the checkout.

```bash
set -euo pipefail

replay_k05() (
  mode=$1
  base="$PWD/.build/K05Replay/$mode"
  fixture=docs/project/generator-baselines/K05
  mkdir -p "$base"/{tmp,clang,modules,cache,config,security}
  export TMPDIR="$base/tmp" CLANG_MODULE_CACHE_PATH="$base/clang"
  export SWIFTPM_MODULECACHE_OVERRIDE="$base/modules" XDG_CACHE_HOME="$base/cache"
  options=(--scratch-path "$base/package" --cache-path "$base/cache"
           --config-path "$base/config" --security-path "$base/security" --disable-sandbox -j 3)
  if [[ "$mode" == debug ]]; then
    swift test "${options[@]}"
    swift test "${options[@]}" --filter 'SavedSpelling|SavedDictionaryUsage|SavedUsage|LanguageFamilySplit|DictionarySpelling'
    swift build "${options[@]}"
    optimize=-Onone
  else
    swift build -c release -debug-info-format none "${options[@]}"
    optimize=-O
  fi
  modules="$(swift build -c "$mode" "${options[@]}" --show-bin-path)"
  swiftc -swift-version 6 -parse-as-library "$optimize" \
    -I "$modules" -L "$modules" -lLingvaKit \
    "$fixture/K05Baseline.swift" -o "$base/K05Baseline"
  "$base/K05Baseline" "$base/replay" > "$base/client.log"
  cmp "$fixture/schema33.json" "$base/replay/schema33.json"
  cmp "$fixture/schema33.json" "$base/replay/schema33-resaved.json"
  cmp "$fixture/schema33.json" "$base/replay/reassembled.json"
)

replay_k05 debug
replay_k05 release
cmp .build/K05Replay/debug/client.log .build/K05Replay/release/client.log
for result in .build/K05Replay/debug/replay/*.json; do
  cmp "$result" ".build/K05Replay/release/replay/${result##*/}"
done
shasum -a 256 docs/project/generator-baselines/K05/schema33.json
```

The [frozen capture](schema33.json) is 33,888 bytes with SHA-256 `3082430d0ff1e8207ee6381ff5d58c4a28c31b14e592f1c66663c12aadb224c0`. The [public client](K05Baseline.swift) checks local queries before and after reopening, both ways of reassembling the selections, and eight indexed rejections. Apple Swift 6.4.4 passed all 1,001 core tests and the replay's 31 focused tests. Debug and optimized clients produced identical logs and JSON.
