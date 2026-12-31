# Step 1 Compact seed replay

Run the production Swift sampler at breadth 0 (Compact), for source creation ordinal 1 and variant 0. Use an untouched source with automatic counts and generate exactly one observation for each seed from 0 through 65,535 in ascending order. The `F` and `I` symbols mean family and isolate, in sampling slot order.

Write ASCII TSV with the decimal seed (use `0` for zero and omit leading zeroes), one TAB, two to four uppercase `F` or `I` symbols, and one LF. Include the LF on the final row. Start the file with the seed 0 observation. The canonical reference begins with these three rows.

```text
0	FFI
1	IIFF
2	IFFF
```

From the workspace root, replace the path with the Swift output file.

```sh
python3 -B docs/project/generator-baselines/Step1/check.py path/to/swift-compact.tsv
```

The comparator reads the file in order and checks every seed and kind against the planning oracle. A differing kind reports the seed and first differing 1-based slot, including the end of a shorter row. An invalid stream exits with status 1 and a diagnostic on stderr. A valid stream yields a JSON report on stdout. The 12 cells are ordered by total lineage count, then isolate count. Each has an observed and expected count. The maximum absolute deviation uses the binomial standard error of each cell count. [Planning oracle](../../generator-calibration.py) · [Calibration model](../../generator-calibration.md)

The reference contains **65,536 rows** and **644,212 bytes**. Its SHA-256 is `4ab10bb52d26c62f2715182b68817fc959d0f6a76bbc45dcc053f2ce29ada4e7`. The maximum deviation is **1.902999749** standard errors, for two lineages with one isolate. Keep generated streams under the workspace's `.build` directory.

Run the reference and malformed-input controls in normal and optimized Python 3.8 or later.

```sh
python3 -B -m unittest discover -s docs/project/generator-baselines/Step1 -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/Step1 -v
```
