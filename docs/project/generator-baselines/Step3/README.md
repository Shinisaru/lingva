# Step 3 population and geography trial

This reference reproduces the [published Step 3 estimate](../../generator-calibration.md#steps-25--scale-and-reach) for local units and terminal varieties. It uses the three relative population classes and the [five named geographies](../../roadmap.md#world-taxonomy), with equal weight on each of the 15 pairs for the mixed estimate. It is an independent planning trial. The tables count units and varieties per language.

## Exact results

Starting with one local unit, make two independent extra-unit decisions at probability `p`. Give each resulting unit one independent binary split opportunity at probability `q = 1/8`. An unsplit unit contributes one terminal variety. A split unit contributes two. The count pair `(U,V)` therefore follows `U = 1 + Binomial(2,p)` and `V = U + Binomial(U,q)` conditional on `U`. The joint mass at `(u,v)` is the mass of `u − 1` extra units times the conditional mass of `v − u` splits.

| Population | Compact, continuous `p` | Mountainous, archipelago, dispersed `p` |
| --- | ---: | ---: |
| Small | 1/8 | 3/8 |
| Medium | 3/8 | 5/8 |
| Large | 5/8 | 7/8 |

The four rates occur in 2, 5, 5 and 3 of the 15 labels respectively. In the equal-label mixture, mean local units are `41/20` and mean terminal varieties are `41/20 × 9/8 = 369/160 = 2.30625`, as published. Here are all nine joint cells, with one common denominator.

| Local units | Terminal varieties | Numerator over 491,520 |
| ---: | ---: | ---: |
| 1 | 1 | 121,408 |
| 1 | 2 | 17,344 |
| 2 | 2 | 145,040 |
| 2 | 3 | 41,440 |
| 2 | 4 | 2,960 |
| 3 | 3 | 109,417 |
| 3 | 4 | 46,893 |
| 3 | 5 | 6,699 |
| 3 | 6 | 319 |

The diagonal gives probability `75173/98304` that none of the units split. Its complement `23131/98304` is the probability of at least one split. A single unsplit unit is only the first diagonal cell, with probability `1897/7680`.

### Overlap and sensitivity

A boosted small case and an unboosted medium case have the same joint law. A boosted medium and an unboosted large case also agree. Keep the labels distinct in the comparison. A swap between equal-law labels is invisible to counts alone.

A small mountainous draw has lower mean terminal count than a large compact draw. The distributions share `3/4` of their terminal mass, computed by summing the smaller of the two masses at each count. For **independent** draws, the smaller-population case has more terminal varieties with probability `105006747/536870912` (about 19.56%), ties with probability `73282725/268435456`, and has fewer with probability `285298715/536870912`. This is a geographic contrast in the trial. It makes no claim about linguistic isolates.

| Split probability `q` | Mean local units | Mean terminal varieties | Probability no unit splits |
| --- | ---: | ---: | ---: |
| 0 | 41/20 | 41/20 | 1 |
| 1/8 | 41/20 | 369/160 | 75173/98304 |
| 1/4 | 41/20 | 41/16 | 11647/20480 |
| 1 | 41/20 | 41/10 | 0 |

These are arithmetic controls. At `q = 0` all mass is on `V = U`; at `q = 1` it is on `V = 2U`. The local-unit distribution is the same at each split probability.

## Compare supplied exhaustive outcomes

Use five independent ranks in `0…7` as comparison coordinates. The first two represent extra-unit decisions. The last three represent potential split decisions for the actual units in order. With `u` units, use only the first `u` split ranks. A rank below the appropriate numerator in eighths is a success. Every active prefix with `u` units occurs on `8^(3−u)` full tapes. The full grid has 32,768 equal-weight tapes per pair. This coordinate convention belongs to the evidence adapter.

- **Joint counts.** `counts` emits JSON with keys `population → geography → "units/terminals"`. For example, `small/compact/1/1` has integer count 21,952. Supply all 15 named profiles and nine joint cells per profile, including any zero cells in sensitivity runs. `check-counts` checks the exact counts from an independent enumeration. It detects a swap across unequal-rate labels and a joint-cell transfer that preserves both marginals.
- **Forced outcomes.** For a single named pair, `check-tapes` accepts a JSON Lines file with each of the 32,768 tapes exactly once in any order. A line such as `{"tape":"77700","units":1,"terminals":1}` is valid for small/compact at `q = 1/8`. The active split rank is `7` and both trailing zeros are inactive. Counts capture which split slots affect the result. They do not expose unused reads or prove how a generator represents collapsed groupings.

Run from the repository root with Python 3.10 or later. These example outputs are checker controls. Replace them with independently produced data for a T02 comparison.

```bash
set -euo pipefail
reference=docs/project/generator-baselines/Step3
base=.build/T02Calibration
mkdir -p "$base"

python3 -B -m unittest discover -s "$reference" -v
python3 -B -O -m unittest discover -s "$reference" -v
python3 -B "$reference/step3_reference.py" report
python3 -B "$reference/step3_reference.py" counts > "$base/counts.json"
python3 -B "$reference/step3_reference.py" check-counts "$base/counts.json"
python3 -B "$reference/step3_reference.py" counts --split-wins 0 > "$base/no-split.json"
python3 -B "$reference/step3_reference.py" check-counts "$base/no-split.json" --split-wins 0
python3 -B docs/project/check-generator-roadmap.py
```

With a supplied tape file, run `python3 -B "$reference/step3_reference.py" check-tapes small compact "$base/supplied.jsonl"`. Optional `--split-wins` takes an integer from 0 to 8, the numerator for `q` in eighths. The default reference numerator is 1. This is a count and probability comparison for the trial. Shares, ancestry, neighbours, actual generator behavior and public contracts are outside its scope.
