"""Replay the reviewed inventory comparisons on the pinned C01 inputs."""

import argparse
from collections import Counter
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
RANGES = {
    "1A": ((6, 14), (15, 18), (19, 25), (26, 33), (34, None)),
    "2A": ((2, 4), (5, 6), (7, 14)),
}
CONTRASTS = {
    "4A": (("4A-2", "4A-4"), ("4A-3", "4A-4")),
    "11A": (("11A-2", "11A-3"), ("11A-2", "11A-4")),
}
EXAMPLES = {"5A-eng": ("eng", "5A-2"), "5A-tha": ("tha", "5A-4")}
REQUIRED_STOPS = ("p", "t", "k", "b", "d")


def load_sources():
    for name, expected in SOURCE_PINS.items():
        data = (SOURCES / name).read_bytes()
        if sha256(data).hexdigest() != expected:
            raise ValueError(f"SoundSources/{name}: SHA-256 mismatch")
    manifest = json.loads((SOURCES / "sources-v1.json").read_bytes())
    return manifest, runpy.run_path(str(SOURCES / "verify.py"))


def size_bands(features, labels):
    return {
        feature: {
            **features[feature],
            "bands": {
                f"{feature}-{index}": {"range": [low, high], "label": labels[f"{feature}-{index}"]}
                for index, (low, high) in enumerate(ranges, start=1)
            },
        }
        for feature, ranges in RANGES.items()
    }


def joint_size_bands(wals, bands):
    matched = wals["pairwise_joins"]["1A/2A"]["matched"]
    cohort_size = wals["study_cohort"]["language_ids"]
    registry_size = wals["input_rows"]["languages"]
    consonants = bands["1A"]["code_counts"]
    vowels = bands["2A"]["code_counts"]
    raw = wals["pairwise_joins"]["1A/2A"]["cells"]
    cells = {
        left: {right: raw.get(f"{left}/{right}", 0) for right in vowels}
        for left in consonants
    }

    def coverage(total, paired):
        return {"observed": total, "matched": paired, "missing_counterpart": total - paired}

    either = sum(consonants.values()) + sum(vowels.values()) - matched
    return {
        "join_key": "Language_ID",
        "cells": cells,
        "consonant_band_denominators": {
            code: coverage(count, sum(cells[code].values())) for code, count in consonants.items()
        },
        "vowel_band_denominators": {
            code: coverage(count, sum(row[code] for row in cells.values())) for code, count in vowels.items()
        },
        "coverage": {
            "matched": matched,
            "consonants_only": sum(consonants.values()) - matched,
            "vowels_only": sum(vowels.values()) - matched,
            "neither_in_study_cohort": cohort_size - either,
            "neither_in_registry": registry_size - either,
        },
    }


def describe_codes(sample, labels):
    return {
        code: {"label": labels[code], "count": count}
        for code, count in sample["code_counts"].items()
    }


def pattern_contrast(rows, predictor, outcome):
    genera = Counter(genus for genus, _ in rows)
    by_predictor = {}
    for given, name in ((True, "predictor_present"), (False, "predictor_absent")):
        selected = [(Fraction(1, genera[genus]), code in outcome) for genus, code in rows
                    if (code in predictor) == given]
        weighted_hits = sum((weight for weight, hit in selected if hit), Fraction(0))
        weighted_total = sum((weight for weight, _ in selected), Fraction(0))
        by_predictor[name] = {
            "count": sum(hit for _, hit in selected),
            "denominator": len(selected),
            "genus_weighted_count": str(weighted_hits),
            "genus_weighted_denominator": str(weighted_total),
            "genus_weighted_proportion": str(weighted_hits / weighted_total) if weighted_total else None,
        }
    return {
        "predictor_codes": list(predictor),
        "outcome_codes": list(outcome),
        "genera": len(genera),
        **by_predictor,
    }


def pattern_rows(folder, sound, pins):
    def records(name):
        return sound["records"](folder, name, pins[name])

    languages = sound["index_wals"](records("languages.csv"), "languages.csv")
    labels = {row["ID"]: row["Name"] for row in records("codes.csv")}
    examples = {}
    contrasts = {feature: [] for feature in CONTRASTS}
    for row in records("values.csv"):
        key, feature, language, code = (row[field] for field in ("ID", "Parameter_ID", "Language_ID", "Code_ID"))
        if feature in contrasts:
            contrasts[feature].append((languages[language]["Parent_ID"], code))
        if key in EXAMPLES:
            if (language, code) != EXAMPLES[key] or feature != "5A":
                raise ValueError(f"WALS {key}: unexpected six-stop example")
            examples[key] = {
                "language_id": language,
                "language_name": languages[language]["Name"],
                "code": code,
                "url": f"https://wals.info/valuesets/{key}",
            }
    if examples.keys() != EXAMPLES.keys():
        raise ValueError("missing WALS six-stop example")
    return labels, contrasts, examples


def build_report(folder):
    manifest, sound = load_sources()
    source = sound["verify"](folder, manifest)
    pins = {name: row["sha256"] for name, row in manifest["inputs"].items()}
    labels, contrasts, examples = pattern_rows(folder, sound, pins)
    wals = source["wals"]
    features = wals["features"]
    bands = size_bands(features, labels)
    patterns = {}
    for feature, (predictor, outcome) in CONTRASTS.items():
        sample = features[feature]
        patterns[feature] = {
            "codes": describe_codes(sample, labels),
            "explicit_absence": sample["explicit_absence"],
            "observed": sample["observed"],
            "missing_in_study_cohort": sample["missing_in_study_cohort"],
            "missing_in_language_registry": sample["missing_in_language_registry"],
            **pattern_contrast(contrasts[feature], predictor, outcome),
        }

    sample = features["5A"]
    codes = describe_codes(sample, labels)
    return {
        "version": 1,
        "sources": {
            "sound_sources_manifest_sha256": SOURCE_PINS["sources-v1.json"],
            "sound_sources_verifier_sha256": SOURCE_PINS["verify.py"],
            "wals_revision": manifest["wals_revision"],
            "phoible_release": manifest["phoible_release"],
            "attribution": manifest["attribution"],
            "input_sha256": pins,
        },
        "wals": {
            "language_registry": wals["input_rows"]["languages"],
            "sound_study_cohort": wals["study_cohort"]["language_ids"],
            "size_bands": bands,
            "joint_size_bands": joint_size_bands(wals, bands),
            "pattern_contrasts": patterns,
            "six_stops": {
                "codes": codes,
                "observed": sample["observed"],
                "missing_in_study_cohort": sample["missing_in_study_cohort"],
                "missing_in_language_registry": sample["missing_in_language_registry"],
                "g_comparison": {
                    "requires_present": list(REQUIRED_STOPS),
                    "denominator": codes["5A-2"]["count"] + codes["5A-4"]["count"],
                    "cases": {
                        "g_present": {"code": "5A-2", "count": codes["5A-2"]["count"], "example": examples["5A-eng"]},
                        "g_absent": {"code": "5A-4", "count": codes["5A-4"]["count"], "example": examples["5A-tha"]},
                    },
                    "excluded_for_p_absence": ["5A-3", "5A-5"],
                    "outside_resolved_cases": ["5A-1"],
                },
            },
        },
        "phoible": {
            "all_inventory_consonant_patterns": {
                "observation_unit": "InventoryID",
                "includes_marginal_entries": True,
                "includes_inventories_without_glottocode": True,
                "inventory_denominator": source["phoible"]["inventory"]["inventories"],
                "exact_label_counts": source["phoible"]["sound_controls"]["all_inventory_consonant_patterns"],
            },
        },
    }


def compare_g(comparison, before, after):
    def labels(values):
        result = {"g" if value == "ɡ" else value for value in values}
        if len(result) != len(values) or any(not value.strip() for value in result):
            raise ValueError("inventory labels must be nonempty and unique")
        return result

    before, after = labels(before), labels(after)
    required = comparison["requires_present"]
    missing_before = [label for label in required if label not in before]
    missing_after = [label for label in required if label not in after]
    if missing_before or missing_after:
        return {
            "status": "unavailable",
            "reason": "missing_prerequisites",
            "missing_before": missing_before,
            "missing_after": missing_after,
        }

    before_case, after_case = ("g_present" if "g" in supplied else "g_absent" for supplied in (before, after))
    if before_case == after_case:
        return {"status": "unavailable", "reason": "g_unchanged"}
    if not comparison["denominator"]:
        return {"status": "unavailable", "reason": "no_observations"}
    return {
        "status": "available",
        "before": before_case,
        "after": after_case,
        "requires_present": required,
        "denominator": comparison["denominator"],
        "cases": comparison["cases"],
    }


def report_bytes(report):
    return (json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def verify(folder):
    report = build_report(folder)
    if report_bytes(report) != (HERE / "inventory-v1.json").read_bytes():
        raise ValueError("inventory-v1.json: differs from the recomputed report")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?", default=ROOT / ".build/inventory-research")
    parser.add_argument("--before", nargs="*", metavar="LABEL", help="complete inventory label list before an edit")
    parser.add_argument("--after", nargs="*", metavar="LABEL", help="complete inventory label list after an edit")
    args = parser.parse_args()
    if (args.before is None) != (args.after is None):
        parser.error("--before and --after must be supplied together")
    try:
        report = verify(args.folder)
        if args.before is not None:
            report = compare_g(report["wals"]["six_stops"]["g_comparison"], args.before, args.after)
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    sys.stdout.buffer.write(report_bytes(report))


if __name__ == "__main__":
    main()
