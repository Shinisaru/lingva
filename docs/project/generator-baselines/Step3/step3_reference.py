"""Exact population/geography reference for the published Step 3 trial."""

from __future__ import annotations

import argparse
import json
import sys
from collections import Counter
from fractions import Fraction
from itertools import product
from math import comb
from pathlib import Path
from typing import Iterable

POPULATIONS = {"small": 1, "medium": 3, "large": 5}
GEOGRAPHIES = {"compact": 0, "continuous": 0, "mountainous": 2, "archipelago": 2, "dispersed": 2}
RANKS = 8
TAPE_LENGTH = 5
TAPE_COUNT = RANKS**TAPE_LENGTH
DEFAULT_SPLIT_WINS = 1
JOINT_CELLS = tuple((units, terminals) for units in range(1, 4) for terminals in range(units, 2 * units + 1))


def _unit_wins(population: str, geography: str) -> int:
    if population not in POPULATIONS:
        raise ValueError(f"unknown population {population!r}")
    if geography not in GEOGRAPHIES:
        raise ValueError(f"unknown geography {geography!r}")
    return POPULATIONS[population] + GEOGRAPHIES[geography]


def _check_split_wins(split_wins: int) -> None:
    if type(split_wins) is not int or not 0 <= split_wins <= RANKS:
        raise ValueError("split wins must be an integer from 0 to 8")


def joint_distribution(
    population: str, geography: str, split_wins: int = DEFAULT_SPLIT_WINS
) -> dict[tuple[int, int], Fraction]:
    """Probability of (local units, terminal varieties) for one named stratum."""
    unit_wins = _unit_wins(population, geography)
    _check_split_wins(split_wins)
    p = Fraction(unit_wins, RANKS)
    q = Fraction(split_wins, RANKS)
    joint = {}
    for units, terminals in JOINT_CELLS:
        extras = units - 1
        splits = terminals - units
        units_mass = comb(2, extras) * p**extras * (1 - p)**(2 - extras)
        split_mass = comb(units, splits) * q**splits * (1 - q)**(units - splits)
        joint[units, terminals] = units_mass * split_mass
    return joint


def mixed_distribution(split_wins: int = DEFAULT_SPLIT_WINS) -> dict[tuple[int, int], Fraction]:
    """Equal population and geography classes, including labels that share a law."""
    mass = Counter()
    strata = len(POPULATIONS) * len(GEOGRAPHIES)
    for population, geography in product(POPULATIONS, GEOGRAPHIES):
        for cell, probability in joint_distribution(population, geography, split_wins).items():
            mass[cell] += probability / strata
    return dict(sorted(mass.items()))


def summary(joint: dict[tuple[int, int], Fraction]) -> tuple[Fraction, Fraction, Fraction]:
    """Mean units, mean terminals, and probability of no unit splitting."""
    return (
        sum(units * mass for (units, _), mass in joint.items()),
        sum(terminals * mass for (_, terminals), mass in joint.items()),
        sum(mass for (units, terminals), mass in joint.items() if units == terminals),
    )


def terminal_comparison(split_wins: int = DEFAULT_SPLIT_WINS) -> tuple[Fraction, Fraction, Fraction, Fraction]:
    """Independent small mountainous vs large compact, then shared marginal mass."""
    def terminals(population: str, geography: str) -> Counter:
        marginal = Counter()
        for (_, count), mass in joint_distribution(population, geography, split_wins).items():
            marginal[count] += mass
        return marginal

    small = terminals("small", "mountainous")
    large = terminals("large", "compact")
    masses = {1: Fraction(0), 0: Fraction(0), -1: Fraction(0)}
    for (left, a), (right, b) in product(small.items(), large.items()):
        relation = (left > right) - (left < right)
        masses[relation] += a * b
    shared = sum(min(small[count], large[count]) for count in small.keys() | large.keys())
    return masses[1], masses[0], masses[-1], shared


def exact_counts(split_wins: int = DEFAULT_SPLIT_WINS) -> dict[str, dict[str, dict[str, int]]]:
    """Integer cell counts over 8**5 equally likely tapes for each stratum."""
    return {
        pop: {
            geo: {
                f"{units}/{terminals}": int(mass * TAPE_COUNT)
                for (units, terminals), mass in joint_distribution(pop, geo, split_wins).items()
            }
            for geo in GEOGRAPHIES
        }
        for pop in POPULATIONS
    }


def _unique_object(pairs: list[tuple[str, object]]) -> dict[str, object]:
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key {key!r}")
        result[key] = value
    return result


def read_json(text: str) -> object:
    return json.loads(text, object_pairs_hook=_unique_object)


def check_counts(supplied: object, split_wins: int = DEFAULT_SPLIT_WINS) -> int:
    """Compare every labeled joint cell, including explicit zero cells."""
    def compare(expected: dict, actual: object, path: str) -> int:
        if not isinstance(actual, dict):
            raise ValueError(f"{path}: expected an object")
        if actual.keys() != expected.keys():
            missing = sorted(expected.keys() - actual.keys())
            extra = sorted(actual.keys() - expected.keys(), key=repr)
            raise ValueError(f"{path}: missing keys {missing}, unexpected keys {extra}")
        checked = 0
        for key, expected_value in expected.items():
            value = actual[key]
            field = f"{path}/{key}"
            if isinstance(expected_value, dict):
                checked += compare(expected_value, value, field)
            else:
                if type(value) is not int or value != expected_value:
                    raise ValueError(f"{field}: expected count {expected_value}, got {value!r}")
                checked += 1
        return checked

    return compare(exact_counts(split_wins), supplied, "counts")


def _tape_result(tape: str, unit_wins: int, split_wins: int) -> tuple[int, int]:
    if not isinstance(tape, str) or len(tape) != TAPE_LENGTH or set(tape).difference("01234567"):
        raise ValueError("tape must contain five octal digits")
    ranks = tuple(map(int, tape))
    units = 1 + sum(rank < unit_wins for rank in ranks[:2])
    return units, units + sum(rank < split_wins for rank in ranks[2:2 + units])


def tape_result(
    population: str, geography: str, tape: str, split_wins: int = DEFAULT_SPLIT_WINS
) -> tuple[int, int]:
    _check_split_wins(split_wins)
    return _tape_result(tape, _unit_wins(population, geography), split_wins)


def check_tapes(
    population: str, geography: str, lines: Iterable[str], split_wins: int = DEFAULT_SPLIT_WINS
) -> int:
    """Check all forced outcomes for one stratum, in any input order."""
    _check_split_wins(split_wins)
    unit_wins = _unit_wins(population, geography)
    seen = bytearray(TAPE_COUNT)
    count = 0
    for line_number, line in enumerate(lines, start=1):
        try:
            row = read_json(line)
            if not isinstance(row, dict) or row.keys() != {"tape", "units", "terminals"}:
                raise ValueError("expected tape, units and terminals fields")
            tape = row["tape"]
            expected = _tape_result(tape, unit_wins, split_wins)
            index = int(tape, 8)
            if seen[index]:
                raise ValueError(f"duplicate tape {tape}")
            seen[index] = 1
            count += 1
            actual = row["units"], row["terminals"]
            if any(type(value) is not int for value in actual) or actual != expected:
                raise ValueError(f"tape {tape}: expected units and terminals {expected}, got {actual}")
        except ValueError as error:
            raise ValueError(f"line {line_number}: {error}") from error
    if count != TAPE_COUNT:
        missing = format(seen.index(0), f"0{TAPE_LENGTH}o")
        raise ValueError(f"missing {TAPE_COUNT - count} tapes, first missing {missing}")
    return count


def report() -> None:
    print("Default trial | extra-unit probability | mean units | mean terminals | no unit splits")
    for pop, geo in product(POPULATIONS, GEOGRAPHIES):
        units, terminals, none = summary(joint_distribution(pop, geo))
        print(f"{pop}/{geo} | {Fraction(_unit_wins(pop, geo), RANKS)} | {units} | {terminals} | {none}")
    mixed = mixed_distribution()
    print("Equal-label joint probabilities", ", ".join(f"{u}/{v}={mass}" for (u, v), mass in mixed.items()))
    print("Split sensitivity | mean units | mean terminals | no unit splits | small mountainous >/=/< large compact | shared mass")
    for wins in (0, 1, 2, 8):
        units, terminals, none = summary(mixed_distribution(wins))
        greater, equal, less, shared = terminal_comparison(wins)
        print(f"{Fraction(wins, RANKS)} | {units} | {terminals} | {none} | {greater}, {equal}, {less} | {shared}")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("report", help="print exact baseline and split sensitivity results")
    dump = commands.add_parser("counts", help="write the complete exhaustive joint count table")
    counts = commands.add_parser("check-counts", help="compare a supplied exhaustive joint count table")
    counts.add_argument("file", type=Path)
    tapes = commands.add_parser("check-tapes", help="compare all forced rank tapes for one stratum")
    tapes.add_argument("population", choices=POPULATIONS)
    tapes.add_argument("geography", choices=GEOGRAPHIES)
    tapes.add_argument("file", type=Path)
    for command in (dump, counts, tapes):
        command.add_argument("--split-wins", type=int, choices=range(RANKS + 1), default=DEFAULT_SPLIT_WINS)
    args = parser.parse_args(argv)
    try:
        if args.command == "report":
            report()
        elif args.command == "counts":
            print(json.dumps(exact_counts(args.split_wins), indent=2))
        elif args.command == "check-counts":
            count = check_counts(read_json(args.file.read_text(encoding="utf-8")), args.split_wins)
            print(f"Matched {count} exhaustive joint cells across {len(POPULATIONS) * len(GEOGRAPHIES)} named strata.")
        else:
            with args.file.open(encoding="utf-8") as stream:
                count = check_tapes(args.population, args.geography, stream, args.split_wins)
            print(f"Matched {count} forced tapes for {args.population}/{args.geography}.")
    except (OSError, ValueError) as error:
        parser.exit(1, f"step3_reference: {error}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
