# K02 core compatibility baseline

[K02Baseline.swift](K02Baseline.swift) is a Swift 6 client of the public LingvaKit API at `fd47f7aa146de46d94c0a698a9a773d895a80c55`. The unmodified core package creates, opens and resaves [schema33.json](schema33.json). The fixture preserves behavior ahead of [R66](../../requirements.md#approved-scope-from-the-project-owner) and follows the [core capability audit](../../generator-capability-audit.md). Compound representation, validation and storage remain open.

## What the fixture checks

North and South share saved family ancestry and reuse local entry, sense, form and cell IDs. North records WEAVE → AGENT → GUILD and South records DYE → AGENT → GUILD. These are authored synthetic single-base links. AGENT is both a derived entry and the direct base of GUILD. The client checks direct lookups in both directions and checks that dictionary inspection agrees within each variety. Each lookup resolves within the supplied word structure. Family membership supplies ancestry for the varieties.

GUILD and HATBOX each have a singular and a plural cell selecting a known form of that one entry. The client looks up the complete spoken form and checks its local candidate cell. The internal morpheme list and contribution order are unrecorded. The cells contain selected evidence about the supplied forms. Productive formation and automatic inflection remain outside this check.

HAT, BOX and HATBOX are separate stored entries. HATBOX has the authored sense “a box intended to hold hats.” Its direct base lookup returns nil, meaning no direct derivation was recorded. Its actual internal structure remains unspecified by the fixture.

The client checks six invalid link lists both through direct validation and by loading a damaged copy of the saved file. The saved diagnostics retain the South variety and the submitted declaration index. The original file still opens byte for byte.

| Rejected change | Field within `data/1/description/words/derivations` |
| --- | --- |
| Use `north-only` as a base for South's GUILD | `1/baseEntryID` |
| Repeat South's existing direct link to AGENT | `2/derivedEntryID` |
| Give South's AGENT a second direct base | `2/baseEntryID` |
| Close the chain through GUILD back to DYE | `2/baseEntryID` |
| Offer BOX and HAT as two direct bases for HATBOX, in either order | `3/baseEntryID` |

## What R66 still needs to demonstrate

- A hatbox is a kind of box. HAT contributes the intended contents or purpose. A bird named for its red throat denotes a bird, with neither “red” nor “throat” naming the resulting kind. The stored gloss alone supplies no recorded component order, component senses or semantic contributions. See the [compounding examples and package boundary](../../morphology-generation.md#4-build-words).
- An analysis must preserve the difference between `(A+B)+C` and `A+(B+C)` even when the flattened sequence is the same. Repeated occurrences of the same entry or sense each need a position and contribution. A prior derivative or compound can enter a later analysis as a unit.
- A later change to B needs a way to find every affected component occurrence and dependent analysis, including nested uses. Repeated direct-base queries recover an authored derivation chain. They have no such multi-base links for the stored HATBOX entry.
- Two direct derivation declarations fail the existing ownership check. Concatenation and flat multiword-expression evidence leave the ordered internal analysis and productive behavior unestablished. The fixture leaves HATBOX as one lexical entry with local forms.

The native linguistic advisory reviewed the synthetic chains, the scope of the form evidence, and these distinctions. The fixture makes no claim about the history of the two toy varieties or the productivity of a formation rule.

## Replay

Run from the root of the core-only checkout using Bash and Swift 6.4 on macOS 14 or later. These commands keep outputs and caches under `.build/K02Replay`.

```bash
replay_k02() (
  set -euo pipefail
  mode=$1
  base="$PWD/.build/K02Replay/$mode"
  fixture=docs/project/generator-baselines/K02
  mkdir -p "$base"/{tmp,clang,modules,cache,config,security}
  export TMPDIR="$base/tmp" CLANG_MODULE_CACHE_PATH="$base/clang"
  export SWIFTPM_MODULECACHE_OVERRIDE="$base/modules" XDG_CACHE_HOME="$base/cache"
  options=(--scratch-path "$base/package" --cache-path "$base/cache"
           --config-path "$base/config" --security-path "$base/security" --disable-sandbox -j 3)
  if [[ "$mode" == debug ]]; then
    swift test "${options[@]}"
    swift build "${options[@]}"
    optimize=-Onone
  else
    swift build -c release -debug-info-format none "${options[@]}"
    optimize=-O
  fi
  modules="$(swift build -c "$mode" "${options[@]}" --show-bin-path)"
  swiftc -swift-version 6 -parse-as-library "$optimize" \
    -I "$modules" -L "$modules" -lLingvaKit \
    "$fixture/K02Baseline.swift" -o "$base/K02Baseline"
  "$base/K02Baseline" "$base/replay" > "$base/client.log"
  cmp "$fixture/schema33.json" "$base/replay/schema33.json"
  cmp "$fixture/schema33.json" "$base/replay/resaved.json"
)

replay_k02 debug
replay_k02 release
cmp .build/K02Replay/debug/client.log .build/K02Replay/release/client.log
shasum -a 256 docs/project/generator-baselines/K02/schema33.json
```

The versioned file is 19,165 bytes with SHA-256 `e5af2decda27dc8ab0f9260d56cb52ec12378f274915abd1cb13fb803e0546f0`. The full core Debug suite passed 1,001 tests under Apple Swift 6.4.4. Debug and optimized clients generated and resaved identical bytes and matched all six diagnostics.
