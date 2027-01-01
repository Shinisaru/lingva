"""Reproduce the surveyed Step 6.7 category profiles and holdout frames."""

import argparse
import csv
import hashlib
import itertools
import json
import re
import runpy
import sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
BASELINES = Path("docs/project/generator-baselines")
RESULT = BASELINES / "CategoryEvidence/categories-v1.json"
GRAMMAR = BASELINES / "GrammarSources"
GRAMMAR_PINS = {
    "sources-v1.json": "9b9ec0da29fc595dd2a0c505d9e2ed32a596d2c43104f2f58b351ff4950f23fc",
    "verify.py": "4fc718f1fe57b4ec164c20207b87df791e1786414efb50c50aed753044b665b4",
}
STUDY = "category-selection"
TAM = ("65A", "66A", "67A", "68A")
TAM_ABSENCE = ("2", "4", "2", "4")
EXAMPLES = {
    "wals": {
        ("39A", "40A"): {"ain": ("5", "5"), "ana": ("5", "1")},
        ("98A", "100A"): {"coo": ("4", "2"), "lak": ("4", "3"), "ana": ("4", "1")},
        ("77A", "78A"): {"abi": ("1", "1"), "abk": ("2", "2")},
        ("66A", "67A"): {"goo": ("1", "1"), "fij": ("1", "2")},
        TAM: {"abi": ("2", "4", "2", "4"), "fre": ("1", "1", "1", "1"), "bag": ("1", "4", "2", "4")},
    },
    "grambank": {
        ("GB170", "GB171", "GB184", "GB185"): {
            "abar1238": ("1", "1", "1", "1"), "ashe1272": ("1", "1", "0", "0"),
            "abkh1244": ("0", "0", "1", "1"), "cici1237": ("1", "1", "?", "0"),
        },
        ("GB184", "GB185", "GB044"): {"abar1238": ("1", "1", "0")},
        ("GB083", "GB084"): {
            "abkh1244": ("1", "1"), "ache1245": ("1", "0"), "abad1241": ("0", "1"),
            "ahom1240": ("?", "0"), "macu1259": (None, "0"),
            "goon1238": ("0", "1"), "fiji1243": ("1", "1"),
        },
        ("GB150", "GB151", "GB152"): {"achu1248": ("1", "1", "1"), "aghe1239": ("0", "1", "0")},
    },
}
MARKING_RESTRICTIONS = {
    ("39A", "40A"): "person marking in the position surveyed for verb clusivity",
    ("98A", "100A"): "person marking in the verbal alignment survey",
}


def report_bytes(data):
    return (json.dumps(data, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def pinned(root, path, sha256):
    data = (root / path).read_bytes()
    if hashlib.sha256(data).hexdigest() != sha256:
        raise ValueError(f"{path}: SHA-256 mismatch")
    return data


def load_study(root):
    manifest = json.loads(pinned(root, GRAMMAR / "sources-v1.json", GRAMMAR_PINS["sources-v1.json"]))
    verifier = GRAMMAR / "verify.py"
    pinned(root, verifier, GRAMMAR_PINS["verify.py"])
    grammar = runpy.run_path(str(root / verifier))
    study_pin = manifest["study_scripts"][STUDY]
    pinned(root, f"docs/project/{STUDY}-research.py", study_pin)
    inputs = manifest["inputs"]
    registries = {source: grammar["language_registry"](root, pins["languages"], source)
                  for source, pins in inputs.items()}
    trace, study = grammar["run_study"](root, inputs, registries, STUDY, study_pin)
    actual = grammar["signatures"]({"selected_union": {}, "studies": {STUDY: study}})
    expected = manifest["expected"]["studies"][STUDY]
    grammar["require_expected"](actual["studies"][STUDY], expected, "category-selection source signatures")
    provenance = {
        "grammar_sources_files_sha256": GRAMMAR_PINS,
        "published_selection_script_sha256": study_pin,
        "category_selection_source_signatures": expected,
        "input_pins": inputs,
        "attribution": manifest["attribution"],
    }
    return trace, registries, grammar, provenance


def source_coverage(table, registry):
    observed = Counter(language for records in table.values() for language in records)
    known = Counter(language for records in table.values() for language, code in records.items() if code != "?")
    width = len(table)
    distribution = Counter(observed[key] for key in registry)
    return {
        "registry_ids": len(registry),
        "selected_features": width,
        "observed_cells": sum(observed.values()),
        "known_cells": sum(known.values()),
        "missing_cells": len(registry) * width - sum(observed.values()),
        "ids_by_number_of_observed_features": {str(n): distribution[n] for n in range(width + 1)},
        "ids_without_any_selected_feature": distribution[0],
        "ids_with_partial_records": sum(distribution[n] for n in range(1, width)),
        "ids_with_all_features_observed": distribution[width],
        "ids_with_all_features_known": sum(count == width for count in known.values()),
    }


def histogram(sample):
    return dict(Counter("/".join(str(int(code)) if type(code) is bool else code for code in codes)
                        for codes in sample))


def record_state(source, code):
    if code is None:
        return "missing_row"
    if source == "grambank":
        return {"?": "coded_unknown", "0": "explicit_absence", "1": "present"}[code]
    return "known_code"


def group_profile(source, features, table, registry):
    records = [table[key] for key in features]
    rows = {key: tuple(values.get(key) for values in records) for key in registry}
    masks = Counter("".join(str(int(code is not None)) for code in codes) for codes in rows.values())
    observed = {key: codes for key, codes in rows.items() if None not in codes}
    known = {key: codes for key, codes in observed.items() if "?" not in codes}
    examples = []
    for key, expected in EXAMPLES[source].get(features, {}).items():
        if rows.get(key) != expected:
            raise ValueError(f"{source} {key}: changed example codes for {'/'.join(features)}")
        examples.append({"source_language_id": key, "codes": list(expected),
                         "row_states": [record_state(source, code) for code in expected]})
    profile = {
        "features": list(features),
        "coverage": {
            "registry_ids": len(registry),
            "observed_row_masks": {"".join(mask): masks["".join(mask)]
                                   for mask in itertools.product("01", repeat=len(features))},
            "all_rows_observed": len(observed),
            "all_codes_known": len(known),
            "all_rows_observed_with_unknown": len(observed) - len(known),
        },
        "known_code_profiles": histogram(known.values()),
        "coded_unknown_profiles": histogram(codes for codes in observed.values() if "?" in codes),
        "examples": examples,
    }
    if source == "wals" and features == TAM:
        binary = Counter("".join(str(int(code != absent)) for code, absent in zip(codes, TAM_ABSENCE))
                         for codes in known.values())
        profile["binary_presence_profiles"] = {
            "absence_codes": list(TAM_ABSENCE), "raw_profile_count": len(profile["known_code_profiles"]),
            "counts": dict(binary),
        }
    return profile, known


def comparison_frame(source, features, label, known):
    if source == "grambank":
        return "all_codes_known", "exclude pairs with a coded unknown", known
    if label.endswith("with verb marking"):
        return "verb_marking", MARKING_RESTRICTIONS[features], {
            key: codes for key, codes in known.items() if codes[1] != "1"
        }
    if features == ("77A", "78A"):
        return "both_present", "exclude WALS absence code 1 on either axis", {
            key: (a, b) for key, (a, b) in known.items() if a != "1" and b != "1"
        }
    if features == ("65A", "68A"):
        return "perfect_presence", "keep 65A source codes and convert 68A code 4 to absence", {
            key: (a, b != "4") for key, (a, b) in known.items()
        }
    return "all_codes_known", "keep literal source codes", known


def published_comparison(holdout, features, known, trace, grammar, registry):
    source, label = holdout["source"], holdout["comparison"]
    frame, definition, sample = comparison_frame(source, features, label, known)
    groups = {key: grammar["family_assignment"](source, registry[key]) for key in sorted(sample)}
    signature = grammar["record_digest"](
        [source, key, *group, sample[key]] for key, group in groups.items()
    )
    if signature != holdout["sample_sha256"]:
        raise ValueError(f"{source} {label}: eligibility projection differs from released holdout")

    pattern = re.compile(re.escape(label) + r" (\d+) (\d+) ([0-9.]+) ([0-9.]+) (\d+)")
    lines = [match.groups() for line in trace.output.getvalue().splitlines() if (match := pattern.fullmatch(line))]
    if len(lines) != 1:
        raise ValueError(f"{source} {label}: ambiguous published comparison")
    observed, families, overall, conditional, improved = lines[0]
    if (int(observed), int(families)) != (holdout["eligible_rows"], holdout["families"]):
        raise ValueError(f"{source} {label}: comparison counts disagree")
    return {
        **holdout,
        "frame": frame,
        "definition": definition,
        "excluded_known_rows": len(known) - len(sample),
        "eligible_code_profiles": histogram(sample.values()),
        "published_overall_loss": overall,
        "published_conditional_loss": conditional,
        "published_families_improved": int(improved),
    }


def features_for(holdout):
    parts = holdout["comparison"].split()
    if holdout["source"] == "wals":
        return (parts[0], parts[2])
    return tuple("GB" + part for part in parts[:2])


def build_report(root):
    trace, registries, grammar, provenance = load_study(root)
    sources = {}
    for source, table in trace.tables.items():
        registry = registries[source]
        profiles = {}
        for label in trace.joins[source]:
            features = tuple(label.split())
            if len(features) > 4:
                continue
            profile, known = group_profile(source, features, table, registry)
            profile["family_comparisons"] = [
                published_comparison(frame, features, known, trace, grammar, registry)
                for frame in trace.holdouts if frame["source"] == source and features_for(frame) == features
            ]
            profiles["/".join(features)] = profile
        sources[source] = {
            "coverage": source_coverage(table, registry),
            "features": grammar["feature_summary"](table, registry),
            "profiles": profiles,
        }
    return {"version": 1, "provenance": provenance, "sources": sources}


def query(report, source, requested):
    scope = report["sources"].get(source)
    base = {"source": source, "requested_features": list(requested)}
    if scope is None:
        reason = "source_outside_scope"
    elif len(requested) != len(set(requested)):
        reason = "repeated_feature"
    elif any(key not in scope["features"] for key in requested):
        reason = "feature_outside_scope"
    else:
        matches = [p for p in scope["profiles"].values() if set(p["features"]) == set(requested)]
        if len(matches) == 1:
            return {**base, "status": "supported_profile", "profile": matches[0]}
        reason = "profile_not_reviewed"
    return {**base, "status": "unsupported_profile", "reason": reason}


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--root", type=Path, default=ROOT, help="checkout with verified grammar inputs")
    parser.add_argument("--profile", nargs="+", action="append", metavar="ITEM",
                        help="one source plus two to four literal feature codes")
    args = parser.parse_args()
    if args.profile and (len(args.profile) != 1 or not 3 <= len(args.profile[0]) <= 5):
        parser.error("--profile requires one source and two to four feature codes, once")

    try:
        report = build_report(args.root)
        data = report_bytes(report)
        if (args.root / RESULT).read_bytes() != data:
            raise ValueError(f"{RESULT}: differs from verified source replay")
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        print(f"category evidence: {error}", file=sys.stderr)
        return 1
    if args.profile:
        source, *features = args.profile[0]
        data = report_bytes(query(report, source, features))
    sys.stdout.buffer.write(data)
    return 0


if __name__ == "__main__":
    sys.exit(main())
