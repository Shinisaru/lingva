"""Enumerate the published Step 4 contact trial on a supplied synthetic frame."""

import argparse
from collections import Counter, defaultdict
from fractions import Fraction
from itertools import chain, product
import json
from math import prod
from pathlib import Path
import sys


RATES = {"ordinary": Fraction(1, 2), "separated": Fraction(1, 4), "distant": Fraction(1, 8)}
POPULATIONS = {"small": Fraction(-1, 8), "medium": Fraction(0), "large": Fraction(1, 8)}
EXPERIMENTS = ("baseline", "population", "half", "double")
MAX_COMMUNITIES = 6
MAX_OUTCOMES = 65_536

DEMO = {
    "communities": [
        ["A", "F1", "large"], ["B", "F1", "large"], ["C", "F2", "small"],
        ["D", "F3", "small"], ["E", "F4", "medium"],
    ],
    "pairs": [
        ["A", "B", "ordinary", True], ["B", "A", "ordinary", True],
        ["B", "C", "separated", True], ["C", "B", "separated", True],
        ["C", "D", "separated", True], ["D", "C", "separated", True],
        ["A", "D", "distant", True], ["B", "D", "distant", True], ["D", "A", "distant", True],
        ["D", "B", "distant", False], ["C", "A", "ordinary", False],
    ],
}


def frame_parts(frame):
    if not isinstance(frame, dict) or set(frame) != {"communities", "pairs"}:
        raise ValueError("frame must contain communities and pairs")
    rows = frame["communities"]
    if not isinstance(rows, list) or not 1 <= len(rows) <= MAX_COMMUNITIES:
        raise ValueError(f"communities must contain 1 to {MAX_COMMUNITIES} rows")
    communities = {}
    for index, row in enumerate(rows):
        if not isinstance(row, list) or len(row) != 3 or any(
            not isinstance(value, str) or not value.strip() for value in row
        ):
            raise ValueError(f"communities[{index}]: expected [id, family, population]")
        identifier, family, population = row
        if identifier in communities:
            raise ValueError(f"communities[{index}]: duplicate community {identifier!r}")
        if population not in POPULATIONS:
            raise ValueError(f"communities[{index}]: unknown population {population!r}")
        communities[identifier] = (family, population)

    rows = frame["pairs"]
    if not isinstance(rows, list):
        raise ValueError("pairs must be a list")
    pairs = {}
    for index, row in enumerate(rows):
        if not isinstance(row, list) or len(row) != 4 or any(
            not isinstance(value, str) for value in row[:3]
        ) or type(row[3]) is not bool:
            raise ValueError(f"pairs[{index}]: expected [donor, recipient, kind, timing boolean]")
        donor, recipient, kind, timing = row
        if donor not in communities or recipient not in communities:
            raise ValueError(f"pairs[{index}]: unknown community")
        if donor == recipient:
            raise ValueError(f"pairs[{index}]: self-pair")
        if (donor, recipient) in pairs:
            raise ValueError(f"pairs[{index}]: duplicate directed pair")
        if kind not in RATES:
            raise ValueError(f"pairs[{index}]: unknown pair kind {kind!r}")
        pairs[donor, recipient] = (kind, timing)
    return dict(sorted(communities.items())), dict(sorted(pairs.items()))


def trial_rate(kind, experiment, donor_population=None, recipient_population=None):
    base = RATES[kind]
    if experiment == "half":
        return base / 2
    if experiment == "double":
        return min(Fraction(1), base * 2)
    if experiment == "population" and kind != "distant" and donor_population == recipient_population:
        return base + POPULATIONS[donor_population]
    return base


def exact_distribution(communities, pairs, experiment):
    if experiment not in EXPERIMENTS:
        raise ValueError(f"unknown experiment {experiment!r}")

    draws = []
    distant = defaultdict(list)
    for edge, (kind, timing) in pairs.items():
        if not timing:
            continue
        donor, recipient = edge
        if kind == "distant":
            distant[recipient].append(edge)
        else:
            rate = trial_rate(kind, experiment, communities[donor][1], communities[recipient][1])
            draws.append((((), 1 - rate), ((edge,), rate)))

    rate = trial_rate("distant", experiment)
    for edges in distant.values():
        options = [((edge,), rate / len(edges)) for edge in edges]
        draws.append([((), 1 - rate), *options])

    support = [tuple((edges, mass) for edges, mass in draw if mass) for draw in draws]
    if prod(map(len, support)) > MAX_OUTCOMES:
        raise ValueError(f"trial exceeds {MAX_OUTCOMES:,} possible graphs")
    distribution = {}
    for outcome in product(*support):
        edges = frozenset(chain.from_iterable(edges for edges, _ in outcome))
        distribution[edges] = prod((mass for _, mass in outcome), start=Fraction(1))
    return distribution


def summarize(communities, pairs, distribution):
    incoming = {identifier: Counter() for identifier in communities}
    isolated = Counter()
    mutual = Counter()
    cross_family = Counter()
    edge_mass = Counter()
    for graph, mass in distribution.items():
        donors = {donor for donor, _ in graph}
        counts = Counter(recipient for _, recipient in graph)
        for identifier in communities:
            incoming[identifier][counts[identifier]] += mass
            if identifier not in donors and counts[identifier] == 0:
                isolated[identifier] += mass
        mutual[sum((recipient, donor) in graph for donor, recipient in graph) // 2] += mass
        cross_family[sum(communities[donor][0] != communities[recipient][0]
                         for donor, recipient in graph)] += mass
        for edge in graph:
            edge_mass[edge] += mass

    def count_masses(counter):
        return {str(count): str(mass) for count, mass in sorted(counter.items())}

    return {
        "incoming_counts": {identifier: count_masses(counts) for identifier, counts in incoming.items()},
        "isolation": {identifier: str(isolated[identifier]) for identifier in communities},
        "mutual_tie_counts": count_masses(mutual),
        "cross_family_edge_counts": count_masses(cross_family),
        "edge_probabilities": [[*edge, str(edge_mass[edge])] for edge in pairs],
    }


def observations(stream, distribution):
    counts = Counter()
    for line_number, line in enumerate(stream, start=1):
        label = f"observations line {line_number}"
        try:
            rows = json.loads(line.decode("utf-8"))
            if not isinstance(rows, list) or any(
                not isinstance(row, list) or len(row) != 2 or any(not isinstance(value, str) for value in row)
                for row in rows
            ):
                raise ValueError("expected an array of [donor, recipient] edges")
            graph = frozenset(map(tuple, rows))
            if len(graph) != len(rows):
                raise ValueError("duplicate edge")
            if graph not in distribution:
                raise ValueError("graph has zero probability in this trial")
        except UnicodeDecodeError as error:
            raise ValueError(f"{label}: invalid UTF-8") from error
        except RecursionError as error:
            raise ValueError(f"{label}: JSON nesting exceeds the decoder limit") from error
        except ValueError as error:
            raise ValueError(f"{label}: {error}") from error
        counts[graph] += 1
    total = sum(counts.values())
    if not total:
        raise ValueError("observations file is empty")
    return total, {graph: Fraction(count, total) for graph, count in counts.items()}


def unique_members(members):
    result = {}
    for key, value in members:
        if key in result:
            raise ValueError(f"duplicate JSON member {key!r}")
        result[key] = value
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--frame", type=Path, help="synthetic frame JSON (default: built-in frame)")
    parser.add_argument("--experiment", choices=EXPERIMENTS, help="report one experiment")
    parser.add_argument("--observations", type=Path, help="compare a JSON Lines file of observed graphs")
    args = parser.parse_args()
    try:
        frame = DEMO
        if args.frame:
            try:
                frame = json.loads(args.frame.read_text(encoding="utf-8"), object_pairs_hook=unique_members)
            except RecursionError as error:
                raise ValueError("frame: JSON nesting exceeds the decoder limit") from error
        communities, pairs = frame_parts(frame)
        report = {
            "version": 1,
            "frame": {
                "communities": [[key, *row] for key, row in communities.items()],
                "pairs": [[*edge, *row] for edge, row in pairs.items()],
            },
            "experiments": {},
        }
        experiments = (args.experiment,) if args.experiment else EXPERIMENTS
        if args.observations and not args.experiment:
            experiments = ("baseline",)
        for experiment in experiments:
            distribution = exact_distribution(communities, pairs, experiment)
            entry = {"possible_graphs": len(distribution), "expected": summarize(communities, pairs, distribution)}
            if args.observations:
                with args.observations.open("rb") as stream:
                    count, empirical = observations(stream, distribution)
                entry.update(sample_size=count, observed=summarize(communities, pairs, empirical))
            report["experiments"][experiment] = entry
    except (OSError, ValueError) as error:
        print(f"Step 4 trial: {error}", file=sys.stderr)
        return 1
    print(json.dumps(report, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
