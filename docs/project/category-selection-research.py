"""Reproduce the Step 6.7 catalog, WALS and Grambank checks from the workspace root."""

import csv
import hashlib
import io
import re
import statistics
from collections import Counter, defaultdict
from pathlib import Path

WALS = Path(".build/inventory-research")
GB = Path(".build/morphology-research")
GRAMMAR = Path("LingvaKit/Models/Grammar")
PLAN = Path("docs/project/category-selection.md")


def check_catalog():
    source = (GRAMMAR / "GrammaticalCatalog+BuiltInData.swift").read_text()
    groups = {}
    for block in source.split("    static var ")[2:]:
        key, *values = re.findall(r'\.init\("([a-z0-9-]+)"', block)
        if key in groups or not values or len(values) != len(set(values)):
            raise ValueError(key)
        groups[key] = values
    if len(groups) != 34 or sum(map(len, groups.values())) != 160:
        raise ValueError("Check catalogue revision or Swift formatting")
    planned = re.findall(r"^\| `([a-z-]+)` \|", PLAN.read_text(), re.M)
    if Counter(planned) != Counter(groups.keys()):
        raise ValueError("Check category coverage in the selection plan")
    print("Categories, values", len(groups), sum(map(len, groups.values())))


def read(path, digest):
    data = path.read_bytes()
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(path)
    return csv.DictReader(io.StringIO(data.decode("utf-8-sig"), newline=""))


def observations(path, digest, features):
    table = {k: {} for k in features}
    for r in read(path, digest):
        k, language = r["Parameter_ID"], r["Language_ID"]
        if k not in table:
            continue
        if language in table[k] or not r["Value"]:
            raise ValueError((k, language))
        table[k][language] = r["Value"]
    return table


def join(table, *keys):
    ids = set.intersection(*(set(table[key]) for key in keys))
    return {i: tuple(table[key][i] for key in keys) for i in sorted(ids)}


def counts(records):
    return dict(sorted(Counter(records).items()))


def compare(sample, families):
    # All records for a family stay together. Balance before conditioning.
    groups = defaultdict(list)
    for k, v in sample.items():
        if not families[k]:
            raise ValueError(k)
        groups[families[k]].append(v)
    classes = sorted({y for x, y in sample.values()})
    results = []
    for test, items in groups.items():
        tally = defaultdict(Counter)
        for family, training in groups.items():
            if family == test:
                continue
            for x, y in training:
                tally[None][y] += 1 / len(training)
                tally[x][y] += 1 / len(training)
        def error(x, y):
            row = tally.get(x, tally[None])
            total = sum(row.values())
            return sum((row[c] / total - (c == y)) ** 2 for c in classes)
        results.append((statistics.fmean(error(None, y) for x, y in items),
                        statistics.fmean(error(x, y) for x, y in items)))
    print(len(sample), len(groups), *(round(statistics.fmean(v), 6) for v in zip(*results)),
          sum(b < a for a, b in results))


def audit_wals():
    keys = "30 31 32 34 36 39 40 41 44 45 49 50 65 66 67 68 70 71 77 78 98 100 116".split()
    data = observations(WALS / "pinned-values.csv",
                        "2d672f80dbe8cf1839061af0301650bde60c326bbb486835c93ab7304b5b06cd",
                        [x + "A" for x in keys])
    families = {r["ID"]: r["Family"] for r in read(
        WALS / "pinned-languages.csv",
        "10e0742f158dadd4ef9484797ef7606a337306ee49a110a58c8e658826d3290e")}
    print("WALS all selected measures", len(join(data, *data)))
    for k in ("34A", "36A", "41A", "45A", "116A"):
        print(k, len(data[k]), counts(data[k].values()))
    for group in ("30A 31A 32A", "30A 44A", "39A 40A", "49A 50A", "77A 78A", "98A 100A"):
        sample = join(data, *group.split())
        print(group, len(sample), counts("".join(v) for v in sample.values()))
    tam = join(data, "65A", "66A", "67A", "68A")
    binary = ["".join(str(int(x != absent)) for x, absent in zip(row, "2424"))
              for row in tam.values()]
    print("Aspect, past, inflectional future, perfect", len(tam), len(set(tam.values())), counts(binary))
    for x, y in [("39A", "40A"), ("98A", "100A"), ("70A", "71A"), ("65A", "68A"),
                 ("66A", "67A"), ("77A", "78A")]:
        sample = join(data, x, y)
        if y == "68A":
            sample = {k: (a, b != "4") for k, (a, b) in sample.items()}
        if y == "78A":
            sample = {k: (a, b) for k, (a, b) in sample.items() if a != "1" and b != "1"}
        print(x, "to", y, end=" ")
        compare(sample, families)
        if y in ("40A", "100A"):
            print(x, "to", y, "with verb marking", end=" ")
            compare({k: (a, b) for k, (a, b) in sample.items() if b != "1"}, families)


def audit_grambank():
    questions = ["031 043", "070 071", "170 171", "184 185", "170 171 184 185",
                 "184 185 044", "275 276", "083 084", "322 323", "150 151 152"]
    families = {r["ID"]: r["Family_level_ID"] or r["Language_level_ID"] for r in read(
        Path(".build/category-selection/gb-languages.csv"),
        "25042195d5fb84806fba3877fd47ad47b4946c84e32a822adcf5bb4832a5b416")}
    keys = {"GB" + k for q in questions for k in q.split()}
    data = observations(GB / "gb-values.csv",
                        "b5ad64804fb092496c4447938a1a5143f502c95e0799833db97b064c13d22363", keys)
    for group in questions:
        sample = join(data, *("GB" + i for i in group.split()))
        known = ["".join(row) for row in sample.values() if "?" not in row]
        if any(set(v) - {"0", "1"} for v in known):
            raise ValueError(group)
        print(group, len(sample), len(known), counts(known))
        if len(group.split()) == 2:
            print(group, "predict second", end=" ")
            compare({k: v for k, v in sample.items() if "?" not in v}, families)


if __name__ == "__main__":
    audit_wals()
    audit_grambank()
    check_catalog()
