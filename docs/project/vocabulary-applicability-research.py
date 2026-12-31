"""Audit the scope of the pinned comparison data from the repository root."""
import csv
from collections import Counter, defaultdict
from pathlib import Path
from runpy import run_path

ROOT = Path(".build/m3-sources")


def field_check(catalogue):
    with (ROOT / "concepticon.tsv").open(encoding="utf-8-sig", newline="") as stream:
        concepts = {r["ID"]: r for r in csv.DictReader(stream, delimiter="\t")
                    if r["ID"] in catalogue}
    assert set(concepts) == catalogue
    fishing = {"3-650", "3-652", "3-653", "3-654", "8-960",
               "20-510", "20-520", "20-530", "20-540", "20-550", "20-560"}
    with (ROOT / "ids.csv").open(encoding="utf-8-sig", newline="") as stream:
        prompts = {r["ID"]: r["Concepticon_ID"] for r in csv.DictReader(stream)
                   if r["ID"] in fishing}
    assert set(prompts) == fishing
    fields = {concepts[i]["SEMANTICFIELD"] for i in prompts.values()}
    affected = {i for i, r in concepts.items() if r["SEMANTICFIELD"] in fields}
    modern = {i for i, r in concepts.items() if r["SEMANTICFIELD"] == "Modern world"}
    print("All fields", len({r["SEMANTICFIELD"] for r in concepts.values()}))
    print("Modern world", sorted(modern))
    print("Fishing example", len(prompts), sorted(fields), len(affected))
    assert modern == {"1296"} and len(fields) == 3 and len(affected) == 217
    assert any(concepts[i]["GLOSS"] == "CANNON OR GUN" for i in affected)


def salience_check(catalogue):
    rows = run_path("docs/project/morphology-research.py")["wold_rows"]
    prompts = {r["ID"]: r["Concepticon_ID"] for r in rows("parameters")
               if r["Core_list"] == "yes" and r["Concepticon_ID"] in catalogue}
    labels = {"present in pre-contact environment", "present only since contact", "not present"}
    counts = Counter()
    evidence = defaultdict(lambda: defaultdict(set))
    absent, words, horse = set(), set(), {}
    for row in rows("forms"):
        concept = prompts.get(row["Parameter_ID"])
        if concept is None:
            continue
        label, language = row["salience"], row["Language_ID"]
        assert row["Word_ID"] and row["Form"]
        counts[label] += 1
        if label in labels:
            evidence[concept][language].add(label)
        if label == "not present":
            absent.add((language, concept))
            words.add((language, row["Word_ID"]))
            if language == "Hup" and concept in {"615", "936", "938", "1647"}:
                horse[row["ID"]] = (concept, row["Word_ID"])
    distinct = {i for i, by_language in evidence.items()
                if all({label} in by_language.values() for label in labels)}
    print("Prompts, IDs, rows", len(prompts), len(set(prompts.values())), sum(counts.values()))
    print("Salience", sorted(counts.items()))
    print("Absent by vocabulary, ID, pair, word", len({v for v, _ in absent}),
          len({i for _, i in absent}), len(absent), len(words))
    print("Three separate witnesses", len(distinct))
    print("Hup", sorted(horse.items()))
    assert len(distinct) == 93 and "615" in distinct
    assert {i for i, _ in horse.values()} == {"615", "936", "938", "1647"}
    assert len({word for _, word in horse.values()}) == 1


if __name__ == "__main__":
    inventory = run_path("docs/project/clics-review.py")["catalogue"]()
    field_check(inventory)
    salience_check(inventory)
