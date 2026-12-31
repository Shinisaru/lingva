"""Reproduce the two independent descriptive samples in phonotactics-research.md."""

from collections import Counter, defaultdict
import csv
from hashlib import sha256
from pathlib import Path
import sys


def rows(folder, name, digest):
    path = folder / name
    if sha256(path.read_bytes()).hexdigest() != digest:
        raise ValueError(f"{name} differs from the published snapshot")
    with path.open(encoding="utf-8", newline="") as stream:
        return list(csv.DictReader(stream))


def wals(folder):
    languages = rows(folder, "languages.csv",
                     "10e0742f158dadd4ef9484797ef7606a337306ee49a110a58c8e658826d3290e")
    values = rows(folder, "values.csv",
                  "2d672f80dbe8cf1839061af0301650bde60c326bbb486835c93ab7304b5b06cd")
    genus = {r["ID"]: r["Parent_ID"] for r in languages}
    by_language = defaultdict(dict)
    for row in values:
        key = row["Parameter_ID"]
        if key in {"1A", "12A"}:
            fields = by_language[row["Language_ID"]]
            if key in fields:
                raise ValueError(row["ID"])
            fields[key] = int(row["Value"])
    totals = Counter(v["12A"] for v in by_language.values() if "12A" in v)
    print("WALS 12A", sum(totals.values()), sorted(totals.items()))
    joint = [(genus[k], v["1A"], v["12A"]) for k, v in by_language.items() if len(v) == 2]
    sizes = Counter(g for g, _, _ in joint)
    if any(not g.startswith("genus-") for g in sizes):
        raise ValueError("Check genus membership")
    print("Matched languages and genera", len(joint), len(sizes))
    for band in range(1, 6):
        group = [(s, 1 / sizes[g]) for g, b, s in joint if b == band]
        counts = Counter(s for s, _ in group)
        adjusted = sum(w for s, w in group if s == 3) / sum(w for _, w in group)
        print(band, [counts[i] for i in (1, 2, 3)], len(group),
              f"{counts[3]/len(group):.1%}", f"{adjusted:.1%}")


def phonotacticon(folder):
    data = rows(folder, "Phonotacticon1_0.csv",
                "262d0628dfde1b6dad81c889882971fc25f98a4f34b0c0bfc8a70f5544b5013f")
    parts = ("Onset", "Nucleus", "Coda")
    unknown = [sum(r[k] == "?" for r in data) for k in parts]
    known = [r for r in data if all(r[k] and r[k] != "?" for k in parts)]
    print("Phonotacticon rows, unknown by part, all listed", len(data), unknown, len(known))
    print("Onset lists #, coda only #", sorted(Counter(
        ("#" in r["Onset"].split(), r["Coda"].split() == ["#"]) for r in known).items()))
    print("Coda exactly # n ŋ", sum(r["Coda"].split() == ["#", "n", "ŋ"] for r in known))
    # Count positive literal entries only. Brackets and class symbols stay unexpanded.
    both = [r for r in known if {"p", "l"} <= set(r["Phoneme"].split())]
    print("Explicit p and l", len(both))
    for label in ("pl", "lp"):
        print(label, [sum(label in r[k].split() for r in both) for k in ("Onset", "Coda")])


if __name__ == "__main__":
    wals(Path(sys.argv[1]))
    phonotacticon(Path(sys.argv[2]))
