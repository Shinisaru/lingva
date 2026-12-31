"""Audit PHOIBLE 2.0 allophone reporting, without inferring conditioning rules."""

from collections import Counter, defaultdict
import csv
from hashlib import sha256
from pathlib import Path
import sys


def main(path):
    if sha256(path.read_bytes()).hexdigest() != "cc19b7a15b7614f6c10d359cb62fbbf8692da46aef53feb1de09a561e336b618":
        raise ValueError("Expected the pinned PHOIBLE 2.0 data/phoible.csv")
    sources = {}
    reported, multiple = set(), set()
    by_code = defaultdict(set)
    with path.open(encoding="utf-8", newline="") as stream:
        for record in csv.DictReader(stream):
            if record["Glottocode"] == "NA" or record["Marginal"] == "TRUE":
                continue
            if record["SegmentClass"] not in {"consonant", "vowel"}:
                continue
            key = record["InventoryID"]
            if sources.setdefault(key, record["Source"]) != record["Source"]:
                raise ValueError(key)
            by_code[record["Glottocode"]].add(key)
            labels = set(record["Allophones"].split()) - {"NA"}
            if labels:
                reported.add(key)
            if len(labels) >= 2:
                multiple.add(key)

    print("Source, inventories, any label, at least one multi-label row")
    counts = Counter(sources.values())
    for source in sorted(counts):
        print(source, counts[source], sum(sources[k] == source for k in reported),
              sum(sources[k] == source for k in multiple))
    print("Total", len(sources), len(reported), len(multiple))
    repeated = [group for group in by_code.values() if len(group) > 1]
    print("Repeated codes, some records populated and others blank",
          len(repeated), sum(bool(group & reported) and bool(group - reported) for group in repeated))


if __name__ == "__main__":
    main(Path(sys.argv[1]))
