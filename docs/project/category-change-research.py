"""Reproduce the Step 7.7 evidence checks from the workspace with Python 3.10+."""

import csv
import hashlib
import io
import re
import runpy
import zipfile
from collections import Counter, defaultdict
from pathlib import Path

REVISION = "50b8ecc53a9c2c4ba5e1c02d6d068458280601ed"


def magram():
    with zipfile.ZipFile(".build/evolution-research/magram.zip") as archive:
        def table(name, digest):
            data = archive.read(f"magram-{REVISION}/cldf/{name}.csv")
            if hashlib.sha256(data).hexdigest() != digest:
                raise ValueError(f"Check MAGRAM {name}")
            return csv.DictReader(io.StringIO(data.decode("utf-8-sig"), newline=""))

        labels = {r["ID"]: (r["Name"], r["Language_ID"]) for r in table(
            "constructions", "c7b9b7f5d81f1e93abefa77d8cc531b224f98ba6aa22b14f14b7519267607b90")}
        values = defaultdict(dict)
        for row in table("cvalues", "1b3b2bf3fbb732ddc31fa27c714219e3b84933ac83cbb6e8c0b9a35de7457361"):
            record = values[row["Construction_ID"]]
            if row["Parameter_ID"] in record:
                raise ValueError(row)
            record[row["Parameter_ID"]] = row["Value"]
    if labels.keys() != values.keys() or len(values) != 992:
        raise ValueError("Check MAGRAM construction keys")
    for source in ("DEMONSTRATIVE", "'go'", "'say'"):
        targets = {k: v["target-meaning-type"] for k, v in values.items() if v["source"] == source}
        print(source, "paths, language IDs, target types", len(targets),
              len({labels[k][1] for k in targets}), len(set(targets.values())))
        print(sorted(Counter(targets.values()).items()))
        if source == "'go'":
            print("Tense paths", [(k, labels[k]) for k, t in targets.items() if t == "TENSE"])
    for target in ("NUMBER", "ASPECT", "TENSE", "EVIDENTIAL"):
        grades = Counter(v["value-paradigmatic-variability"].split()[0] for v in values.values()
                         if v["target-meaning-type"] == target)
        if set(grades) - set("1234"):
            raise ValueError(grades)
        print(target, "obligatoriness grades 1 to 4", [grades[k] for k in "1234"])


def grambank():
    helper = runpy.run_path(str(Path(__file__).with_name("category-selection-research.py")))
    names = {r["ID"]: r["Name"] for r in helper["read"](
        Path(".build/category-selection/gb-languages.csv"),
        "25042195d5fb84806fba3877fd47ad47b4946c84e32a822adcf5bb4832a5b416")}
    groups = ("031 043 317", "170 171 172 198", "170 171 172 198 030")
    panel = "020 021 031 043 070 071 084 521".split()
    keys = {"GB" + k for k in (" ".join(groups).split() + panel)}
    data = {k: {} for k in keys}
    comments = {}
    for r in helper["read"](Path(".build/morphology-research/gb-values.csv"),
                            "b5ad64804fb092496c4447938a1a5143f502c95e0799833db97b064c13d22363"):
        k, language = r["Parameter_ID"], r["Language_ID"]
        if k not in keys:
            continue
        if language in data[k] or r["Value"] not in ("0", "1", "?"):
            raise ValueError(r)
        data[k][language] = r["Value"]
        if k == "GB031" and r["Value"] == "0":
            comments[language] = r["Comment"]
    for group in groups:
        rows = helper["join"](data, *("GB" + k for k in group.split()))
        known = Counter("".join(row) for row in rows.values() if "?" not in row)
        print(group, "complete, patterns", known.total(), len(known))
        print(sorted(known.items()))
        print("Number of positive answers", sorted(Counter(
            "".join(row).count("1") for row in rows.values() if "?" not in row).items()))
    mentions = [k for k, text in comments.items() if re.search(r"\bduals?\b", text, re.I)]
    print("GB031 zeros, comments mentioning dual(s)", len(comments), len(mentions))
    if "olde1238" not in mentions:
        raise ValueError("Review Old English note")
    print("Old English note", comments["olde1238"])
    print("Selected records", panel)
    for k in ("olde1238", "stan1293", "anci1242", "mode1248", "lati1261", "ital1282"):
        print(k, names[k], [data["GB" + x][k] for x in panel])


if __name__ == "__main__":
    magram()
    grambank()
