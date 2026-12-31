"""Verify the seeded Swift trace independently and report descriptive Step 3 comparisons."""

from collections import Counter
from dataclasses import dataclass
from fractions import Fraction
from hashlib import sha256
from itertools import product
from pathlib import Path
from struct import pack
import argparse
import json
import sys
from typing import Iterable

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import step3_reference as reference


DOMAIN = b"Lingva|rng1|geography.subdivisions|"
SEED_COUNT = 4096
POPULATIONS = ("small", "medium", "large")
GEOGRAPHIES = ("compact", "continuous", "mountainous", "archipelago", "dispersed")
PROFILES = tuple(product(POPULATIONS, GEOGRAPHIES))
CELLS = reference.JOINT_CELLS
FIELDS = ("seed", "case", "population", "geography", "units", "terminals", "slots", "requests")
HEADER = "\t".join(FIELDS)


@dataclass(frozen=True)
class Case:
    name: str
    coordinate: int
    population: str | None
    geography: str | None


@dataclass(frozen=True)
class Observation:
    population: str
    geography: str
    units: int
    terminals: int
    slots: str

    @property
    def cell(self) -> tuple[int, int]:
        return self.units, self.terminals


CASES = (
    *(Case("fixed", 1, population, geography) for population, geography in PROFILES),
    Case("automatic", 2, None, None),
    Case("overlap-small", 3, "small", "mountainous"),
    Case("overlap-large", 4, "large", "compact"),
)
CLASS_EFFECTS = tuple(
    ((before, geography), (after, geography))
    for before, after in zip(POPULATIONS, POPULATIONS[1:])
    for geography in GEOGRAPHIES
)
GEOGRAPHY_EFFECTS = tuple(
    ((population, "compact"), (population, "mountainous")) for population in POPULATIONS
)
EFFECTS = CLASS_EFFECTS + GEOGRAPHY_EFFECTS


def rank(seed: int, coordinate: int, purpose: int, slot_type: int, slot: int, bound: int) -> int:
    """Reproduce the documented seven-field encoding with the Python standard library."""
    attempt = 0
    threshold = (1 << 64) % bound
    while True:
        digest = sha256(DOMAIN + pack(">7Q", seed, coordinate, 0, purpose, slot_type, slot, attempt)).digest()
        candidate = int.from_bytes(digest[:8], "big")
        if candidate >= threshold:
            return candidate % bound
        attempt += 1


def expected_fields(seed: int, case: Case) -> tuple[str, ...]:
    """Independently calculate the active slots and ordered requests for one planned case."""
    trace = []

    def read(label: str, purpose: int, slot_type: int, slot: int, bound: int) -> int:
        value = rank(seed, case.coordinate, purpose, slot_type, slot, bound)
        trace.append(f"{label}:{bound}:{value}")
        return value

    population = case.population or POPULATIONS[read("population", 1, 0, 0, 3)]
    geography = case.geography or GEOGRAPHIES[read("geography", 2, 0, 0, 5)]
    cutoff = reference.POPULATIONS[population] + reference.GEOGRAPHIES[geography]
    slots = [("initial", 1, 1)]
    for index in range(2):
        if read(f"opportunity{index}", 3, 2, index + 1, 8) < cutoff:
            slots.append((f"extra{index}", 2, index + 1))
    counts = [1 + (read(f"split-{label}", 4, kind, slot, 8) == 0) for label, kind, slot in slots]
    outcome = ",".join(f"{label}={count}" for (label, _, _), count in zip(slots, counts))
    return (
        str(seed), case.name, population, geography, str(len(slots)), str(sum(counts)), outcome, ",".join(trace)
    )


def measure(joint: Counter, law: dict, sample_size: int) -> dict:
    observed = [Fraction(joint[cell], sample_size) for cell in CELLS]
    observed_units = sum(units * mass for (units, _), mass in zip(CELLS, observed))
    observed_terminals = sum(terminals * mass for (_, terminals), mass in zip(CELLS, observed))
    expected_units, expected_terminals, _ = reference.summary(law)
    return {
        "observed_counts": [joint[cell] for cell in CELLS],
        "reference_probabilities": [str(law[cell]) for cell in CELLS],
        "observed_means": [str(observed_units), str(observed_terminals)],
        "reference_means": [str(expected_units), str(expected_terminals)],
    }


def label(profile: tuple[str, str]) -> str:
    return "/".join(profile)


def record(row: str, seed: int, case: Case, line: int) -> Observation:
    actual = row.rstrip("\n").split("\t")
    expected = expected_fields(seed, case)
    if len(actual) != len(FIELDS):
        raise ValueError(f"line {line}: expected {len(FIELDS)} TSV columns, got {len(actual)}")
    for field, value, wanted in zip(FIELDS, actual, expected):
        if value != wanted:
            raise ValueError(f"line {line} seed {seed} {case.name} {field}: expected {wanted!r}, got {value!r}")
    _, _, population, geography, units, terminals, slots, _ = actual
    return Observation(population, geography, int(units), int(terminals), slots)


def summarize(lines: Iterable[str], seed_count: int = SEED_COUNT) -> dict:
    if seed_count <= 0:
        raise ValueError("the seed count must be positive")
    rows = iter(lines)
    if next(rows, "").rstrip("\n") != HEADER:
        raise ValueError("expected the seeded-trial TSV header")
    fixed = {profile: Counter() for profile in PROFILES}
    automatic, profile_counts, pooled, second_only = Counter(), Counter(), Counter(), Counter()
    deltas = {effect: Counter() for effect in EFFECTS}
    unit_deltas = Counter()
    overlap = Counter()
    small_counts, large_counts = Counter(), Counter()
    line = 1

    for seed in range(seed_count):
        paired = {}
        for case in CASES:
            line += 1
            row = next(rows, None)
            if row is None:
                raise ValueError(f"line {line}: missing row for seed {seed} {case.name}")
            observed = record(row, seed, case, line)
            profile = (observed.population, observed.geography)
            if "extra1=" in observed.slots and "extra0=" not in observed.slots:
                second_only[case.name] += 1
            if case.name == "fixed":
                paired[profile] = observed
                fixed[profile][observed.cell] += 1
                pooled[observed.cell] += 1
            elif case.name == "automatic":
                automatic[observed.cell] += 1
                profile_counts[profile] += 1
            elif case.name == "overlap-small":
                small = observed.terminals
                small_counts[small] += 1
            else:
                large = observed.terminals
                large_counts[large] += 1
                overlap[(small > large) - (small < large)] += 1
        for before, after in EFFECTS:
            baseline, changed = paired[before], paired[after]
            terminal_delta = changed.terminals - baseline.terminals
            unit_delta = changed.units - baseline.units
            if not (0 <= terminal_delta <= 4 and 0 <= unit_delta <= 2):
                raise ValueError(f"seed {seed}: invalid paired delta {label(before)} to {label(after)}")
            deltas[before, after][terminal_delta] += 1
            unit_deltas[before, after] += unit_delta

    if next(rows, None) is not None:
        raise ValueError(f"line {line + 1}: unexpected extra row")
    small_more, ties, small_less, shared_mass = reference.terminal_comparison()
    trial_outcome = [Fraction(3, 4), Fraction(7, 32), Fraction(1, 32)]
    paired_law = Counter()
    for a, b in product(range(3), repeat=2):
        paired_law[a + b] += trial_outcome[a] * trial_outcome[b]

    return {
        "seeds": [0, seed_count - 1],
        "coordinates": {case.name: case.coordinate for case in CASES},
        "variant": 0,
        "rows": line - 1,
        "cell_order": [f"{units}/{terminals}" for units, terminals in CELLS],
        "fixed_profiles": {
            label(profile): measure(fixed[profile], reference.joint_distribution(*profile), seed_count)
            for profile in PROFILES
        },
        "fixed_equal_profile_mixture": measure(pooled, reference.mixed_distribution(), seed_count * len(PROFILES)),
        "automatic_profiles": {
            **measure(automatic, reference.mixed_distribution(), seed_count),
            "observed_profile_counts": {label(profile): profile_counts[profile] for profile in PROFILES},
            "reference_profile_probability": "1/15",
        },
        "second_extra_only_counts": {case: second_only[case] for case in ("fixed", "automatic", "overlap-small", "overlap-large")},
        "paired_effects": {
            "terminal_delta_order": list(range(5)),
            "reference_terminal_delta_probabilities": [str(paired_law[delta]) for delta in range(5)],
            "reference_mean_unit_delta": "1/2",
            "reference_mean_terminal_delta": "9/16",
            "comparisons": {
                f"{label(before)} -> {label(after)}": {
                    "observed_terminal_delta_counts": [deltas[before, after][delta] for delta in range(5)],
                    "observed_mean_unit_delta": str(Fraction(unit_deltas[before, after], seed_count)),
                    "observed_mean_terminal_delta": str(Fraction(
                        sum(delta * count for delta, count in deltas[before, after].items()), seed_count
                    )),
                }
                for before, after in EFFECTS
            },
        },
        "independent_coordinate_overlap": {
            "profiles": ["small/mountainous", "large/compact"],
            "comparison_order": ["small_fewer", "tie", "small_more"],
            "observed_comparison_counts": [overlap[relation] for relation in (-1, 0, 1)],
            "reference_comparison_probabilities": [str(probability) for probability in (small_less, ties, small_more)],
            "observed_shared_terminal_mass": str(Fraction(sum((small_counts & large_counts).values()), seed_count)),
            "reference_shared_terminal_mass": str(shared_mass),
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", type=Path, help="TSV generated by Trial.swift")
    args = parser.parse_args()
    try:
        with args.trace.open(encoding="utf-8") as lines:
            report = summarize(lines)
    except (OSError, ValueError) as error:
        print(f"seeded Step 3 check failed: {error}", file=sys.stderr)
        return 1
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
