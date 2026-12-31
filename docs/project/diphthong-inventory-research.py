"""Reproduce the diphthong size comparisons in diphthong-inventory-research.md."""

import csv
import hashlib
import statistics
import sys
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path


PHOIBLE_SHA256 = "cc19b7a15b7614f6c10d359cb62fbbf8692da46aef53feb1de09a561e336b618"
VOWELS = set("iauoeɛɔəɪɨʊɑæɯyʌøœɤɐʉɒɵɘɜʏɞɶɚ")


def load(path):
    if hashlib.sha256(path.read_bytes()).hexdigest() != PHOIBLE_SHA256:
        raise ValueError("Expected the pinned PHOIBLE 2.0 data/phoible.csv")
    codes, sources, labels = {}, {}, {}
    standalone = defaultdict(set)
    with path.open(encoding="utf-8", newline="") as stream:
        for record in csv.DictReader(stream):
            key = int(record["InventoryID"])
            code = record["Glottocode"]
            if code == "NA":
                continue
            if codes.setdefault(key, code) != code:
                raise ValueError(f"Inconsistent language code in {key}")
            sources[key] = record["Source"]
            entries = labels.setdefault(key, {})
            if record["SegmentClass"] != "vowel":
                continue
            sound = record["Phoneme"]
            letters = "".join(c for c in sound if unicodedata.category(c) == "Ll")
            if not letters or not set(letters) <= VOWELS:
                raise ValueError(f"Unrecognized vowel label {sound}")
            if len(letters) == 1 and record["Marginal"] != "TRUE":
                standalone[key].add(letters)
            if len(letters) == 2 and letters[0] != letters[1]:
                entries[sound] = (letters, record["Marginal"] == "TRUE")
    return codes, sources, labels, standalone


def counts(labels, mode):
    def form(sound, pair):
        if mode == "exact":
            return sound
        if mode == "keep quality marks":
            return sound.translate({ord(c): None for c in "ːˑ̆̃"})
        return pair

    return {key: len({form(sound, pair) for sound, (pair, marginal) in rows.items()
                      if mode == "include marginal" or not marginal})
            for key, rows in labels.items()}


def bands(sizes, small=2, medium=5, weights=None):
    if weights is None:
        weights = dict.fromkeys(sizes, 1)
    result = [0, 0, 0]
    for key, size in sizes.items():
        if size:
            result[(size > small) + (size > medium)] += weights[key]
    return result


def report(sizes):
    positive = sorted(size for size in sizes.values() if size)
    print("  total records, zero, positive, summed sizes:", len(sizes),
          len(sizes) - len(positive), len(positive), sum(positive))
    print("  quartiles, maximum:", statistics.quantiles(positive), max(positive))
    print("  small, medium, large:", bands(sizes))
    print("  histogram:", sorted(Counter(positive).items()))


def compare_sets(labels, standalone):
    movements = {key: frozenset(pair for pair, marginal in rows.values() if not marginal)
                 for key, rows in labels.items()}
    sets = Counter(group for group in movements.values() if group)
    print("Distinct sets and singletons:", len(sets), sum(n == 1 for n in sets.values()))
    medium = [group for group in movements.values() if 3 <= len(group) <= 5]
    print("Medium records and distinct sets:", len(medium), len(set(medium)))
    for example in (("ai", "au"), ("ai", "au", "oi"), ("ai", "au", "eu")):
        subset = frozenset(example)
        print(example, "containing and exact:",
              sum(n for group, n in sets.items() if subset <= group), sets[subset])
    print("Records with an unmatched endpoint:",
          sum(any(set(pair) - standalone[key] for pair in group)
              for key, group in movements.items()))


def main(path):
    codes, sources, labels, standalone = load(path)
    for mode in ("exact", "keep quality marks", "include marginal", "base pairs"):
        print(mode)
        report(counts(labels, mode))

    sizes = counts(labels, "base pairs")
    print("Alternative upper limits for small and medium")
    for low, high in [(2, 5), (2, 6), (3, 6)]:
        print(low, high, bands(sizes, low, high))

    per_code = defaultdict(list)
    for key, code in codes.items():
        per_code[code].append(sizes[key])
    positive = {code: sum(n > 0 for n in group) for code, group in per_code.items()
                if any(group)}
    print("Codes, positive codes, codes with both zero and positive:",
          len(per_code), len(positive), sum(0 in per_code[c] for c in positive))
    weights = {k: 1 / positive[codes[k]] for k, n in sizes.items() if n}
    print("Equal weight per positive code:",
          [f"{v/len(positive):.1%}" for v in bands(sizes, weights=weights)])

    for source in sorted(set(sources.values())):
        subset = {k: v for k, v in sizes.items() if sources[k] == source}
        print(source, len(subset), bands(subset))
    for k in (1140, 2157, 2184, 2252, 161, 2398, 304, 2274, 2480):
        print(k, codes[k], sizes[k], " ".join(
            sound + ("*" if marginal else "")
            for sound, (_, marginal) in labels[k].items()))

    compare_sets(labels, standalone)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
