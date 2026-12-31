"""Exact reference for the bounded Step 2 planning trial."""

from __future__ import annotations

import argparse
import json
import sys
from collections import Counter
from fractions import Fraction
from itertools import product
from pathlib import Path
from typing import Iterable

Shape = tuple["Shape", "Shape"] | None
PROBABILITIES = (Fraction(1, 8), Fraction(1, 4), Fraction(1, 2))
TAPE_SLOTS = ("L", "R", "LL", "LR", "RL", "RR")
TAPES = tuple("".join(bits) for bits in product("01", repeat=len(TAPE_SLOTS)))
ISOLATE: Shape = None


def shape_code(shape: Shape) -> str:
    if shape is None:
        return "."
    left, right = shape
    return f"({shape_code(left)},{shape_code(right)})"


def leaf_depths(shape: Shape) -> tuple[int, ...]:
    """Depths in leaf traversal order, measured from the root at depth zero."""
    if shape is None:
        return (0,)
    left, right = shape
    return tuple(depth + 1 for depth in leaf_depths(left) + leaf_depths(right))


def family_distribution(p: Fraction) -> dict[Shape, Fraction]:
    """Combine the two obligatory children, each with two opportunities along a path."""
    if not isinstance(p, Fraction) or not 0 <= p <= 1:
        raise ValueError("p must be an exact Fraction in [0, 1]")
    child = {None: Fraction(1)}
    for _ in range(2):
        child = {
            None: 1 - p,
            **{(left, right): p * a * b for left, a in child.items() for right, b in child.items()},
        }
    return {
        (left, right): a * b
        for left, a in child.items() for right, b in child.items()
        if a and b
    }


def joint_distribution(p: Fraction) -> dict[tuple[int, int], Fraction]:
    """Probability by (number of terminal languages, maximum depth)."""
    joint = Counter()
    for shape, mass in family_distribution(p).items():
        depths = leaf_depths(shape)
        joint[len(depths), max(depths)] += mass
    return dict(sorted(joint.items()))


def published_means(p: Fraction, roots: Fraction) -> tuple[Fraction, Fraction]:
    """Splice the published Step 1 mix and Step 3 trial onto a mean root count."""
    if not isinstance(roots, Fraction) or roots < 0:
        raise ValueError("the mean root count must be a nonnegative Fraction")
    mean_family = sum(leaves * mass for (leaves, _), mass in joint_distribution(p).items())
    mean_languages = roots * (Fraction(1, 4) + Fraction(3, 4) * mean_family)
    extra_unit_chances = tuple(Fraction(size + terrain, 8)
                               for size, terrain in product((1, 3, 5), (0, 0, 2, 2, 2)))
    mean_units = 1 + 2 * sum(extra_unit_chances) / len(extra_unit_chances)
    mean_varieties = mean_languages * mean_units * Fraction(9, 8)
    return mean_languages, mean_varieties


def tape_outcome(tape: str) -> tuple[Shape, tuple[str, ...]]:
    """Evaluate forced stop/split decisions at reference coordinates."""
    if not isinstance(tape, str) or len(tape) != len(TAPE_SLOTS) or set(tape) - {"0", "1"}:
        raise ValueError("tape must contain six characters from 0 and 1")
    decisions = dict(zip(TAPE_SLOTS, tape))
    active = set()

    def expand(path: str) -> Shape:
        if path not in decisions:
            return None
        active.add(path)
        if decisions[path] == "0":
            return None
        return expand(path + "L"), expand(path + "R")

    shape = expand("L"), expand("R")
    return shape, tuple(path for path in TAPE_SLOTS if path in active)


def exact_outcomes(p: Fraction) -> dict[str, dict[str, str]]:
    return {
        "family": {shape_code(shape): str(mass) for shape, mass in family_distribution(p).items()},
        "isolate": {shape_code(ISOLATE): "1"},
    }


def _fraction(value: object, field: str) -> Fraction:
    if not isinstance(value, str):
        raise ValueError(f"{field} must be an exact rational string")
    try:
        fraction = Fraction(value)
    except (ValueError, ZeroDivisionError) as error:
        raise ValueError(f"{field}: invalid rational {value!r}") from error
    if not 0 <= fraction <= 1:
        raise ValueError(f"{field}: {fraction} is outside [0, 1]")
    return fraction


def _unique_object(pairs: list[tuple[str, object]]) -> dict[str, object]:
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key {key!r}")
        result[key] = value
    return result


def read_json(text: str) -> object:
    return json.loads(text, object_pairs_hook=_unique_object)


def check_outcomes(p: Fraction, supplied: object) -> int:
    """Compare exact conditional masses, separately for family and isolate."""
    expected = exact_outcomes(p)
    if not isinstance(supplied, dict) or supplied.keys() != expected.keys():
        raise ValueError("expected separate family and isolate objects")
    for kind, shapes in expected.items():
        candidate = supplied[kind]
        if not isinstance(candidate, dict) or candidate.keys() != shapes.keys():
            actual_keys = set(candidate) if isinstance(candidate, dict) else set()
            raise ValueError(f"{kind}: missing shapes {sorted(shapes.keys() - actual_keys)}, "
                             f"unexpected shapes {sorted(actual_keys - shapes.keys())}")
        for shape, mass in shapes.items():
            field = f"{kind} {shape}"
            actual = _fraction(candidate[shape], field)
            if actual != Fraction(mass):
                raise ValueError(f"{field}: expected mass {mass}, got {actual}")
    return sum(map(len, expected.values()))


def tape_rows() -> Iterable[dict[str, object]]:
    for tape in TAPES:
        shape, active = tape_outcome(tape)
        yield {"tape": tape, "shape": shape_code(shape), "active": list(active)}


def check_tapes(lines: Iterable[str]) -> int:
    """Require each forced tape and exactly the decisions used; input order is immaterial."""
    seen = set()
    for line_number, line in enumerate(lines, start=1):
        try:
            row = read_json(line)
            if not isinstance(row, dict) or row.keys() != {"tape", "shape", "active"}:
                raise ValueError("expected tape, shape and active fields")
            tape = row["tape"]
            expected, active = tape_outcome(tape)
            if tape in seen:
                raise ValueError(f"duplicate tape {tape}")
            seen.add(tape)
            if row["shape"] != shape_code(expected):
                raise ValueError(f"tape {tape}: expected shape {shape_code(expected)}, got {row['shape']!r}")
            observed = row["active"]
            if (not isinstance(observed, list) or not all(isinstance(slot, str) for slot in observed)
                    or len(observed) != len(active) or set(observed) != set(active)):
                raise ValueError(f"tape {tape}: expected active slots {list(active)}, got {observed!r}")
        except ValueError as error:
            raise ValueError(f"line {line_number}: {error}") from error
    missing = sorted(set(TAPES) - seen)
    if missing:
        raise ValueError(f"missing {len(missing)} tapes, first missing {missing[0]}")
    return len(seen)


def report() -> None:
    for p in PROBABILITIES:
        joint = joint_distribution(p)
        family_mean = sum(leaves * mass for (leaves, _), mass in joint.items())
        depth_mean = sum(depth * mass for (_, depth), mass in joint.items())
        language_mean, variety_mean = published_means(p, Fraction(3))
        print(f"p={p} | {len(family_distribution(p))} family shapes | mean leaves={family_mean} | mean maximum depth={depth_mean}")
        print("  leaves/depth", ", ".join(f"{leaves}/{depth}={mass}" for (leaves, depth), mass in joint.items()))
        print(f"  Compact mean languages={language_mean} | mean varieties={variety_mean}")
    print(f"isolate {shape_code(ISOLATE)} | 1 leaf | depth 0 | 0 split decisions")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    subcommands = parser.add_subparsers(dest="command", required=True)
    subcommands.add_parser("report", help="print exact results for the three published trial probabilities")
    subcommands.add_parser("tapes", help="write the 64 forced family cases as JSON Lines")
    subcommands.add_parser("check-tapes", help="compare forced tape outcomes from a JSON Lines file").add_argument("file", type=Path)
    subcommands.add_parser("outcomes", help="write the exact ordered shape masses as JSON").add_argument("p")
    check = subcommands.add_parser("check-outcomes", help="compare exact shape masses from a JSON file")
    check.add_argument("p")
    check.add_argument("file", type=Path)
    args = parser.parse_args(argv)
    try:
        if args.command == "report":
            report()
        elif args.command == "tapes":
            for row in tape_rows():
                print(json.dumps(row, sort_keys=True))
        elif args.command == "check-tapes":
            with args.file.open(encoding="utf-8") as stream:
                count = check_tapes(stream)
            print(f"Matched {count} forced family tapes.")
        elif args.command == "outcomes":
            print(json.dumps(exact_outcomes(_fraction(args.p, "p")), sort_keys=True, indent=2))
        else:
            p = _fraction(args.p, "p")
            count = check_outcomes(p, read_json(args.file.read_text(encoding="utf-8")))
            print(f"Matched {count} exact outcomes across family and isolate distributions.")
    except (OSError, ValueError) as error:
        parser.exit(1, f"step2_reference: {error}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
