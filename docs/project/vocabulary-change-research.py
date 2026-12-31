"""Reproduce the Step 7.5 evidence screens from the workspace with Python 3.10+."""

import csv
import hashlib
import io
import math
import runpy
import zipfile
from collections import Counter
from pathlib import Path

HERE = Path(__file__).parent
VERSION = "783be8651466abebeff53b8a7308d807f0e0e9d9"
TABLES = {
    "concepts-mapped": "4d8f9e13ee8c03601b423988f5d2dd809318076c98baa88459e13682a9a9f792",
    "lexemes": "1693fcb036a9118f449a6dd8cd1161162042ce6ff57ca7d402b3009937166340",
}


def table(name):
    with zipfile.ZipFile(".build/vocabulary-change/data.zip") as archive:
        data = archive.read(f"datsemshift-{VERSION}/raw/{name}.tsv")
    if hashlib.sha256(data).hexdigest() != TABLES[name]:
        raise ValueError(f"Check the pinned {name} table")
    return list(csv.DictReader(io.StringIO(data.decode("utf-8-sig"), newline=""), delimiter="\t"))


def transitions():
    for name, digest in [
        ("lj.tsv", "669d45c92b9a06a3831280aed2cb7488c3d99e836144f8e49b0a4116b6513348"),
        ("ids.csv", "5eee0676fbea15c7b0a25e52d321a31cc0f23cd6aab68aeb9e51c10be9b976ff"),
    ]:
        if hashlib.sha256((Path(".build/m3-sources") / name).read_bytes()).hexdigest() != digest:
            raise ValueError(f"Check {name}")
    catalogue = runpy.run_path(str(HERE / "clics-review.py"))["catalogue"]()
    concepts = table("concepts-mapped")
    rows = table("lexemes")
    print("DatSemShift", len(rows), dict(Counter(r["Type"] for r in rows)))
    evolution = [r for r in rows if r["Type"] == "Semantic evolution" and r["Status"] == "ACCEPTED"]
    print("Accepted semantic evolution", len(evolution), dict(Counter(r["Direction"] for r in evolution)))
    pairs = []
    for row in evolution:
        first, second = row["Source_Concept"], row["Target_Concept"]
        if row["Direction"] == "→":
            pairs.append((first, second))
        elif row["Direction"] == "←":
            pairs.append((second, first))
    # NUMBER in concepts-mapped does not reliably match the raw lexeme concept IDs.
    glosses = Counter(r["GLOSS_IN_SOURCE"] for r in concepts)
    for strict in (False, True):
        matches = {r["GLOSS_IN_SOURCE"]: r["CONCEPTICON_ID"] for r in concepts
                   if glosses[r["GLOSS_IN_SOURCE"]] == 1 and r["CONCEPTICON_ID"]
                   and (not strict or r["CERTAINTY"] == "100")}
        sources = [(matches[x], matches.get(y)) for x, y in pairs if matches.get(x) in catalogue]
        inside = [(x, y) for x, y in sources if y in catalogue]
        outside = [(x, y) for x, y in sources if y and y not in catalogue]
        print("Certainty", "100" if strict else "all", "directed rows", len(pairs),
              "source in catalogue", len(sources), "target inside / outside / unresolved",
              len(inside), len(outside), len(sources) - len(inside) - len(outside))
        print("Distinct within-catalogue pairs and sources, excluding self links",
              len({(x, y) for x, y in inside if x != y}), len({x for x, y in inside if x != y}))
        for label in ("food", "meat", "head", "boss"):
            print(label, matches.get(label), matches.get(label) in catalogue)


def vocabulary_links():
    rows = runpy.run_path(str(HERE / "morphology-research.py"))["wold_rows"]
    core = {r["ID"] for r in rows("parameters") if r["Core_list"] == "yes"}
    links = {(r["Language_ID"], r["Parameter_ID"], r["Word_ID"])
             for r in rows("forms") if r["Parameter_ID"] in core}
    if not all(all(link) for link in links):
        raise ValueError("Missing WOLD link key")
    meanings = Counter((lang, meaning) for lang, meaning, word in links)
    words = Counter((lang, word) for lang, meaning, word in links)
    multiple = [n for n in meanings.values() if n > 1]
    print("WOLD core meanings, links, language-meanings, language-words", len(core), len(links),
          len(meanings), len(words))
    print("Several words", len(multiple), "several meanings", sum(n > 1 for n in words.values()))
    print("Share by meaning and by link", len(multiple) / len(meanings), sum(multiple) / len(links))


def workload():
    print("At 1,500 meanings, active lexemes and trial mean", [(n, 3 * n / 1000) for n in (1500, 3000)])
    print("Active lexemes, fixed or scaled, mean opportunities, local per 100, chance of system-wide proposal")
    for size in (500, 1000, 1500, 5000):
        for label, mean in (("fixed", 3), ("scaled", 3 * size / 1000)):
            print(size, label, mean, f"{100 * mean * .709 / size:.4f}", f"{-math.expm1(-mean * .001):.3%}")


if __name__ == "__main__":
    transitions()
    vocabulary_links()
    workload()
