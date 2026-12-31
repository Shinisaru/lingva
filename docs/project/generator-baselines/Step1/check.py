"""Compare a Step 1 Compact seed replay with the planning oracle."""

import argparse
from collections import Counter
import hashlib
from itertools import zip_longest
import json
from math import sqrt
from pathlib import Path
import re
import runpy


SAMPLES = 65536
BREADTH = 0
SOURCE = 1
VARIANT = 0
ISOLATE_PROBABILITY = 0.25
ORACLE = Path(__file__).resolve().parents[2] / "generator-calibration.py"
ROW = re.compile(rb"(0|[1-9][0-9]{0,4})\t([FI]{2,4})\n")
MAX_ROW_BYTES = len(str(SAMPLES - 1)) + len("\tFFFF\n")


def compare_rows(rows, trial):
    cells = Counter()
    digest = hashlib.sha256()
    for seed in range(SAMPLES):
        line_number = seed + 1
        row = rows.readline(MAX_ROW_BYTES + 1)
        if not row:
            raise ValueError(f"line {line_number}: missing seed {seed}")
        match = ROW.fullmatch(row)
        if match is None:
            raise ValueError(
                f"line {line_number}, expected seed {seed}: malformed row "
                "(use canonical decimal seed, TAB, two to four F/I kinds, and LF)"
            )
        observed_seed = int(match[1])
        if observed_seed < seed:
            raise ValueError(f"line {line_number}: duplicate seed {observed_seed}, expected seed {seed}")
        if observed_seed > seed:
            raise ValueError(f"line {line_number}: missing seed {seed}, found seed {observed_seed}")

        observed = match[2].decode("ascii")
        expected = trial(seed, source=SOURCE, variant=VARIANT, breadth=BREADTH)
        if observed != expected:
            for slot, (want, found) in enumerate(zip_longest(expected, observed, fillvalue="end of row"), start=1):
                if want != found:
                    raise ValueError(f"seed {seed}, slot {slot}: expected {want}, found {found}")

        cells[len(observed), observed.count("I")] += 1
        digest.update(row)

    if rows.read(1):
        raise ValueError(f"line {SAMPLES + 1}: extra row after seed {SAMPLES - 1}")
    return cells, digest.hexdigest()


def summarize(cells, digest, weights, binomial):
    distribution = weights(BREADTH)
    rank_count = sum(distribution.values())
    results = []
    deviations = []
    for total, weight in sorted(distribution.items()):
        if weight == 0:
            continue
        for isolates, isolate_mass in sorted(binomial(total, ISOLATE_PROBABILITY).items()):
            probability = weight / rank_count * isolate_mass
            expected = SAMPLES * probability
            observed = cells[total, isolates]
            deviations.append(abs(observed - expected) / sqrt(expected * (1 - probability)))
            results.append({"total": total, "isolates": isolates, "observed": observed, "expected": expected})
    return {
        "samples": SAMPLES,
        "cells": results,
        "max_absolute_standard_errors": round(max(deviations), 9),
        "sha256": digest,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("rows", type=Path, help="path to the Swift replay in canonical TSV format")
    args = parser.parse_args()
    oracle = runpy.run_path(str(ORACLE))
    try:
        with args.rows.open("rb") as rows:
            cells, digest = compare_rows(rows, oracle["trial"])
    except (OSError, ValueError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    print(json.dumps(summarize(cells, digest, oracle["weights"], oracle["binomial"]), indent=2))


if __name__ == "__main__":
    main()
