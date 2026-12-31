# K01 schema 33 baseline

This fixture records existing LingvaKit behavior at `fd47f7aa146de46d94c0a698a9a773d895a80c55` for K01 compatibility checks. It is synthetic and uses only public Swift 6 APIs. Two varieties share a five-ID inventory and a family. The client attaches the family with `LanguageConfiguration.withFamilyHierarchy` and saves schema 33 through the public writer. The unrestricted variety has ordinary constituent patterns with no position-dependent restriction. The other variety uses one existing word-final nucleus-to-coda ban as a control.

| File | SHA-256 |
| --- | --- |
| [K01Baseline.swift](K01Baseline.swift) | `e4fb6fa1777f327f430dc4e08f3eec89e427325525c8dc1a387d7cc041b1d037` |
| [schema33.json](schema33.json) | `20d62e5fea6e41024e3caa9f162052b895102e98a842bff723e5dfbbe3748e00` |

## Expected results

The table gives the complete legal sets for both supplied and discovered parses. The client compares the stored forms with the supplied parses and repeats discovery and preference checks after reload. The two varieties share form IDs where the forms are legal in both. The labels *shared* and *single* refer to two different segment sequences in one syllable.

| Flat input IDs | Unrestricted legal division | Word-final juncture control | Maximal onset preference among legal parses |
| --- | --- | --- | --- |
| `t a n` | `tan` | None | `tan` in the unrestricted variety |
| `t a n a` | `ta.na`, `tan.a` | Both | `ta.na` |
| `a t a n` | `a.tan` | None | `a.tan` in the unrestricted variety |
| `a t a n a` | `a.ta.na`, `a.tan.a` | Both | `a.ta.na` |
| `a i` | `a.i` with two nuclei, `[a,i]` in one shared nucleus | Both | Both |
| `ai-diphthong` | One ID with an `a`-to-`i` trajectory in one nucleus | Same | Same |

The control rejects an `a → n` nucleus-to-coda contact in the last syllable. The supplied-word diagnostic for `tan` points to syllable 0, coda position 0, and names `forbiddenJunctures[0]` and its left nucleus position 0. On `a.tan` those positions occur in syllable 1. `tan` remains legal as a fragment of unknown word position because a non-final occurrence is possible, as in `tan.a`.

The client also copies the unrestricted `tan` record into the control variety in a disposable JSON file. The loader rejects it under `k01-final-juncture` at `data/1/phonologicalForms/tan/syllables/0/coda/0`. The frozen fixture contains only valid forms.

## Boundaries for K01

The control bans a specific word-final contact. The current constituent lists apply to all syllable positions. They cannot express the planned requirement to permit `n` as a coda only at the end of a word while preserving the other permissions in this fixture.

Existing patterns can exclude the shared `[a,i]` nucleus while retaining single-vowel nuclei. Existing junction bans require two touching margin or constituent occurrences. They cannot forbid `a.i` across empty margins while keeping the two single-vowel nuclei and the shared nucleus available. A flat restriction on the adjacent IDs `a i` sees the same sequence in both divisions. The separate `ai-diphthong` ID stays independent. See the [approved R58 boundary scope](../../phonotactics-generation.md#approved-boundary-scope) for K01 acceptance criteria.

## Reproduce

Run from the repository root in Bash on macOS with Apple Swift 6.4.4. The example uses SwiftPM's SwiftBuild output layout. Build products and generated copies go under `.build/G05Core`. Each client checks that its fresh save equals the frozen bytes and that a second save after reload is identical. The transcript orders parse labels for comparison and makes no claim about search enumeration order.

```bash
set -euo pipefail

baseline="$PWD/docs/project/generator-baselines/K01"
build_root="$PWD/.build/G05Core"

replay() (
    local mode="$1" product_mode="$2" optimization="$3"
    local build="$build_root/$mode" run="$build_root/client-$mode"
    export TMPDIR="$build/tmp" CLANG_MODULE_CACHE_PATH="$build/clang"
    export SWIFTPM_MODULECACHE_OVERRIDE="$build/modules" XDG_CACHE_HOME="$build/cache"
    mkdir -p "$run" "$TMPDIR" "$CLANG_MODULE_CACHE_PATH" "$SWIFTPM_MODULECACHE_OVERRIDE" "$XDG_CACHE_HOME"
    local options=(--disable-sandbox --jobs 3 --scratch-path "$build/build" --cache-path "$build/cache"
        --config-path "$build/config" --security-path "$build/security")
    swift build -c "$mode" -debug-info-format none "${options[@]}"
    local product="$build/build/out/Products/$product_mode"
    swiftc -swift-version 6 -parse-as-library "$optimization" -I "$product" -L "$product" -lLingvaKit \
        "$baseline/K01Baseline.swift" -o "$run/K01Baseline"
    "$run/K01Baseline" "$run" "$baseline/schema33.json" > "$run/client.log"

    if [[ "$mode" == debug ]]; then
        swift test -debug-info-format none "${options[@]}" \
            --filter 'Juncture|Syllabification|SyllablePatternTests|NonlocalPhonotacticsTests|Schema33CompatibilityTests|SavedFamiliesTests|PhonologyFollowUpConfigurationTests'
        swift test -debug-info-format none "${options[@]}"
    fi
)

replay debug Debug -Onone
SWIFT_DETERMINISTIC_HASHING=1 replay release Release -O
cmp "$build_root/client-debug/client.log" "$build_root/client-release/client.log"
shasum -a 256 "$baseline/schema33.json" "$build_root"/client-{debug,release}/{schema33,reopened}.json
```
