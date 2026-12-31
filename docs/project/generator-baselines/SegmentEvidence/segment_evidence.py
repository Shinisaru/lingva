"""Replay descriptive exact-label inventory evidence on the pinned PHOIBLE data."""

import argparse
from collections import Counter, defaultdict
import csv
from fractions import Fraction
from hashlib import sha256
import json
from pathlib import Path
import runpy
import sys


HERE = Path(__file__).resolve().parent
SOURCES = HERE.parent / "SoundSources"
ROOT = HERE.parents[3]
SOURCE_PINS = {
    "sources-v1.json": "7494a7324a25ee300e51c84fed83e0ef66cb8af137532de6be3cbf6d523f2096",
    "verify.py": "9eb3c5330dd41fc1dde52184076ec9c6f16b6468c5d03c7bc354661731dc01a9",
}
PAIRS = (("b", "ɡ"), ("e", "o"), ("iː", "uː"))
PAIR_LABELS = {label for pair in PAIRS for label in pair}
BASIC_VOWELS = ("a", "e", "i", "o", "u")
LONG_VOWELS = tuple(label + "ː" for label in BASIC_VOWELS)
CELL_NAMES = {
    (True, True): "both",
    (True, False): "first_only",
    (False, True): "second_only",
    (False, False): "neither",
}
ROW_OUTCOMES = (
    "excluded_uncoded_inventory", "excluded_tone_in_coded_inventory",
    "excluded_marginal_consonant_or_vowel_in_coded_inventory",
    "retained_nonmarginal_consonant_or_vowel", "retained_unknown_marginality_consonant_or_vowel",
)


def load_source():
    files = {name: (SOURCES / name).read_bytes() for name in SOURCE_PINS}
    for name, expected in SOURCE_PINS.items():
        if sha256(files[name]).hexdigest() != expected:
            raise ValueError(f"SoundSources/{name}: SHA-256 mismatch")
    return json.loads(files["sources-v1.json"]), runpy.run_path(str(SOURCES / "verify.py"))


def audit_rows(rows, row_counts, target_status):
    for row in rows:
        kind, marginal, label = (row[field] for field in ("SegmentClass", "Marginal", "Phoneme"))
        if row["Glottocode"] == "NA":
            outcome = "excluded_uncoded_inventory"
        elif kind == "tone":
            outcome = "excluded_tone_in_coded_inventory"
        elif marginal == "TRUE":
            outcome = "excluded_marginal_consonant_or_vowel_in_coded_inventory"
        else:
            outcome = ("retained_unknown_marginality_consonant_or_vowel" if marginal == "NA"
                       else "retained_nonmarginal_consonant_or_vowel")
            if label in PAIR_LABELS:
                target_status[label, marginal].add(row["InventoryID"])
        row_counts[outcome] += 1
        yield row


def fraction_or_none(count, denominator):
    return str(Fraction(count) / denominator) if denominator else None


def pair_evidence(coded, sounds, first, second):
    group_sizes = Counter(coded.values())
    counts = Counter()
    masses = Counter()
    for inventory, code in coded.items():
        labels = sounds[inventory]
        cell = first in labels, second in labels
        counts[cell] += 1
        masses[cell] += Fraction(1, group_sizes[code])

    def conditional(hit, miss):
        count, total = counts[hit], counts[hit] + counts[miss]
        mass, total_mass = masses[hit], masses[hit] + masses[miss]
        return {
            "count": count,
            "denominator": total,
            "proportion": fraction_or_none(count, total),
            "equal_glottocode_count": str(mass),
            "equal_glottocode_denominator": str(total_mass),
            "equal_glottocode_proportion": fraction_or_none(mass, total_mass),
        }

    return {
        "labels": [first, second],
        "joint_cells": {
            name: {"count": counts[cell], "equal_glottocode_mass": str(masses[cell])}
            for cell, name in CELL_NAMES.items()
        },
        "conditionals": {
            "second_given_first": {
                "listed": conditional((True, True), (True, False)),
                "unlisted": conditional((False, True), (False, False)),
            },
            "first_given_second": {
                "listed": conditional((True, True), (False, True)),
                "unlisted": conditional((True, False), (False, False)),
            },
        },
    }


def vowel_premise(labels):
    missing = [label for label in BASIC_VOWELS if label not in labels]
    extra = sorted(labels.difference(BASIC_VOWELS, LONG_VOWELS))
    return missing, extra


def length_class(long_labels):
    if not long_labels:
        return "none"
    if len(long_labels) == len(LONG_VOWELS):
        return "all"
    return "partial"


def length_evidence(coded, vowels):
    observed_sets = Counter()
    exclusions = Counter()
    eligible_codes = set()
    no_retained_vowels = 0
    for inventory, code in coded.items():
        labels = vowels[inventory]
        no_retained_vowels += not labels
        missing, extra = vowel_premise(labels)
        if missing or extra:
            if missing and extra:
                exclusions["missing_base_and_extra_labels"] += 1
            elif missing:
                exclusions["missing_base_only"] += 1
            else:
                exclusions["extra_labels_only"] += 1
        else:
            observed_sets[tuple(label for label in LONG_VOWELS if label in labels)] += 1
            eligible_codes.add(code)

    classes = Counter()
    for labels, count in observed_sets.items():
        classes[length_class(labels)] += count
    return {
        "required_labels": list(BASIC_VOWELS),
        "optional_long_labels": list(LONG_VOWELS),
        "coded_inventory_denominator": len(coded),
        "coded_inventories_without_retained_vowel_labels": no_retained_vowels,
        "exclusions": {reason: exclusions[reason] for reason in (
            "missing_base_only", "extra_labels_only", "missing_base_and_extra_labels",
        )},
        "inventory_denominator": sum(observed_sets.values()),
        "eligible_distinct_glottocodes": len(eligible_codes),
        "class_counts": {name: classes[name] for name in ("none", "partial", "all")},
        "observed_long_sets": [
            {"labels": list(labels), "count": count}
            for labels, count in sorted(observed_sets.items(), key=lambda row: (len(row[0]), row[0]))
        ],
    }


def build_report(folder):
    manifest, source = load_source()
    entry = manifest["inputs"]["phoible.csv"]
    expected = manifest["expected"]["phoible"]
    row_counts = Counter()
    target_status = defaultdict(set)
    rows = audit_rows(source["records"](folder, "phoible.csv", entry["sha256"]), row_counts, target_status)
    metadata, stats, sounds, vowels, _ = source["index_phoible"](rows)
    source["require_expected"](stats, expected["inventory"], "PHOIBLE inventory")

    coded = {inventory: code for inventory, (code, _) in metadata.items() if code != "NA"}
    pairs = {f"{first}/{second}": pair_evidence(coded, sounds, first, second) for first, second in PAIRS}
    length = length_evidence(coded, vowels)
    forward = {}
    for pair, evidence in pairs.items():
        conditions = evidence["conditionals"]["second_given_first"]
        forward[pair] = {
            "first_present": [conditions["listed"]["count"], conditions["listed"]["denominator"]],
            "first_unlisted": [conditions["unlisted"]["count"], conditions["unlisted"]["denominator"]],
        }
    source["require_expected"](forward, expected["sound_controls"]["exact_label_pairs"], "exact label pairs")
    source["require_expected"](length["class_counts"], expected["sound_controls"]["five_quality_length"],
                               "five-quality length groups")

    return {
        "version": 1,
        "source": {
            "release": manifest["phoible_release"],
            "attribution": manifest["attribution"]["phoible"],
            "table_url": entry["table_url"],
            "input_sha256": entry["sha256"],
            "sound_sources_manifest_sha256": SOURCE_PINS["sources-v1.json"],
            "sound_sources_verifier_sha256": SOURCE_PINS["verify.py"],
        },
        "sample": {
            "observation_unit": "InventoryID",
            "weighting_group": "Glottocode",
            "source_rows": stats["rows"],
            "inventory_count": stats["inventories"],
            "uncoded_inventories": stats["inventories"] - len(coded),
            "coded_inventory_denominator": len(coded),
            "weighting_group_denominator": stats["distinct_glottocodes"],
            "glottocodes_with_multiple_inventories": stats["glottocodes_with_multiple_inventories"],
            "coded_inventories_without_retained_segment_labels": sum(not sounds[key] for key in coded),
            "duplicate_identical_label_rows": stats["duplicate_identical_label_rows"],
            "row_outcomes": {name: row_counts[name] for name in ROW_OUTCOMES},
            "target_label_inventory_counts_by_marginality": {
                label: {"nonmarginal": len(target_status[label, "FALSE"]),
                        "unknown": len(target_status[label, "NA"])}
                for label in sorted(PAIR_LABELS)
            },
        },
        "pairs": pairs,
        "five_quality_length": length,
    }


def exact_set(labels):
    result = set(labels)
    if len(result) != len(labels) or any(not label.strip() for label in result):
        raise ValueError("labels must be nonempty and unique")
    return result


def compare_pairs(pairs, labels):
    labels = exact_set(labels)
    comparisons = {}
    for pair, evidence in pairs.items():
        first, second = evidence["labels"]
        cell = CELL_NAMES[first in labels, second in labels]
        conditions = evidence["conditionals"]
        comparisons[pair] = {
            "joint_cell": cell,
            **evidence["joint_cells"][cell],
            "second_given_first": conditions["second_given_first"]["listed" if first in labels else "unlisted"],
            "first_given_second": conditions["first_given_second"]["listed" if second in labels else "unlisted"],
        }
    return comparisons


def compare_length(evidence, labels):
    labels = exact_set(labels)
    missing, extra = vowel_premise(labels)
    if missing or extra:
        return {"status": "unavailable", "reason": "five_quality_premise",
                "missing_base_labels": missing, "extra_vowel_labels": extra}
    long_labels = [label for label in LONG_VOWELS if label in labels]
    group = length_class(long_labels)
    count = next((row["count"] for row in evidence["observed_long_sets"] if row["labels"] == long_labels), 0)
    return {
        "status": "available",
        "inventory_denominator": evidence["inventory_denominator"],
        "long_labels": long_labels,
        "count": count,
        "length_class": group,
        "class_count": evidence["class_counts"][group],
    }


def report_bytes(report):
    return (json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def verify(folder):
    report = build_report(folder)
    if report_bytes(report) != (HERE / "segments-v1.json").read_bytes():
        raise ValueError("segments-v1.json: differs from the recomputed report")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?", default=ROOT / ".build/inventory-research")
    query = parser.add_mutually_exclusive_group()
    query.add_argument("--segments", nargs="*", metavar="LABEL", help="complete consonant and vowel labels")
    query.add_argument("--vowels", nargs="*", metavar="LABEL", help="complete vowel labels")
    args = parser.parse_args()
    try:
        report = verify(args.folder)
        if args.segments is not None:
            report = {"pairs": compare_pairs(report["pairs"], args.segments)}
        elif args.vowels is not None:
            report = {"five_quality_length": compare_length(report["five_quality_length"], args.vowels)}
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    sys.stdout.buffer.write(report_bytes(report))


if __name__ == "__main__":
    main()
