"""Reproduce the descriptive tables in sound-inventory-research.md from local CSVs."""

import csv
from collections import Counter, defaultdict
from hashlib import sha256
from pathlib import Path
import sys


DIGESTS = {
    "values.csv": "2d672f80dbe8cf1839061af0301650bde60c326bbb486835c93ab7304b5b06cd",
    "languages.csv": "10e0742f158dadd4ef9484797ef7606a337306ee49a110a58c8e658826d3290e",
    "phoible.csv": "cc19b7a15b7614f6c10d359cb62fbbf8692da46aef53feb1de09a561e336b618",
}


def records(directory, name):
    path = directory / name
    if sha256(path.read_bytes()).hexdigest() != DIGESTS[name]:
        raise ValueError(f"{name} differs from the research snapshot")
    with path.open(encoding="utf-8", newline="") as stream:
        yield from csv.DictReader(stream)


def compare(title, rows):
    """Report P(outcome | predictor), then P(outcome | no predictor)."""
    groups = Counter(group for group, _, _ in rows)
    print(title)
    for condition in (True, False):
        selected = [(1 / groups[group], outcome) for group, given, outcome in rows
                    if given == condition]
        hits = sum(outcome for _, outcome in selected)
        weighted = sum(w for w, hit in selected if hit) / sum(w for w, _ in selected)
        print(f"  {condition!s:5} {hits}/{len(selected)} = {hits/len(selected):.1%}"
              f"   balanced {weighted:.1%}")


def wals(directory):
    languages = {r["ID"]: r for r in records(directory, "languages.csv")}
    values = defaultdict(dict)
    for r in records(directory, "values.csv"):
        key = r["Parameter_ID"]
        if key in {"1A", "2A", "4A", "5A", "10A", "11A", "12A", "19A"}:
            row = values[r["Language_ID"]]
            if key in row:
                raise ValueError(r["ID"])
            row[key] = int(r["Value"])
    for key in ("1A", "2A", "4A", "5A", "10A", "11A", "12A", "19A"):
        counts = Counter(v[key] for v in values.values() if key in v)
        print(key, sum(counts.values()), sorted(counts.items()))
    for left, right in [("1A", "2A"), ("1A", "4A"), ("1A", "12A"), ("2A", "11A")]:
        counts = Counter((v[left], v[right]) for v in values.values()
                         if left in v and right in v)
        print(left, right, sum(counts.values()))
        for i in sorted({i for i, _ in counts}):
            print(i, [counts[i, j] for j in sorted({j for _, j in counts})])
    for key, predictor, outcome in [("4A", {2, 4}, {3, 4}), ("11A", {2, 3}, {2, 4})]:
        rows = []
        for lang, v in values.items():
            if key in v:
                group = languages[lang]["Parent_ID"]
                if not group.startswith("genus-"):
                    raise ValueError(lang)
                rows.append((group, v[key] in predictor, v[key] in outcome))
        compare(f"{key} ({len(set(r[0] for r in rows))} genera)", rows)


def phoible(directory):
    ids, inventories = {}, defaultdict(set)
    for r in records(directory, "phoible.csv"):
        key = r["InventoryID"]
        if ids.setdefault(key, r["Glottocode"]) != r["Glottocode"]:
            raise ValueError(key)
        if r["Marginal"] != "TRUE" and r["SegmentClass"] in {"vowel", "consonant"}:
            inventories[key].add(r["Phoneme"])
    print("PHOIBLE", len(ids), "inventories,", Counter(ids.values())["NA"], "uncoded")
    for first, second in [("b", "ɡ"), ("iː", "uː"), ("e", "o")]:
        rows = [(group, first in inventories[key], second in inventories[key])
                for key, group in ids.items() if group != "NA"]
        compare(f"{first} → {second} ({len(set(r[0] for r in rows))} codes)", rows)


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    wals(folder)
    phoible(folder)
