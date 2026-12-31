"""Reproduce the published descriptive WALS stress and tone comparisons."""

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
SOUND = HERE.parent / "SoundSources"
PHONOLOGY = HERE.parent / "PhonologySources"
ROOT = HERE.parents[3]
SOURCE_PINS = {
    SOUND / "sources-v1.json": "7494a7324a25ee300e51c84fed83e0ef66cb8af137532de6be3cbf6d523f2096",
    SOUND / "verify.py": "9eb3c5330dd41fc1dde52184076ec9c6f16b6468c5d03c7bc354661731dc01a9",
    PHONOLOGY / "sources-v1.json": "ad52a563cf77b51bd8fc3371fb6df07117ae4bad741975c03a719cbb0d6b53e9",
    PHONOLOGY / "verify.py": "98f0c41e4518cf922f69f046c853b28dd8338f056b3241efa3e7a4f0b6640108",
}
FEATURES = ("12A", "13A", "14A", "15A", "16A", "17A")
WALS_FILES = ("values.csv", "languages.csv", "codes.csv")
STRUCTURES = {"simple": "12A-1", "moderate": "12A-2", "complex": "12A-3"}
TONE_GROUPS = {"no-tone": ("13A-1",), "tone": ("13A-2", "13A-3")}
FIXED_POSITIONS = {
    "14A-2": ("left", 1), "14A-3": ("left", 2), "14A-4": ("left", 3),
    "14A-5": ("right", 3), "14A-6": ("right", 2), "14A-7": ("right", 1),
}


def load_sources():
    files = {path: path.read_bytes() for path in SOURCE_PINS}
    for path, digest in SOURCE_PINS.items():
        if sha256(files[path]).hexdigest() != digest:
            raise ValueError(f"{path.parent.name}/{path.name}: SHA-256 mismatch")
    return (
        json.loads(files[SOUND / "sources-v1.json"]),
        json.loads(files[PHONOLOGY / "sources-v1.json"]),
        runpy.run_path(str(SOUND / "verify.py")),
        runpy.run_path(str(PHONOLOGY / "verify.py")),
    )


def tone_rows(folder, pins, records):
    genera = {row["ID"]: row["Parent_ID"] for row in records(folder, "languages.csv", pins["languages.csv"])}
    return [(genera[row["Language_ID"]], row["Code_ID"])
            for row in records(folder, "values.csv", pins["values.csv"]) if row["Parameter_ID"] == "13A"]


def tone_genus_sensitivity(rows, codes):
    genus_sizes = Counter(genus for genus, _ in rows)
    mass = Counter()
    for genus, code in rows:
        mass[code] += Fraction(1, genus_sizes[genus])
    total = len(genus_sizes)
    return {
        "genus_field": "Parent_ID",
        "equal_genus_denominator": total,
        "observed_13A_denominator": len(rows),
        "equal_genus_masses": {code: str(mass[code]) for code in codes},
        "equal_genus_proportions": {code: str(Fraction(mass[code]) / total) if total else None for code in codes},
    }


def coverage(observed, matched):
    return {"observed": observed, "matched_denominator": matched, "missing_counterpart": observed - matched}


def join_evidence(baseline, left, right):
    left_counts = baseline["features"][left]["code_counts"]
    right_counts = baseline["features"][right]["code_counts"]
    join = baseline["pairwise_joins"][f"{left}/{right}"]
    source_cells = join["cells"]
    rows = {}
    for code, observed in left_counts.items():
        counts = {other: source_cells.get(f"{code}/{other}", 0) for other in right_counts}
        rows[code] = {"counts": counts, **coverage(observed, sum(counts.values()))}
    matched = join["matched"]
    either = matched + join["left_only"] + join["right_only"]
    return {
        "left_feature": left,
        "right_feature": right,
        "coverage": {
            "matched": matched,
            "left_only": join["left_only"],
            "right_only": join["right_only"],
            "neither_in_c01_phonology_cohort": baseline["study_cohort"]["language_ids"] - either,
            "neither_in_registry": baseline["language_registry"] - either,
        },
        "left_rows": rows,
        "right_denominators": {
            code: coverage(observed, sum(row["counts"][code] for row in rows.values()))
            for code, observed in right_counts.items()
        },
    }


def grouped_tone_and_stress(join):
    rows = join["left_rows"]
    result = {}
    for group, codes in TONE_GROUPS.items():
        matched = sum(rows[code]["matched_denominator"] for code in codes)
        fixed = sum(rows[code]["counts"][position] for code in codes for position in FIXED_POSITIONS)
        observed = sum(rows[code]["observed"] for code in codes)
        result[group] = {
            "tone_codes": list(codes),
            **coverage(observed, matched),
            "fixed": fixed,
            "nonfixed": sum(rows[code]["counts"]["14A-1"] for code in codes),
        }
    return result


def fixed_stress(stress, labels):
    counts = stress["code_counts"]
    positions = {
        code: {"label": labels[code]["label"], "edge": edge, "ordinal": ordinal, "count": counts[code]}
        for code, (edge, ordinal) in FIXED_POSITIONS.items()
    }
    return {
        "feature": "14A",
        "fixed_position_denominator": sum(row["count"] for row in positions.values()),
        "observed_placement_denominator": stress["observed"],
        "nonfixed_placement_count": counts["14A-1"],
        "positions": positions,
    }


def build_report(folder):
    sound_manifest, phon_manifest, sound, phonology = load_sources()
    pins = phonology["source_pins"](phon_manifest)
    baseline = phonology["summary_wals"](folder, pins, sound)
    expected = phon_manifest["expected"]["wals"]
    sound["require_expected"](baseline, expected, "C01 WALS phonology sample")

    features = baseline["features"]
    definitions = {}
    for row in sound["records"](folder, "codes.csv", pins["codes.csv"]):
        if row["Parameter_ID"] in FEATURES:
            definitions[row["ID"]] = {"label": row["Name"], "description": row["Description"]}
    tone = tone_genus_sensitivity(tone_rows(folder, pins, sound["records"]), features["13A"]["code_counts"])
    sound["require_expected"](tone["equal_genus_denominator"], baseline["genera_by_sensitivity_sample"]["13A"],
                               "C01 13A genera")
    tone_and_stress = join_evidence(baseline, "13A", "14A")
    grouped = grouped_tone_and_stress(tone_and_stress)
    sound["require_expected"](
        {name.replace("-", "_"): {key: group[key] for key in ("fixed", "nonfixed")}
         for name, group in grouped.items()},
        expected["tone_and_stress"],
        "C01 tone and stress comparison",
    )

    return {
        "version": 1,
        "source": {
            "sound_sources_manifest_sha256": SOURCE_PINS[SOUND / "sources-v1.json"],
            "sound_sources_verifier_sha256": SOURCE_PINS[SOUND / "verify.py"],
            "phonology_sources_manifest_sha256": SOURCE_PINS[PHONOLOGY / "sources-v1.json"],
            "phonology_sources_verifier_sha256": SOURCE_PINS[PHONOLOGY / "verify.py"],
            "wals_revision": sound_manifest["wals_revision"],
            "citation": sound_manifest["attribution"]["wals"]["citation"],
            "snapshot_url": sound_manifest["attribution"]["wals"]["snapshot_url"],
            "chapters": {feature: f"https://wals.info/chapter/{feature[:-1]}" for feature in FEATURES},
            "inputs": {name: sound_manifest["inputs"][name] for name in WALS_FILES},
        },
        "sample": {
            "join_key": "Language_ID",
            "language_registry_denominator": baseline["language_registry"],
            "c01_phonology_cohort_denominator": baseline["study_cohort"]["language_ids"],
        },
        "features": {
            feature: {
                "code_counts": features[feature]["code_counts"],
                "observed": features[feature]["observed"],
                "missing_in_c01_phonology_cohort": features[feature]["missing_in_study_cohort"],
                "missing_in_language_registry": features[feature]["missing_in_language_registry"],
            }
            for feature in FEATURES
        },
        "code_definitions": definitions,
        "joins": {
            "12A/13A": join_evidence(baseline, "12A", "13A"),
            "13A/14A": tone_and_stress,
        },
        "tone_genus_sensitivity": tone,
        "tone_group_and_stress_placement": grouped,
        "fixed_stress": fixed_stress(features["14A"], definitions),
        "interpretation_codes": {
            "explicit_no_tone": "13A-1",
            "nonfixed_stress_placement": "14A-1",
            "15A_fixed_no_weight_sensitivity": "15A-8",
            "15A_not_predictable": "15A-7",
            "16A_no_weight_or_unknown": "16A-1",
            "17A_undetermined_rhythm": "17A-4",
            "17A_explicit_no_rhythmic_stress": "17A-5",
        },
    }


def tone_given_structure(report, structure):
    if structure not in STRUCTURES:
        raise ValueError(f"unsupported WALS 12A structure {structure!r}")
    code = STRUCTURES[structure]
    row = report["joins"]["12A/13A"]["left_rows"][code]
    if not row["matched_denominator"]:
        return {"status": "unavailable", "syllable_structure": code, "reason": "no_matched_records"}
    return {
        "status": "available",
        "syllable_structure": code,
        "tone_counts": dict(row["counts"]),
        **coverage(row["observed"], row["matched_denominator"]),
    }


def stress_given_tone(report, group):
    if group not in TONE_GROUPS:
        raise ValueError(f"unsupported WALS 13A tone group {group!r}")
    row = report["tone_group_and_stress_placement"][group]
    if not row["matched_denominator"]:
        return {"status": "unavailable", "tone_group": group, "reason": "no_matched_records"}
    return {"status": "available", "tone_group": group, **row}


def report_bytes(report):
    return (json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def verify(folder):
    report = build_report(folder)
    if report_bytes(report) != (HERE / "prosody-v1.json").read_bytes():
        raise ValueError("prosody-v1.json: differs from the recomputed report")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?", default=ROOT / ".build/inventory-research")
    query = parser.add_mutually_exclusive_group()
    query.add_argument("--syllable-structure", choices=STRUCTURES, action="append", help="tone matched to a 12A group")
    query.add_argument("--tone-group", choices=TONE_GROUPS, action="append", help="stress placement within a 13A group")
    query.add_argument("--fixed-stress", action="store_true", help="positions among fixed 14A records")
    args = parser.parse_args()
    for name in ("syllable_structure", "tone_group"):
        values = getattr(args, name)
        if values and len(values) != 1:
            parser.error(f"--{name.replace('_', '-')} may be supplied only once")
    try:
        report = verify(args.folder)
        if args.syllable_structure is not None:
            report = {"tone_given_structure": tone_given_structure(report, args.syllable_structure[0])}
        elif args.tone_group is not None:
            report = {"stress_placement_given_tone": stress_given_tone(report, args.tone_group[0])}
        elif args.fixed_stress:
            report = {"fixed_stress": report["fixed_stress"]}
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    sys.stdout.buffer.write(report_bytes(report))


if __name__ == "__main__":
    main()
