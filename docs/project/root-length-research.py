"""Count root templates in pinned research inputs. Run from the workspace root."""

import csv
import hashlib
import re
from collections import Counter
from pathlib import Path


def checked_file(directory, name, digest):
    path = Path(".build/ancestral-roots", directory, name + ".txt")
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise ValueError(f"Unexpected revision of {path}")
    return path.open(encoding="utf-8-sig", newline="")


def shapes(directory, features_digest, data_digest):
    classes = {}
    with checked_file(directory, "Features", features_digest) as stream:
        for record in csv.DictReader(stream, delimiter="\t"):
            token = record[""]
            if token in classes:
                raise ValueError(f"Repeated segment {token}")
            classes[token] = {"+": "V", "-": "C", "0": "?"}[record["syllabic"]]
    positions = [Counter() for _ in range(4)]
    seen = set()
    counts = Counter()
    with checked_file(directory, "LearningData", data_digest) as stream:
        for line in stream:
            tokens = tuple(line.split())
            if not tokens or tokens in seen:
                raise ValueError(f"Empty or repeated sequence {tokens}")
            seen.add(tokens)
            pattern = "".join(classes[token] for token in tokens)
            counts[pattern] += 1
            if pattern == "CVCV":
                for counter, token in zip(positions, tokens):
                    counter[token] += 1
    excluded = sum(n for shape, n in counts.items() if "?" in shape)
    print(directory, "input", len(seen), "unclassified", excluded)
    usable = Counter({s: n for s, n in counts.items() if "?" not in s})
    for unit, measure in [("segments", len), ("syllabic positions", lambda s: s.count("V"))]:
        totals = Counter()
        for shape, n in usable.items():
            totals[measure(shape)] += n
        print(unit, dict(sorted(totals.items())))
    print("most common", usable.most_common(5))
    print("CVCV most frequent segment per slot", [c.most_common(1) for c in positions])
    return usable


def main():
    quechua = shapes(
        "quechua/roots_ipa",
        "40f6b23f22430f87cb0cca1a7b694439df06aa2cc8637973b202a94b0a3d4aea",
        "da5837c8032c798ff49bdc9d8f39fcdb1c24118539f06a53988b1b67078f6747",
    )
    shapes(
        "aymara/roots",
        "b4ddca09805ef2b7b66e57d9e2ab64da2356f6e3fc9c38df253af7a42eba54e2",
        "18bc230cef34848c9f08d61780b7cc1295c3290b54aad15ed56c1393b20d7bf4",
    )
    # Gouskova, table 6. Preserve the published residual bin for the audit.
    table = dict(CVCCV=1074, CVCV=1024, VCCV=120, CVCVCV=59, VCVCV=19,
                 CVCCVCV=18, CVCVCCV=16, CVCVCVCV=10, CVC=8, CV=6, VCVCVCV=5)
    if any(quechua[key] != n for key, n in table.items()):
        raise ValueError("Check named table counts against IPA records")
    print("table including residual", sum(table.values()) + 23, "file", sum(quechua.values()))
    selected = {s: n for s, n in quechua.items() if re.fullmatch(r"(?:CVC?){2}", s)}
    total = sum(selected.values())
    print("two syllables with CV or CVC", total)
    for shape, n in sorted(selected.items()):
        possible = 8 ** shape.count("C") * 3 ** shape.count("V")
        print(shape, n, f"{100 * n / total:.2f}%", "possible sequences", possible)


if __name__ == "__main__":
    main()
