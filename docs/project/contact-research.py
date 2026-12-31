"""Reproduce the Step 7.9 borrowing checks with Python 3.10+ from the workspace."""

import csv
import hashlib
import io
import re
import runpy
import zipfile
from collections import Counter, defaultdict
from statistics import fmean


def table(archive, path, digest):
    with zipfile.ZipFile(archive) as source:
        data = source.read(path)
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f"Check {path}")
    return csv.DictReader(io.StringIO(data.decode("utf-8-sig"), newline=""))


def lexical_evidence():
    wold = runpy.run_path("docs/project/morphology-research.py")["wold_rows"]
    core = {r["ID"]: r["Semantic_field"] for r in wold("parameters") if r["Core_list"] == "yes"}
    fields = defaultdict(set)
    keys = {}
    for r in wold("forms"):
        if r["Parameter_ID"] in core and r["Loan"] == "true":
            key = (r["Language_ID"], r["Word_ID"])
            if not all(key) or r["ID"] in keys:
                raise ValueError(r["ID"])
            keys[r["ID"]] = key
            fields[key].add(core[r["Parameter_ID"]])
    sources = defaultdict(set)
    direct = defaultdict(set)
    for r in table(".build/morphology-research/wold.zip", "wold-4.2/cldf/borrowings.csv",
                   "b2563112c3a2105dbc059a8d962218c5e4bf65f1d810f75e1816830e4431a046"):
        form = r["Target_Form_ID"]
        if form not in keys:
            continue
        key = keys[form]
        relation = r["Source_relation"]
        sources[key].add(relation)
        if relation == "immediate":
            direct[key].add((r["Source_certain"], r["Source_languoid_glottocode"]))
        if form == "Takia-23-31-1":
            print(form, r["ID"], relation, r["Source_languoid"])
    print("Forms, words, donor records by word", len(keys), len(fields),
          Counter(tuple(sorted(sources[k])) for k in fields))
    grouped = defaultdict(list)
    for key, domains in fields.items():
        if len(domains) != 1 or len(direct[key]) != 1:
            continue
        certain, donor = next(iter(direct[key]))
        if certain == "yes" and donor and all(domains):
            grouped[key[0]].append((next(iter(domains)), donor))
    print("Eligible words and recipients", sum(map(len, grouped.values())), len(grouped))
    return {k: v for k, v in grouped.items() if len({d for _, d in v}) >= 2}


def score(words, prior):
    """Leave one word out. Every word has one field and one immediate donor."""
    totals = Counter(donor for _, donor in words)
    by_field = defaultdict(Counter)
    for field, donor in words:
        by_field[field][donor] += 1
    errors = []
    for field, held in words:
        group = by_field[field]
        size = group.total() - 1
        error = 0.0
        for donor, count in totals.items():
            hit = int(donor == held)
            p = (count - hit) / (len(words) - 1)
            q = p if prior is None else (group[donor] - hit + prior * p) / (size + prior)
            error += (q - hit) ** 2
        errors.append(error)
    return fmean(errors)


def compare():
    records = lexical_evidence()
    print("Test words and recipients", sum(map(len, records.values())), len(records))
    base = [score(v, None) for v in records.values()]
    print("Recipient only", round(fmean(base), 6))
    for prior in (5, 10, 20):
        errors = [score(v, prior) for v in records.values()]
        print("Field, weight, error, improved", prior, round(fmean(errors), 6),
              sum(new < old - 1e-12 for new, old in zip(errors, base, strict=True)))


def sound_evidence():
    rows = list(table(".build/contact-research/segbo.zip",
                      "segbo-1.0.0/data/SegBo database - Phonemes.csv",
                      "c3008801adf2a1a6c914cb463ed64580c8b72655fe72ac1b012c1c5ab9e73f7a"))
    print("Sound rows, inventory IDs", len(rows), len({r["InventoryID"] for r in rows}))
    print("Outcomes", Counter(r["Result"] for r in rows))
    print("New phonemes", Counter(r["OnlyInLoanwords"] for r in rows if r["Result"] == "new phoneme"))
    for filtered in (False, True):
        groups = defaultdict(set)
        for r in rows:
            donor = r["SourceLanguageGlottocode"]
            if not re.fullmatch("[a-z]{4}[0-9]{4}", donor):
                continue
            if filtered and r["Result"] not in (
                "new phoneme", "phonologization of allophone", "other distributional change"
            ):
                continue
            groups[r["InventoryID"], donor].add(r["OnlyInLoanwords"])
        print("Filtered, groups, both answers", filtered, len(groups),
              sum({"yes", "no"} <= answers for answers in groups.values()))


def schedules():
    print("Eligible contacts, weight, mean uptake with diminishing, strongest and separate schedules")
    for n, weight in [(0, 1), (1, .25), (1, 1), (1, 4), (2, 1), (5, 1), (20, 1)]:
        print(n, weight, round(3 * n * weight / (1 + n * weight), 3),
              round(3 * weight / (1 + weight), 3) if n else 0, round(3 * n * weight / (1 + weight), 3))


if __name__ == "__main__":
    compare()
    sound_evidence()
    schedules()
