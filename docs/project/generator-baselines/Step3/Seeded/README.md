# Seeded Step 3 population and geography trial

[Trial.swift](Trial.swift) runs the existing internal subdivision planner and draw stream on public seeds 0 through 4095. Each row represents one language scope, with local unit and terminal variety counts. Use [results.json](results.json) for all 15 named profiles, all nine joint cells, the exact reference probabilities and means, and the paired comparisons. Observed counts are integers. Means and reference probabilities are exact fractions. The [Step 3 reference](../README.md) supplies the ideal joint law.

## What the seeds show

| Sweep | Rows | Mean local units | Mean terminal varieties |
| --- | ---: | ---: | ---: |
| All 15 fixed profiles, equally weighted | 61,440 | 2.052116 | 2.316781 |
| Automatic population class and geography | 4,096 | 2.057129 | 2.308105 |
| Equal-label reference | | 2.05 | 2.30625 |

The fixed sweep reuses birth coordinate 1 for every profile at a given seed. This pairs the same two extra opportunities and the same split ranks for slots present in both profiles. The automatic sweep uses coordinate 2 and requests both profile fields. Its realized profile counts range from 236 to 294. The ideal mixture gives each profile probability 1/15. All cases use variant zero and a capacity of six.

### Paired changes

Changing from compact to mountainous adds 2/8 to the opportunity cutoff, as does moving up one population class. On a given coordinate, either change can add units while retaining the existing units and their split ranks. Here are representative paired terminal differences from the 13 comparisons in the aggregate.

| Before and after | Zero difference | +1 | +2 | +3 | +4 | Mean difference |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Small compact to medium compact | 2,275 | 1,352 | 414 | 53 | 2 | 0.572998 |
| Medium compact to medium mountainous | 2,263 | 1,370 | 394 | 65 | 4 | 0.578369 |
| Large compact to large mountainous | 2,349 | 1,300 | 379 | 60 | 8 | 0.554199 |

The paired reference mean is 1/2 additional local unit and 9/16 additional terminal variety. Each extra opportunity has a 1/4 chance of becoming active under the higher cutoff. A newly active unit contributes one or two terminal varieties. The reference distribution for a terminal difference from 0 to 4 is `[576, 336, 97, 14, 1]/1024`. Labels with the same cutoff give the same realized slots, ranks and outcome on each fixed seed, including compact and continuous. The checker still verifies each label.

### Separate-coordinate overlap

Small mountainous at coordinate 3 had fewer terminals than large compact at coordinate 4 on 2,187 seeds, tied on 1,108 and had more on 801 (19.56%). Their empirical terminal distributions share 383/512 of their probability mass. The ideal independent-rank comparison gives roughly 19.56% for small mountainous having more and 3/4 shared terminal mass.

These are descriptive comparisons for a finite set of deterministic draws. Relative population and the supplied geography affect the simulation's chance of adding units. A profile still admits overlapping counts. Interpret geographic profile, descent and genealogical isolation separately. An isolate such as Sola can have several dialects. Geographic placement, historical relationships and actual population sizes require their own evidence. The two separate coordinates give different trial addresses. The ideal independent-rank law supplies a benchmark, and the finite sweep gives descriptive observations.

## Reproduce

From the repository root in a prepared G00 checkout, use Bash and Python 3.10 or later. The driver compiles directly alongside the internal types. Keep generated traces in the scratch directory.

```bash
set -euo pipefail
source .build/G00/environment.sh T02SeededCalibration
reference=docs/project/generator-baselines/Step3
seeded="$reference/Seeded"
geography=Sources/LingvaGenerator/Geography
sources=(
    Sources/LingvaGenerator/Contracts/GenerationError.swift
    "$geography/DialectTrial.swift" "$geography/DialectSubdivision.swift"
    "$geography/SubdivisionProfileTrial.swift" "$geography/SubdivisionDrawStream.swift"
    "$seeded/Trial.swift"
)

swiftc -swift-version 6 -module-cache-path "$base/modules" "${sources[@]}" -o "$base/Trial-Debug"
swiftc -O -swift-version 6 -module-cache-path "$base/modules" "${sources[@]}" -o "$base/Trial-Release"
env -u SWIFT_DETERMINISTIC_HASHING "$base/Trial-Debug" > "$base/debug.tsv"
env -u SWIFT_DETERMINISTIC_HASHING "$base/Trial-Release" > "$base/release.tsv"
SWIFT_DETERMINISTIC_HASHING=1 "$base/Trial-Release" > "$base/release-deterministic.tsv"
cmp "$base/debug.tsv" "$base/release.tsv"
cmp "$base/release.tsv" "$base/release-deterministic.tsv"

python3 -B "$seeded/check.py" "$base/debug.tsv" > "$base/debug.json"
python3 -B -O "$seeded/check.py" "$base/release-deterministic.tsv" > "$base/release.json"
cmp "$base/debug.json" "$base/release.json"
cmp "$base/debug.json" "$seeded/results.json"
python3 -B -m unittest discover -s "$seeded" -v
python3 -B -O -m unittest discover -s "$seeded" -v
python3 -B -m unittest discover -s "$reference" -v
python3 -B -O -m unittest discover -s "$reference" -v
python3 -B docs/project/check-generator-roadmap.py
swift test -debug-info-format none "${options[@]}" \
    --filter 'T02SubdivisionDrawStream|T02SubdivisionProfileTrial|T02DialectSubdivision|T02DialectTrial'
shasum -a 256 "$base/debug.tsv" "$seeded/results.json"
```

Apple Swift 6.4.4 produced 73,728 data rows. The trace SHA-256 is `a95e299d1cb9bb08991a06024b99dca0900c41886f3004158bd012c6da5f921a`. The aggregate SHA-256 is `12f457641d5eebcc41a83c5ee9aa68cc274879c132af44148902ec9b4c5f8eb7`.

[check.py](check.py) independently evaluates the fixed-width draw encoding, profile rank choices and active split slots, then checks every observed label, unit count, terminal count, slot and requested rank in order. A successful second opportunity retains the `extra1` slot when the first is absent. The driver and checker compare replay bytes and trial decisions. The reference probabilities describe the count model without imposing statistical thresholds on this sample.
