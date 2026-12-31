"""Reproduce the Step 6.5 coverage comparison from the workspace root."""

import csv
import hashlib
from collections import Counter
from pathlib import Path


def rows(path, delimiter, digest=None):
    source = Path(path)
    if digest and hashlib.sha256(source.read_bytes()).hexdigest() != digest:
        raise ValueError(f"Unexpected source revision for {source}")
    with source.open(encoding="utf-8-sig", newline="") as stream:
        yield from csv.DictReader(stream, delimiter=delimiter)


def unique_ids(records, field):
    keys = [row[field] for row in records]
    if not all(keys) or len(set(keys)) != len(keys):
        raise ValueError(f"Missing or repeated {field}")
    return set(keys)


def main():
    everyday = unique_ids(rows("data/common-concepts/concepts.tsv", "\t"), "concepticon_id")
    comparative = unique_ids(rows(
        ".build/m3-sources/lj.tsv", "\t",
        "669d45c92b9a06a3831280aed2cb7488c3d99e836144f8e49b0a4116b6513348",
    ), "CONCEPTICON_ID")
    print("Everyday, Leipzig–Jakarta, shared, everyday-only, LJ-only, union")
    print(len(everyday), len(comparative), len(everyday & comparative),
          len(everyday - comparative), len(comparative - everyday), len(everyday | comparative))
    candidates = {"1248", "674", "946", "658", "960", "2125", "628", "3626"}
    if not candidates | {"2121"} <= comparative - everyday:
        raise ValueError("Check proposed additions and the broad arm/hand prompt")

    ids = list(rows(
        ".build/m3-sources/ids.csv", ",",
        "5eee0676fbea15c7b0a25e52d321a31cc0f23cd6aab68aeb9e51c10be9b976ff",
    ))
    unique_ids(ids, "ID")
    inventory = {row["Concepticon_ID"] for row in ids}
    if "" in inventory:
        raise ValueError("Missing IDS alignment")
    pilot = everyday | candidates
    pool = everyday | comparative
    chapters = {row["ID"].split("-")[0] for row in ids}
    print("IDS rows, chapters, distinct IDs, combined reference")
    print(len(ids), len(chapters), len(inventory), len(inventory | pool))
    print("IDS exact matches for everyday, original proposal, pool")
    print(len(inventory & everyday), len(inventory & pilot), len(inventory & pool))
    animals = {r["Concepticon_ID"] for r in ids if r["ID"].startswith("3-")}
    print("Animal IDs, original proposal matches, pool matches")
    print(len(animals), len(animals & pilot), len(animals & pool))
    scenarios = {
        "sky": "1343 1313 1732 1430 1489",
        "plants and animals": "906 937 227 492 619 714 1507",
        "travel": "1443 1301 3311 1439 2118",
        "materials": "1803 1432 1917 1840",
        "body": "1394 1256 1380 1303",
        "fire and water": "646 1726 1398",
        "quantity": "1198",
    }
    missing = [key for group in scenarios.values() for key in group.split()]
    if len(set(missing)) != len(missing) or not set(missing) <= inventory - pilot:
        raise ValueError("Check scenario gaps against the original proposal")
    print("Scenario gaps against 99 and union of everyday and Leipzig–Jakarta")
    print(len(missing), len(set(missing) - pool))

    counts = {key: Counter() for key in ("129A", "39A", "112A")}
    seen = set()
    for row in rows(
        ".build/inventory-research/pinned-values.csv", ",",
        "2d672f80dbe8cf1839061af0301650bde60c326bbb486835c93ab7304b5b06cd",
    ):
        feature = row["Parameter_ID"]
        if feature not in counts:
            continue
        key = feature, row["Language_ID"]
        if key in seen or not row["Code_ID"].startswith(feature + "-"):
            raise ValueError(f"Duplicate observation or unexpected code at {key}")
        seen.add(key)
        counts[feature][row["Code_ID"]] += 1
    for feature, codes in counts.items():
        print(feature, sum(codes.values()), dict(sorted(codes.items())))


if __name__ == "__main__":
    main()
