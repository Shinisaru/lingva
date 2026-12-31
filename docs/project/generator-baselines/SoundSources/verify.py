"""Verify the frozen WALS and PHOIBLE sound study inputs offline."""

import argparse
from collections import Counter, defaultdict
import csv
import hashlib
import io
import json
from pathlib import Path
import runpy
from statistics import median


HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1]
ROOT = HERE.parents[3]
FEATURES = ("1A", "2A", "4A", "5A", "10A", "11A", "12A", "19A")
ABSENCE_CODES = {"4A": "4A-1", "10A": "10A-2", "11A": "11A-1", "19A": "19A-1"}
JOINS = (("1A", "2A"), ("1A", "4A"), ("1A", "12A"), ("2A", "11A"))
PAIR_LABELS = (("b", "ɡ"), ("iː", "uː"), ("e", "o"))
DIPHTHONG_MODES = ("base pairs", "exact", "keep quality marks", "include marginal")
FILE_FIELDS = {
    "codes.csv": {"ID", "Parameter_ID", "Number"},
    "languages.csv": {"ID", "Parent_ID", "Glottocode"},
    "values.csv": {"ID", "Language_ID", "Parameter_ID", "Value", "Code_ID"},
    "phoible.csv": {"InventoryID", "Glottocode", "Source", "Phoneme", "Marginal", "SegmentClass"},
}


def records(directory, name, pin):
    with (directory / name).open("rb") as stream:
        digest = hashlib.sha256()
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
        if digest.hexdigest() != pin:
            raise ValueError(f"{name}: SHA-256 mismatch (found {digest.hexdigest()})")
        stream.seek(0)
        with io.TextIOWrapper(stream, encoding="utf-8", newline="") as text:
            reader = csv.DictReader(text, strict=True)
            fields = reader.fieldnames or []
            if not FILE_FIELDS[name] <= set(fields) or "" in fields or len(fields) != len(set(fields)):
                raise ValueError(f"{name}: missing, empty or repeated column name")
            for row in reader:
                if None in row or None in row.values():
                    raise ValueError(f"{name} line {reader.line_num}: unexpected row width")
                yield row


def compact_json(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"))


def record_digest(rows):
    digest = hashlib.sha256()
    for row in rows:
        digest.update((compact_json(row) + "\n").encode("utf-8"))
    return digest.hexdigest()


def index_wals(rows, filename):
    output = {}
    for row in rows:
        key = row["ID"]
        if not key or key in output:
            raise ValueError(f"{filename}: missing or duplicate ID {key!r}")
        output[key] = row
    return output


def summary_wals(directory, pins):
    languages = index_wals(records(directory, "languages.csv", pins["languages.csv"]), "languages.csv")
    codes = index_wals(records(directory, "codes.csv", pins["codes.csv"]), "codes.csv")
    values = index_wals(records(directory, "values.csv", pins["values.csv"]), "values.csv")
    observations = {feature: {} for feature in FEATURES}
    seen = set()
    for row in values.values():
        language, feature, code = row["Language_ID"], row["Parameter_ID"], row["Code_ID"]
        if (language, feature) in seen:
            raise ValueError(f"WALS duplicate observation for {language}/{feature}")
        seen.add((language, feature))
        if language not in languages:
            raise ValueError(f"WALS unknown language {language} at {row['ID']}")
        definition = codes.get(code, {})
        if (definition.get("Parameter_ID"), definition.get("Number")) != (feature, row["Value"]):
            raise ValueError(f"WALS code {code} disagrees with observation {row['ID']}")
        if feature in observations:
            observations[feature][language] = code

    cohort = set().union(*(sample.keys() for sample in observations.values()))
    summaries = {}
    for feature, sample in observations.items():
        counts = Counter(sample.values())
        result = {
            "observed": len(sample),
            "missing_in_study_cohort": len(cohort) - len(sample),
            "missing_in_language_registry": len(languages) - len(sample),
            "code_counts": dict(counts),
        }
        if feature in ABSENCE_CODES:
            absence = ABSENCE_CODES[feature]
            result["explicit_absence"] = {"code": absence, "count": counts[absence]}
        if feature in ("4A", "11A"):
            genera = {languages[language]["Parent_ID"] for language in sample}
            if any(not genus.startswith("genus-") for genus in genera):
                raise ValueError(f"WALS {feature}: expected a genus for each observation")
            result["genera"] = len(genera)
        summaries[feature] = result

    joins = {}
    for left, right in JOINS:
        first, second = observations[left], observations[right]
        matched = first.keys() & second.keys()
        bins = Counter(f"{first[key]}/{second[key]}" for key in matched)
        joins[f"{left}/{right}"] = {"matched": len(matched), "cells": dict(bins)}
    provenance = (
        [feature, language, code, languages[language]["Parent_ID"]]
        for feature, sample in sorted(observations.items()) for language, code in sorted(sample.items())
    )
    cohort_codes = Counter(languages[language]["Glottocode"] for language in cohort)
    without_code = cohort_codes.pop("", 0)
    return {
        "input_rows": {"languages": len(languages), "codes": len(codes), "values": len(values)},
        "study_cohort": {
            "language_ids": len(cohort), "observations": sum(map(len, observations.values())),
            "ids_without_glottocode": without_code, "distinct_glottocodes": len(cohort_codes),
        },
        "features": summaries,
        "pairwise_joins": joins,
        "observation_provenance_sha256": record_digest(provenance),
    }


def index_phoible(rows):
    metadata = {}
    label_rows = {}
    repeated = 0
    uncoded_rows = 0
    by_status = Counter()
    sounds, vowels, consonants = defaultdict(set), defaultdict(set), defaultdict(set)
    for row in rows:
        key, code, source = row["InventoryID"], row["Glottocode"], row["Source"]
        label, marginal, kind = row["Phoneme"], row["Marginal"], row["SegmentClass"]
        if not key.isascii() or not key.isdecimal() or key.startswith("0") or not code or not source or not label:
            raise ValueError(f"PHOIBLE {key!r}: missing or invalid inventory identity or label")
        if metadata.setdefault(key, (code, source)) != (code, source):
            raise ValueError(f"PHOIBLE {key}: inconsistent inventory code or source")
        if marginal not in {"TRUE", "FALSE", "NA"} or kind not in {"consonant", "vowel", "tone"}:
            raise ValueError(f"PHOIBLE {key}: unexpected marginal status or segment class")

        row_id = (key, label)
        fingerprint = hashlib.sha256(compact_json(list(row.values())).encode("utf-8")).digest()
        if row_id in label_rows:
            if label_rows[row_id] != fingerprint:
                raise ValueError(f"PHOIBLE {key}/{label}: conflicting repeated label row")
            repeated += 1
        else:
            label_rows[row_id] = fingerprint

        by_status[marginal, kind] += 1
        if code == "NA":
            uncoded_rows += 1
        if kind == "consonant":
            consonants[key].add(label)
        if marginal != "TRUE" and kind in {"consonant", "vowel"}:
            sounds[key].add(label)
        if marginal != "TRUE" and kind == "vowel":
            vowels[key].add(label)

    code_counts = Counter(code for code, _ in metadata.values() if code != "NA")
    stats = {
        "rows": sum(by_status.values()),
        "inventories": len(metadata),
        "coded_inventories": sum(code_counts.values()),
        "inventories_without_glottocode": sorted(key for key, (code, _) in metadata.items() if code == "NA"),
        "rows_without_glottocode": uncoded_rows,
        "distinct_glottocodes": len(code_counts),
        "glottocodes_with_multiple_inventories": sum(count > 1 for count in code_counts.values()),
        "duplicate_identical_label_rows": repeated,
        "rows_by_marginal_status_and_class": {f"{status}/{kind}": count for (status, kind), count in by_status.items()},
        "inventories_by_source": dict(Counter(source for _, source in metadata.values())),
        "inventory_provenance_sha256": record_digest(
            [key, *metadata[key]] for key in sorted(metadata, key=int)
        ),
    }
    return metadata, stats, sounds, vowels, consonants


def sound_controls(metadata, sounds, vowels, consonants):
    coded = [key for key, (code, _) in metadata.items() if code != "NA"]
    pairs = {}
    for first, second in PAIR_LABELS:
        samples = {
            condition: [second in sounds[key] for key in coded if (first in sounds[key]) == condition]
            for condition in (True, False)
        }
        pairs[f"{first}/{second}"] = {
            "first_present": [sum(samples[True]), len(samples[True])],
            "first_unlisted": [sum(samples[False]), len(samples[False])],
        }

    basic = set("aeiou")
    long = {label + "ː" for label in basic}
    length = Counter(len(vowels[key] & long) for key in coded if basic <= vowels[key] <= basic | long)
    patterns = ("θð", "ɬɮ", "θðɬ", "θðɬɮ")
    return {
        "exact_label_pairs": pairs,
        "five_quality_length": {"none": length[0], "partial": sum(length[i] for i in range(1, 5)), "all": length[5]},
        "all_inventory_consonant_patterns": {
            pattern: sum(set(pattern) <= consonants[key] for key in metadata) for pattern in patterns
        },
    }


def summary_diphthongs(path, metadata):
    study = runpy.run_path(str(PROJECT / "diphthong-inventory-research.py"))
    codes, sources, labels, standalone = study["load"](path)
    if {str(key): (code, sources[key]) for key, code in codes.items()} != {
        key: (code, source) for key, (code, source) in metadata.items() if code != "NA"
    }:
        raise ValueError("diphthong study inventory identities differ")
    modes = {}
    for mode in DIPHTHONG_MODES:
        sizes = study["counts"](labels, mode)
        positive = [size for size in sizes.values() if size]
        modes[mode] = {
            "positive": len(positive), "zero_matches": len(sizes) - len(positive),
            "positive_median": median(positive), "max": max(positive), "positive_bands": study["bands"](sizes),
        }

    sizes = study["counts"](labels, "base pairs")
    groups = defaultdict(set)
    for key, code in codes.items():
        groups[code].add(sizes[key] > 0)
    movements = {key: frozenset(pair for pair, marginal in rows.values() if not marginal)
                 for key, rows in labels.items()}
    distinct = Counter(group for group in movements.values() if group)
    return {
        "coded_inventories": len(codes),
        "modes": modes,
        "base_pair_histogram": dict(Counter(map(str, sizes.values()))),
        "glottocodes_with_positive_inventory": sum(True in group for group in groups.values()),
        "glottocodes_with_positive_and_zero": sum(group == {False, True} for group in groups.values()),
        "distinct_positive_sets": len(distinct),
        "positive_sets_seen_once": sum(count == 1 for count in distinct.values()),
        "distinct_medium_sets": sum(3 <= len(group) <= 5 for group in distinct),
        "inventories_with_unmatched_endpoint": sum(
            any(set(pair) - standalone[key] for pair in group) for key, group in movements.items()
        ),
    }


def inspect(directory, manifest):
    if (
        manifest["version"] != 1
        or manifest["wals_revision"] != "81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd"
        or manifest["phoible_release"] != "2.0"
    ):
        raise ValueError("unexpected source manifest version or release")
    pins = {name: pin["sha256"] for name, pin in manifest["inputs"].items()}
    if pins.keys() != FILE_FIELDS.keys():
        raise ValueError("unexpected input file identities")
    wals = summary_wals(directory, pins)
    metadata, inventory, sounds, vowels, consonants = index_phoible(records(directory, "phoible.csv", pins["phoible.csv"]))
    return {
        "wals": wals,
        "phoible": {
            "inventory": inventory,
            "sound_controls": sound_controls(metadata, sounds, vowels, consonants),
            "diphthongs": summary_diphthongs(directory / "phoible.csv", metadata),
        },
    }


def require_expected(actual, expected, path="expected"):
    if isinstance(actual, dict) and isinstance(expected, dict):
        if actual.keys() != expected.keys():
            raise ValueError(f"{path}: different keys")
        for key in sorted(actual):
            require_expected(actual[key], expected[key], f"{path}.{key}")
    elif actual != expected:
        raise ValueError(f"{path}: expected {expected!r}, found {actual!r}")


def verify(directory, manifest):
    result = inspect(directory, manifest)
    require_expected(result, manifest["expected"])
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?", default=ROOT / ".build/inventory-research",
                        help="directory with the four pinned CSV files")
    args = parser.parse_args()
    try:
        manifest = json.loads((HERE / "sources-v1.json").read_text(encoding="utf-8"))
        result = verify(args.folder, manifest)
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    print(json.dumps(result, sort_keys=True, indent=2))


if __name__ == "__main__":
    main()
