# Step 2 bounded branching reference

This independent calculation reproduces the [Step 2 planning trial](../../generator-calibration.md#steps-25--scale-and-reach). The family root begins with two ordered children at depth 1. Each existing node at depth 1 or 2 independently stops with probability `q = 1 − p` or splits into two ordered children with probability `p`. A stop is terminal. Children born at depth 3 are terminal without a split decision. Depth counts edges from the family or isolate root at depth 0.

A single obligatory child has five shapes. It can stop, or split into an ordered pair whose members can each stop or split once more. Two such children yield 25 ordered family shapes with two to eight terminal languages. An isolate is its own depth-zero terminal language with no split decisions. The automatic trial adds zero extinct side branches. Required ancestors stay in the tree. Optional manual structures such as additional extinct branches, multifurcations and deeper subdivisions belong to separate T01 scenarios under [R90](../../generator-planning-decisions.md). Only automatic trial shapes go into these comparisons.

## Exact results

For a fixed ordered shape with `s` splits and `t` stops at active slots, the mass is `p^s q^t`. The two obligatory children and every terminal at depth 3 contribute no extra factor. A family starts with two leaves. Each accepted split adds one, so the mean is `2 + 2p + 4p²`. A family's maximum depth is at most 1 with probability `q²` and at most 2 with probability `(q + pq²)²`.

| Terminal languages | Maximum depth | Joint probability |
| ---: | ---: | --- |
| 2 | 1 | `q²` |
| 3 | 2 | `2pq³` |
| 4 | 2 | `p²q⁴` |
| 4 | 3 | `4p²q²` |
| 5 | 3 | `2p³q + 4p³q³` |
| 6 | 3 | `6p⁴q²` |
| 7 | 3 | `4p⁵q` |
| 8 | 3 | `p⁶` |

For the Compact single-source splice, the published Step 1 trial averages three roots with an isolate probability of 1/4 per root. Thus mean languages equal three times `1/4 + 3/4 × mean family leaves`. The Step 3 trial has a mean of `41/20` local units per language and `9/8` varieties per unit, giving `369/160` varieties per language. The resulting means match the published rounding.

| Split probability | Mean family leaves | Mean maximum family depth | Mean Compact languages | Mean Compact varieties | Published varieties |
| --- | ---: | ---: | ---: | ---: | ---: |
| `1/8` | `37/16` | `338719/262144` | `381/64` | `140589/10240` | 13.73 |
| `1/4` | `11/4` | `6735/4096` | `111/16` | `40959/2560` | 16.00 |
| `1/2` | `4` | `151/64` | `39/4` | `14391/640` | 22.49 |

At `p = 1/4` the same splice with 3, 4 and 5 mean roots reproduces the single-source language/variety pairs 6.94/16.00, 9.25/21.33 and 11.56/26.67. For four such sources it gives 27.75/64.00, 37.00/85.33 and 46.25/106.66. This reference checks means and Step 2 shape masses. Draft percentiles still come from the original calibration.

## Compare supplied results

The shape notation uses `.` for a terminal language and `(left,right)` for a branch. Keep sibling order when translating a test build's results. For example, `((.,.),.)` and `(.,(.,.))` are different even though both have three leaves and maximum depth 2. Carry the entire automatic tree through the adapter so extra branches appear in the comparison. The shape format abstracts away identities, labels and historical status annotations.

**Forced decisions.** The `tapes` command emits 64 JSON Lines rows. Interpret the six positions left to right as `L R LL LR RL RR`, with `0` for stop and `1` for split. These routes are reference coordinates. A test adapter supplies each forced decision at the corresponding branch and can record requests in any traversal order. The `active` array must list the actual requested coordinates once each. Record the observed requests, including any inactive ones; copying the expected active list would hide eager consumption. An unvisited coordinate has no effect, and depth-3 leaves never request a decision. For example:

```json
{"tape":"100000","shape":"((.,.),.)","active":["L","R","LL","LR"]}
```

The same outcome and active list also result from tape `100011`, since the right child stopped. Sixteen tapes reach only the two initial decisions, 32 reach four decisions, and 16 reach all six. Weighted comparison with independent six-slot Bernoulli tapes sums over all inactive choices and recovers the stopped-tree masses. Check the no-request isolate separately when exercising the production adapter.

**Exact masses.** The `outcomes p` command emits the conditional family and isolate shape distributions as one JSON object. The `check-outcomes` command compares independently supplied exact shape masses under those same two keys. Use exact rational strings such as `"27/256"`. Both distributions sum separately to one. Preserve all shapes with positive mass and their exact weights. Use the tape checker for observed forced requests. Sample frequencies from seed runs cannot be compared for exact equality to these masses.

## Reproduce

Run from the repository root with Python 3.10 or later. These commands create controls and logs under `.build/T01Calibration/`.

```bash
set -euo pipefail
reference=docs/project/generator-baselines/Step2
base=.build/T01Calibration
mkdir -p "$base"

python3 -B -m unittest discover -s "$reference" -v
python3 -B -O -m unittest discover -s "$reference" -v
python3 -B "$reference/step2_reference.py" report
python3 -B "$reference/step2_reference.py" tapes > "$base/tapes.jsonl"
python3 -B "$reference/step2_reference.py" check-tapes "$base/tapes.jsonl"
for p in 1/8 1/4 1/2; do
    outcomes="$base/outcomes-${p%/*}-${p#*/}.json"
    python3 -B "$reference/step2_reference.py" outcomes "$p" > "$outcomes"
    python3 -B "$reference/step2_reference.py" check-outcomes "$p" "$outcomes"
done
python3 -B docs/project/check-generator-roadmap.py
```

The generated files above are checker controls. Substitute independently translated results to compare T01. The tests exercise mirror swaps, hidden inactive requests, missing or repeated tapes, swapped probability mass with unchanged totals and a manual extra branch.
