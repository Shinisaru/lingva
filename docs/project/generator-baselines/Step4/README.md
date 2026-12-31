# Step 4 contact opportunity trial

This offline reference enumerates exact probabilities for small synthetic frames supplied to the [Step 4 calibration experiment](../../generator-calibration.md#steps-25--scale-and-reach). It measures opportunities before any borrowing. The [Step 4 roadmap](../../roadmap.md#step-4--language-contact) covers the eventual contact design. The experiment supplies no geography, historical chronology, strengths, influence rankings, borrowing, or production defaults.

## Frame and draws

A community row is `[id, family, population]`, with a unique string ID, a family label and a population band of small, medium or large. A pair row is `[donor, recipient, kind, timing]`. The kind is ordinary, separated or distant. Timing is true for a supplied viable opportunity and false for a supplied impossible one.

All classifications are explicit and directional. An omitted ordered pair is outside the trial. A false timing row remains visible with zero probability and never enters a distant pool. Declare each ordered pair at most once. Distant rows supply the eligible non-neighbours for that direction. There is no rule here that infers the reverse row, computes viability or uses genealogy to decide eligibility. This complete test frame supplies one possible direction.

~~~
{
  "communities": [["donor", "F1", "large"], ["recipient", "F2", "small"]],
  "pairs": [["donor", "recipient", "ordinary", true]]
}
~~~

Eligible ordinary and separated rows use independent binary draws. Each recipient with at least one viable distant candidate has an independent draw for one additional edge. If it succeeds, choose uniformly over that recipient's supplied viable distant donors. With k candidates and distant rate r, each has mass r/k and the empty selection has mass 1−r. Two distant donors to the same recipient cannot occur in one outcome. Recipients with empty pools contribute no distant draw. Independence between these draws and uniform selection within a distant pool are trial conventions.

| Experiment | Ordinary | Separated | Distant, per eligible recipient |
| --- | --- | --- | --- |
| baseline | 1/2 | 1/4 | 1/8 |
| population | 1/2 + offset | 1/4 + offset | 1/8 |
| half | 1/4 | 1/8 | 1/16 |
| double | 1 | 1/2 | 1/4 |

The population offset is +1/8 for two large endpoints, −1/8 for two small endpoints and zero otherwise. It applies symmetrically to eligible neighbour directions when both are supplied. The distant draw uses its recipient-level rate and a uniform donor choice throughout this comparison. The half and double experiments scale the baseline alone and cap a doubled probability at one. Population bands carry no information about prestige or historical influence.

## What to compare

The report gives an incoming count distribution and probability of isolation for each community, a count distribution for mutual ties and cross-family edges per graph, and marginals for every supplied pair. Isolation means no incident edge. A community that only sends a contact still has zero incoming edges. A mutual tie counts two opposite directed edges once. Cross-family counts treat each direction separately.

The built-in frame has five communities, an ordinary large same-family pair, separated mixed and small pairs, two viable distant candidates into D and a viable distant direction into A. One neighbour direction and one distant direction have impossible timing. E has no supplied rows. The baseline supports 384 graphs. D's incoming count masses at zero, one and two are 21/32, 5/16 and 1/32. A's isolation probability is 105/512. The double experiment supports 96 graphs because the two ordinary directions are certain. Counts are exact reduced rational strings. Unlisted count cells have zero mass. Frames are bounded to six communities and 65,536 possible graphs per experiment.

Run from the checkout root with Python 3 and the standard library.

~~~sh
python3 -B docs/project/generator-baselines/Step4/step4_reference.py
python3 -B -O docs/project/generator-baselines/Step4/step4_reference.py
python3 -B -m unittest discover -s docs/project/generator-baselines/Step4 -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/Step4 -v
~~~

For a future sampled run, retain the input frame and the experiment setting. Export every observed graph as a JSON array of `[donor, recipient]` edges on its own line in a UTF-8 file. Include empty graphs as `[]`. Use repeated lines for repeated draws. Keep one experiment per file. The command validates graph support and reports sample size and observed fractions alongside the exact distributions. The default experiment for a sample is baseline. Omit the frame option to use the built-in frame.

~~~sh
python3 -B docs/project/generator-baselines/Step4/step4_reference.py \
  --frame .build/C01ContactTrial/frame.json --experiment baseline \
  --observations .build/C01ContactTrial/observations.jsonl
~~~

Separate observations with LF or CRLF. A malformed JSON row, invalid UTF-8 or unsupported graph fails at its line number without a summary. Positive-mass graphs can occur any number of times in a finite sample. Compare observed frequencies to the exact fractions using the sampling setup and sample size. This report has no statistical pass threshold or seeded compatibility claim.
