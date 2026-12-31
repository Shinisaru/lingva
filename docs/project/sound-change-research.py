"""Reproduce the context and inventory sensitivity checks for Step 7.4."""

import csv
import hashlib
import io
import runpy
import zipfile
from collections import Counter, defaultdict, deque
from pathlib import Path

REVISION = "612b8bd5c856367c8d3376ffb6fcb7fd9fbe24b1"
ARCHIVE = Path(".build/sound-change/tukano.zip")


def table(name, digest):
    with zipfile.ZipFile(ARCHIVE) as archive:
        data = archive.read(f"tukano-paper-{REVISION}/D_{name}.tsv")
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f"Check the pinned {name} table")
    return csv.DictReader(io.StringIO(data.decode("utf-8-sig"), newline=""), delimiter="\t")


def distances(graph, source):
    lengths = {source: 0}
    pending = deque([source])
    while pending:
        current = pending.popleft()
        for target in graph.get(current, ()):
            if target not in lengths:
                lengths[target] = lengths[current] + 1
                pending.append(target)
    return lengths


def audit():
    changes = table("changes", "60fa55922316207687358821347f8e7bbd6f00f62a79aca6fc81bed086b2c338")
    graphs = defaultdict(lambda: defaultdict(set))
    for row in changes:
        key = (row["Number"], row["Proto"].strip(), row["Context"].strip())
        graphs[key][row["Source"].strip()].add(row["Target"].strip())
    reflexes = table("reflexes", "57475f6f6544c02aab92a7c86a88ce019584bc154ce431e5f9293028cc51b230")
    varieties = reflexes.fieldnames[3:]
    if len(set(varieties)) != 21:
        raise ValueError("Check language columns")
    cells = {}
    counts = Counter()
    for row in reflexes:
        proto = row["Proto-sound"].strip().removeprefix("*")
        context = row["Context"].strip()
        key = (row["Number"], proto, context)
        if key not in graphs or (proto, context) in cells:
            raise ValueError(key)
        paths = distances(graphs[key], proto)
        outcomes = [frozenset(x.strip() for x in row[col].split("/")) for col in varieties]
        cells[proto, context] = outcomes
        for outcome in outcomes:
            if len(outcome) > 1:
                counts["multiple"] += 1
            else:
                counts[paths.get(next(iter(outcome)), "unconnected")] += 1
    print(len(graphs), "graph keys,", len(cells), "reflex rows,", len(varieties), "columns")
    print("Steps within the corresponding graph", dict(counts))
    pairs = Counter()
    for proto, context in sorted(cells):
        if context != "#_" or (proto, "V_V") not in cells:
            continue
        initial, between = cells[proto, context], cells[proto, "V_V"]
        comparison = Counter("equal" if x == y else "overlap" if x & y else "disjoint"
                             for x, y in zip(initial, between, strict=True))
        print(proto, dict(comparison))
        pairs.update(comparison)
    print("Initial and intervocalic", pairs.total(), dict(pairs))
    for key in (("t", "#_"), ("t", "V_V"), ("k", "#_"), ("k", "V_V")):
        print(key, dict(Counter("/".join(sorted(x)) for x in cells[key])))


def inventory_check():
    # A hypothetical loss of one diphthong movement. Count only nonempty results.
    loader = runpy.run_path(str(Path(__file__).with_name("diphthong-inventory-research.py")))["load"]
    _, _, labels, _ = loader(Path(".build/inventory-research/phoible.csv"))
    groups = {k: frozenset(pair for pair, marginal in rows.values() if not marginal)
              for k, rows in labels.items()}
    observed = {v for v in groups.values() if v}
    print("Observed distinct movement sets", len(observed))
    for label, inputs in (("Per distinct set", observed), ("Per inventory", groups.values())):
        cases = [group - {lost} in observed for group in inputs if len(group) >= 2 for lost in group]
        print(label, "tests", len(cases), "present", sum(cases), "absent", cases.count(False))
    for movement in sorted(groups[2184]):
        remaining = groups[2184] - {movement}
        print("2184", movement, "removed", sorted(remaining), "observed", remaining in observed)


if __name__ == "__main__":
    audit()
    inventory_check()
