"""Reproduce the Step 6.8 comparisons from the workspace root with Python 3.10+."""

import runpy
from collections import Counter
from pathlib import Path

shared = runpy.run_path(str(Path(__file__).with_name("category-selection-research.py")))
observations, read, join, compare = (shared[k] for k in ("observations", "read", "join", "compare"))
WALS = Path(".build/inventory-research")
GB = Path(".build/morphology-research")


def counts(data, *keys):
    sample = join(data, *keys)
    known = Counter("".join(row) for row in sample.values() if "?" not in row)
    print(*keys, "known", known.total(), "overlap", len(sample), dict(sorted(known.items())))
    return known


def wals():
    keys = [f"{i}A" for i in range(81, 95)] + "81B 98A 105A 116A 119A 120A 122A 123A 125A 126A 127A 128A".split()
    data = observations(WALS / "pinned-values.csv",
                        "2d672f80dbe8cf1839061af0301650bde60c326bbb486835c93ab7304b5b06cd", keys)
    families = {r["ID"]: r["Family"] for r in read(
        WALS / "pinned-languages.csv",
        "10e0742f158dadd4ef9484797ef7606a337306ee49a110a58c8e658826d3290e")}
    counts(data, "81A")
    counts(data, "81A", "81B")
    counts(data, "81A", "82A")
    counts(data, "81A", "83A")
    all_orders = join(data, *keys[:14])
    print("All 14 questions", len(all_orders), "distinct profiles", len(set(all_orders.values())))
    modifiers = join(data, "87A", "88A", "89A")
    sides = Counter("".join(row) for row in modifiers.values() if set(row) <= {"1", "2"})
    print("Modifier sides", sides.total(), dict(sorted(sides.items())))
    counts(data, "105A")
    counts(data, "116A")
    counts(data, "119A", "120A")
    counts(data, "122A", "123A")
    forms = counts(data, "125A", "126A", "127A", "128A")
    print("All four subordinate codes identical", sum(n for k, n in forms.items() if len(set(k)) == 1))
    for source, target in (("81A", "82A"), ("98A", "105A"), ("119A", "120A"),
                           ("122A", "123A"), ("126A", "127A"), ("125A", "128A")):
        print(source, target, end=" ")
        compare(join(data, source, target), families)
    # Ask about direction, conditional on a relevant construction having a dominant order.
    # Restrict both axes to the two specified alternatives in each chapter.
    for source, targets in (("83A", "85A 86A 87A 88A 89A 90A 94A"),
                            ("85A", "86A"), ("87A", "88A 89A")):
        for target in targets.split():
            sample = join(data, source, target)
            eligible = {i: (a, b) for i, (a, b) in sample.items() if a in ("1", "2") and b in ("1", "2")}
            cells = Counter(eligible.values())
            print(source, target, [cells[a, b] for a in "12" for b in "12"], end=" ")
            compare(eligible, families)
    # Compare predictive cues on exactly the same rows for each target.
    for secondary, target in (("85A", "86A"), ("87A", "88A"), ("87A", "89A")):
        sample = join(data, "83A", secondary, target)
        for index, key in enumerate(("83A", secondary)):
            eligible = {i: (row[index], row[2]) for i, row in sample.items() if set(row) <= {"1", "2"}}
            print("Matched", key, target, end=" ")
            compare(eligible, families)


def grambank():
    groups = ("131 132 133", "131 132 133 136", "134", "136", "522", "139", "260 262 263 264",
              "327 328 329 330 331", "089 090 091 092 522")
    keys = {"GB" + k for group in groups for k in group.split()}
    data = observations(GB / "gb-values.csv",
                        "b5ad64804fb092496c4447938a1a5143f502c95e0799833db97b064c13d22363", keys)
    if any(v not in ("0", "1", "?") for k in data for v in data[k].values()):
        raise ValueError("Check Grambank codes")
    for group in groups:
        rows = counts(data, *("GB" + key for key in group.split()))
        if group == "131 132 133 136":
            print("One unmarked position by fixed order code",
                  [sum(n for k, n in rows.items() if k[:3].count("1") == 1 and k[3] == x) for x in "01"])
        if group in ("131 132 133", "327 328 329 330 331"):
            print("Multiple positive answers", sum(n for k, n in rows.items() if k.count("1") > 1))
    indexing = join(data, "GB089", "GB090", "GB091", "GB092", "GB522")
    sample = {i: ("1" in row[:4], row[4]) for i, row in indexing.items() if "?" not in row}
    print("Indexing and recoverable omission", sorted(Counter(sample.values()).items()))


if __name__ == "__main__":
    wals()
    grambank()
