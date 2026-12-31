"""Reproduce the WALS comparisons in stress-tone-research.md using pinned CSVs."""

import csv
from collections import Counter, defaultdict
from hashlib import sha256
from pathlib import Path
import sys


def rows(folder, name, digest):
    path = folder / name
    if sha256(path.read_bytes()).hexdigest() != digest:
        raise ValueError(f"{name} differs from the WALS snapshot")
    with path.open(encoding="utf-8", newline="") as stream:
        yield from csv.DictReader(stream)


def main(folder):
    genera = {r["ID"]: r["Parent_ID"] for r in rows(
        folder, "languages.csv", "10e0742f158dadd4ef9484797ef7606a337306ee49a110a58c8e658826d3290e")}
    values = defaultdict(dict)
    for row in rows(folder, "values.csv",
                    "2d672f80dbe8cf1839061af0301650bde60c326bbb486835c93ab7304b5b06cd"):
        key = row["Parameter_ID"]
        if key in {"12A", "13A", "14A", "15A", "16A", "17A"}:
            lang = row["Language_ID"]
            if lang in values[key]:
                raise ValueError(row["ID"])
            values[key][lang] = int(row["Value"])
    for key in sorted(values):
        print(key, len(values[key]), sorted(Counter(values[key].values()).items()))

    tone, stress = values["13A"], values["14A"]
    sizes = Counter(genera[k] for k in tone)
    if any(not g.startswith("genus-") for g in sizes):
        raise ValueError("Check genus membership")
    shares = [sum(1 / sizes[genera[k]] for k, v in tone.items() if v == t) / len(sizes)
              for t in (1, 2, 3)]
    print("13A genera", len(sizes), [f"{s:.1%}" for s in shares])

    shape = values["12A"]
    matched = tone.keys() & shape.keys()
    print("12A x 13A", len(matched))
    for band in (1, 2, 3):
        counts = Counter(tone[k] for k in matched if shape[k] == band)
        print(band, [counts[i] for i in (1, 2, 3)], sum(counts.values()))
    overlap = stress.keys() & tone.keys()
    print("13A x 14A", len(overlap))
    for label, tonal in (("No tone", False), ("Tone", True)):
        print(label, "fixed, nonfixed",
              [sum((tone[k] > 1) == tonal and (stress[k] > 1) == fixed for k in overlap)
               for fixed in (True, False)])


if __name__ == "__main__":
    main(Path(sys.argv[1]))
