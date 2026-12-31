"""Reproduce the Step 7.3 evidence and trial settings. No language generator required."""

import csv
import hashlib
import io
import math
import random
import runpy
import statistics
import zipfile
from collections import Counter, defaultdict
from pathlib import Path

MAGRAM = "50b8ecc53a9c2c4ba5e1c02d6d068458280601ed"
WOLD = runpy.run_path(str(Path(__file__).with_name("morphology-research.py")))["wold_rows"]
MEAN = statistics.fmean


def grammatical_paths():
    with zipfile.ZipFile(".build/evolution-research/magram.zip") as archive:
        data = archive.read(f"magram-{MAGRAM}/cldf/cvalues.csv")
    if hashlib.sha256(data).hexdigest() != "1b3b2bf3fbb732ddc31fa27c714219e3b84933ac83cbb6e8c0b9a35de7457361":
        raise ValueError("Check MAGRAM revision")
    records = defaultdict(dict)
    for row in csv.DictReader(io.StringIO(data.decode("utf-8-sig"), newline="")):
        key = row["Parameter_ID"]
        if not key.startswith("change-"):
            continue
        path = records[row["Construction_ID"]]
        if key in path or row["Value"] not in ("0 (no)", "1 (yes)"):
            raise ValueError(row)
        path[key] = int(row["Value"][0])
    keys = set().union(*records.values())
    if len(keys) != 8 or any(set(row) != keys for row in records.values()):
        raise ValueError("Expected eight comparable change parameters")
    print("MAGRAM paths", len(records), "changed parameters", sorted(Counter(
        sum(r.values()) for r in records.values()).items()))
    for a, b in (("semantic-integrity", "phonetic-reduction"), ("bondedness", "phonetic-reduction")):
        print(a, b, sorted(Counter((r["change-" + a], r["change-" + b]) for r in records.values()).items()))


def loan_evidence():
    # One vote per language and core meaning. Collapse repeated forms of the same word.
    fields = {r["ID"]: r["Semantic_field"] for r in WOLD("parameters") if r["Core_list"] == "yes"}
    families = {r["ID"]: r["Family"] for r in WOLD("languages")}
    words = defaultdict(dict)
    effects = Counter()
    for r in WOLD("forms"):
        lid, meaning, word = r["Language_ID"], r["Parameter_ID"], r["Word_ID"]
        if meaning not in fields:
            continue
        x = words[lid, meaning]
        score = float(r["Borrowed_score"])
        if not word or not families[lid] or x.setdefault(word, score) != score:
            raise ValueError(r["ID"])
        if r["Loan"] == "true":
            effects[r["effect"] or "unrecorded"] += 1
    print("WOLD languages, core meanings, observed pairs", len(families), len(fields), len(words))
    print("Loan flagged form rows", sorted(effects.items()))
    groups = defaultdict(list)
    for (lid, meaning), values in words.items():
        groups[families[lid]].append((meaning, MEAN(values.values())))

    # Train without the test family. Each training family has equal total weight.
    results = []
    for held, tests in sorted(groups.items()):
        counts, sums = Counter(), Counter()
        for family, rows in groups.items():
            if family == held:
                continue
            weight = 1 / len(rows)
            for meaning, score in rows:
                for key in (None, fields[meaning], meaning):
                    counts[key] += weight
                    sums[key] += weight * score
        errors = []
        for meaning, score in tests:
            global_score = sums[None] / counts[None]
            field = fields[meaning]
            by_field = sums[field] / counts[field] if counts[field] else global_score
            by_meaning = sums[meaning] / counts[meaning] if counts[meaning] else by_field
            errors.append(tuple((p - score) ** 2 for p in (global_score, by_field, by_meaning)))
        results.append(tuple(map(MEAN, zip(*errors))))
    print("Held out", len(results), "mean squared errors", [round(MEAN(x), 6) for x in zip(*results)])
    print("Families improved over global", [sum(row[i] < row[0] for row in results) for i in (1, 2)])
    print("Meaning improved over field", sum(row[2] < row[1] for row in results))


def check_draws():
    # Seeded Monte Carlo cross-check of the closed-form probabilities below.
    # Per-domain means never exceed 20 here. This is a research fixture only.
    def poisson(rng, mu):
        limit, product, n = math.exp(-mu), rng.random(), 0
        while product > limit:
            product *= rng.random()
            n += 1
        return n

    branches = 50000
    for mu in (5, 15, 40, 100):
        totals = Counter()
        for domain in range(5):
            rng = random.Random(1000 * mu + domain)
            for i in range(branches):
                totals[i] += poisson(rng, mu / 5)
        scope = random.Random(mu)
        largest = [min((scope.random() for _ in range(totals[i])), default=1.0) for i in range(branches)]
        measured = [MEAN(x < p for x in largest) for p in (.01, .001)]
        print("Simulated mean and branches with a top proposal", round(MEAN(totals.values()), 3),
              [f"{x:.2%}" for x in measured])
        for p, actual in zip((.01, .001), measured):
            expected = -math.expm1(-mu * p)
            if abs(actual - expected) > 5 * math.sqrt(expected * (1 - expected) / branches):
                raise ValueError("Check count and scope draws")


def defaults():
    # A branch has a Poisson number of opportunities. Independent marking with
    # probability p gives a Poisson count with mean mu*p before eligibility.
    def at_least_one(mu, p):
        return -math.expm1(-mu * p)

    print("Mean | zero opportunities | quiet area (equal shares) | any top | either upper | any top at 0.1% | any top if mean per area")
    for mu in (1, 5, 15, 40, 100):
        print(mu, *(f"{p:.2%}" for p in (math.exp(-mu), math.exp(-mu / 5), at_least_one(mu, .01),
                                         at_least_one(mu, .06), at_least_one(mu, .001), at_least_one(mu * 5, .01))))
    print("Any top at 100, trial probabilities 1%, 0.1%, 0.01%",
          [f"{at_least_one(100, p):.2%}" for p in (.01, .001, .0001)])


if __name__ == "__main__":
    defaults()
    check_draws()
    grammatical_paths()
    loan_evidence()
