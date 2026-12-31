"""Check the planning tables and reference examples. No generator is required."""
import json
import re
from collections import Counter
from graphlib import TopologicalSorter
from pathlib import Path
from runpy import run_path

HERE = Path(__file__).resolve().parent
TASK = r"[GTCKAEFV]\d\d"


def rows(doc):
    for line in (HERE / f"{doc}.md").read_text().splitlines():
        if line.startswith("| ") and line.endswith(" |"):
            yield line[2:-2].split(" | ")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def exactly_once(actual, expected, what):
    counts = Counter(actual)
    duplicates = sorted(k for k, count in counts.items() if count > 1)
    require(not duplicates, f"Repeated {what}: {duplicates}")
    require(set(counts) == expected, f"{what} differences: {sorted(set(counts) ^ expected)}")


def dependencies():
    needs = {}
    milestones = []
    for row in rows("generator-implementation-roadmap"):
        if re.fullmatch(TASK, row[0]):
            task, parents, work, proof = row
            require(task not in needs and work and proof, f"Duplicate or incomplete {task}")
            needs[task] = set(parents.split()) - {"—"}
        elif re.match(r"[1-8] · ", row[0]):
            for group in row[1].split(", "):
                start, end = group.split("–") if "–" in group else (group, group)
                require(start[0] == end[0] and start <= end, f"Bad range {group}")
                milestones.extend(f"{start[0]}{n:02}" for n in range(int(start[1:]), int(end[1:]) + 1))
    exactly_once(milestones, set(needs), "milestone assignments")
    order = list(TopologicalSorter(needs).static_order())
    require(set(order) == set(needs), "Unlisted prerequisite")
    require({k for k in order if not needs[k]} == {"G00"}, "Unexpected starting point")
    reached = {"V01"}
    for task in reversed(order):
        if task in reached:
            reached.update(needs[task])
    require(reached == set(needs), f"Detached tasks: {sorted(set(needs) - reached)}")
    return needs


def schedule(needs):
    completed, slices, requirements, paths = set(), [], [], []
    rounds = 0
    for row in rows("generator-delivery-plan"):
        key = row[0]
        if re.fullmatch(r"\d\d", key):
            require(len(row) == 7 and int(key) == rounds, f"Malformed round {key}")
            batch = [task for task in row[1:6] if task != "—"]
            require(batch and len(batch) == len(set(batch)), f"Invalid batch {key}")
            for task in batch:
                require(task in needs and task not in completed, f"Unknown or repeated task {task}")
                missing = needs[task] - completed
                require(not missing, f"{task} in round {key} still needs {sorted(missing)}")
            if key == "01":
                require(row[1:5] == ["G01", "G02", "G03", "G04"], "First assignments changed")
            completed.update(batch)
            rounds += 1
        elif re.fullmatch(TASK, key) and len(row) == 3:
            slices.append(key)
        elif re.match(r"R\d", key) or re.match(r"[1-8]", key):
            owners = set(row[1].split())
            require(owners and owners <= set(needs), f"Invalid ownership for {key}")
            (requirements if key.startswith("R") else paths).extend(key.split())
    require(completed == set(needs), f"Unscheduled: {set(needs) - completed}")
    exactly_once(slices, {t for t in needs if not t.startswith("G")}, "later task breakdown")
    active = {r[0] for r in rows("requirements") if re.fullmatch(r"R\d+", r[0])
              and 38 <= int(r[0][1:]) <= 92 and "Withdrawn" not in r[1]}
    exactly_once(requirements, active, "active requirements")
    expected = {str(n) for n in range(1, 9)}
    for parent, count in (("6", 8), ("6.1", 10), ("7", 9), ("8", 5)):
        expected.update(f"{parent}.{n}" for n in range(1, count + 1))
    expected.remove("6.1.6")
    exactly_once(paths, expected, "operation paths")
    print(f"{len(needs)} packages, {rounds} rounds, {len(active)} requirements, {len(paths)} operations")


def evidence(needs):
    controls, categories = 0, []
    for row in rows("generator-mechanism-coverage"):
        if row[0] == "Packages":
            category_table = row[1] == "Catalog IDs"
        elif not row[0].startswith("-"):
            require(len(row) == 3 and all(row), f"Incomplete evidence row {row}")
            require(set(row[0].split()) <= set(needs), f"Unknown control owner: {row[0]}")
            if category_table:
                categories.extend(row[1].split(", "))
            controls += 1
    source = HERE.parents[1] / "Tests/LingvaKitTests/GrammaticalCatalogRevision1Data.swift"
    fixture = json.loads(source.read_text().split('"""')[1])
    exactly_once(categories, {item["key"]["id"] for item in fixture["categories"]}, "category IDs")
    trial = run_path(str(HERE / "generator-calibration.py"))["trial"]
    vectors = 0
    for row in rows("generator-first-handoff"):
        if row[0].isdigit():
            seed, breadth, variants, expected = row
            outcomes = [trial(int(seed), i, int(variant), int(breadth))
                        for i, variant in enumerate(variants.split(", "), 1)]
            require(" / ".join(outcomes) == expected, f"Seed vector changed: {row}")
            vectors += 1
    require(vectors >= 7 and trial(11) == trial(11, variant=1) == "IFF", "Check G00 fixtures")
    print(f"{controls} linguistic control rows, {len(categories)} categories, {vectors} seed vectors and variant-only case")


if __name__ == "__main__":
    graph = dependencies()
    schedule(graph)
    evidence(graph)
