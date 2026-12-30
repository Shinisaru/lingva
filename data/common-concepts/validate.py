"""Check the starter list against local copies of the pinned source tables."""

import argparse
from collections import Counter
import csv
import re
from pathlib import Path
import unicodedata


DIRECTORY = Path(__file__).resolve().parent
FIELDS = ("id", "domain", "gloss", "everyday_use", "source", "entry", "concepticon_id")
# These concepts exercise the four everyday scenarios documented in README.md.
COVERAGE = {
    "people": {"683", "1801", "1304", "1216", "1217"},
    "needs-and-actions": {"948", "1401", "848", "1468", "719", "256", "168"},
    "place-and-time": {"1237", "1238", "1376", "1283", "1329", "2252"},
    "interaction": {"1309", "1828", "1275", "1897", "1268", "1269", "1240"},
}


def read_table(path, delimiter="\t"):
    with path.open(encoding="utf-8", newline="") as stream:
        reader = csv.DictReader(stream, delimiter=delimiter)
        return tuple(reader.fieldnames or ()), list(reader)


def index(path, key="ID", delimiter="\t"):
    _, rows = read_table(path, delimiter)
    return {row[key]: row for row in rows}


def normalized(text):
    return " ".join(unicodedata.normalize("NFKC", text).casefold().split())


def validate(source_dir):
    headers, rows = read_table(DIRECTORY / "concepts.tsv")
    if headers != FIELDS:
        raise ValueError(f"Unexpected columns: {headers}")

    leipzig = index(source_dir / "lj.tsv")
    ids = index(source_dir / "ids.csv", delimiter=",")
    ids_concepticon = index(source_dir / "key.tsv", "IDS_ID")
    concepticon = index(source_dir / "concepticon.tsv")
    leipzig_senses = {row["CONCEPTICON_ID"] for row in leipzig.values()}

    seen = {key: set() for key in ("id", "gloss", "source entry", "Concepticon ID")}
    senses_by_domain = {domain: set() for domain in COVERAGE}
    sources, domains = Counter(), Counter()
    for line, row in enumerate(rows, 2):
        if None in row or not all(row[key] and row[key].strip() == row[key] for key in FIELDS):
            raise ValueError(f"Line {line}: missing, extra or untrimmed field")
        identifier, domain, gloss, _, source, entry, sense = (row[key] for key in FIELDS)
        if not re.fullmatch(r"m3-[0-9]{3,}", identifier) or domain not in COVERAGE:
            raise ValueError(f"Line {line}: invalid local ID or domain")
        keys = (identifier, normalized(gloss), (source, entry), sense)
        for (kind, values), key in zip(seen.items(), keys, strict=True):
            if key in values:
                raise ValueError(f"{identifier}: duplicate {kind} {key}")
            values.add(key)
        if sense not in concepticon or concepticon[sense]["REPLACEMENT_ID"]:
            raise ValueError(f"{identifier}: unknown or retired Concepticon ID {sense}")
        if source == "lj":
            if leipzig.get(entry, {}).get("CONCEPTICON_ID") != sense:
                raise ValueError(f"{identifier}: Leipzig–Jakarta source mismatch for {entry}")
        elif source == "ids":
            if ids.get(entry, {}).get("Concepticon_ID") != sense:
                raise ValueError(f"{identifier}: IDS source mismatch for {entry}")
            if ids_concepticon.get(entry, {}).get("CONCEPTICON_ID") != sense:
                raise ValueError(f"{identifier}: IDS and Concepticon disagree for {entry}")
            if sense in leipzig_senses:
                raise ValueError(f"{identifier}: IDS selection duplicates a Leipzig–Jakarta candidate")
        else:
            raise ValueError(f"{identifier}: unknown source {source}")
        senses_by_domain[domain].add(sense)
        sources[source] += 1
        domains[domain] += 1

    for domain, required in COVERAGE.items():
        missing = required - senses_by_domain[domain]
        if missing:
            raise ValueError(f"{domain}: missing coverage anchors {', '.join(sorted(missing))}")
    print(f"Verified {len(rows)} concepts")
    print("Sources:", dict(sources))
    print("Domains:", dict(domains))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source_dir", type=Path, help="directory containing lj.tsv, ids.csv, key.tsv and concepticon.tsv")
    args = parser.parse_args()
    try:
        validate(args.source_dir)
    except (OSError, ValueError, KeyError) as error:
        parser.exit(1, f"{error}\n")
