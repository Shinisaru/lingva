"""Reproduce the Step 7.6 morphology checks from the workspace with Python 3.10+."""

import csv
import hashlib
import io
import runpy
import zipfile
from collections import Counter, defaultdict
from decimal import Decimal
from pathlib import Path

REVISION = "50b8ecc53a9c2c4ba5e1c02d6d068458280601ed"


def verified(data, digest, delimiter=","):
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f"Expected {digest}")
    return csv.DictReader(io.StringIO(data.decode("utf-8-sig"), newline=""), delimiter=delimiter)


def irregularity():
    rows = verified(Path(".build/morphology-change/roots").read_bytes(),
                    "85166adbc784408293c404ed8215a821071c646345fed3b7d06cbbce8f933e6d", "\t")
    data = defaultdict(dict)
    for row in rows:
        key, period, score = row["Root"], int(row["#Decade"]), row["I_root"]
        if period in data[key] or period not in range(1, 17):
            raise ValueError(row)
        data[key][period] = None if score == "#" else Decimal(score)
    print("Root labels", len(data))
    for minimum in (16, 2):
        eligible = {x: r for x, r in data.items() if r.get(1) is not None and r.get(16) is not None
                    and sum(v is not None for v in r.values()) >= minimum}
        print("Numeric endpoints and at least", minimum, "observed periods", len(eligible))
        for threshold in (Decimal(".25"), Decimal(".50")):
            up = sorted(x for x, r in eligible.items() if r[16] - r[1] >= threshold)
            down = sorted(x for x, r in eligible.items() if r[1] - r[16] >= threshold)
            print(threshold, "up", up, "down", down)
    for x in ("light", "smell", "spell"):
        print(x, data[x][1], data[x][16])


def grammaticalization():
    with zipfile.ZipFile(".build/evolution-research/magram.zip") as archive:
        def table(name, digest):
            return verified(archive.read(f"magram-{REVISION}/cldf/{name}.csv"), digest)

        labels = {r["ID"]: (r["Name"], r["Language_ID"]) for r in table(
            "constructions", "c7b9b7f5d81f1e93abefa77d8cc531b224f98ba6aa22b14f14b7519267607b90")}
        values = defaultdict(dict)
        for r in table("cvalues", "1b3b2bf3fbb732ddc31fa27c714219e3b84933ac83cbb6e8c0b9a35de7457361"):
            record = values[r["Construction_ID"]]
            if r["Parameter_ID"] in record:
                raise ValueError(r)
            record[r["Parameter_ID"]] = r["Value"]
    if labels.keys() != values.keys() or len(values) != 992:
        raise ValueError("Check MAGRAM construction keys")
    flag = {"1 (yes)": True, "0 (no)": False}
    print("Attachment and obligatoriness changed", Counter(
        (flag[r["change-bondedness"]], flag[r["change-paradigmatic-variability"]])
        for r in values.values()))
    futures = {k: v for k, v in values.items() if labels[k][0] == "Gram: FUTURE"}
    print("FUTURE", len(futures), Counter(r["value-bondedness"] for r in futures.values()))
    for key in ("215", "637"):
        print(labels[key], key, [futures[key][p] for p in (
            "source", "value-bondedness", "value-paradigmatic-variability",
            "change-bondedness", "change-phonetic-reduction")])


def shared_forms():
    helper = runpy.run_path(str(Path(__file__).with_name("category-selection-research.py")))
    table = helper["observations"](
        Path(".build/inventory-research/pinned-values.csv"),
        "2d672f80dbe8cf1839061af0301650bde60c326bbb486835c93ab7304b5b06cd", ("28A", "29A"))
    common = helper["join"](table, "28A", "29A")
    counts = Counter(({"2": True, "3": True, "4": False}[case], {"2": True, "3": False}[verb])
                     for case, verb in common.values() if "1" not in (case, verb))
    print("Case and subject sharing", counts.total(), counts)


if __name__ == "__main__":
    irregularity()
    grammaticalization()
    shared_forms()
