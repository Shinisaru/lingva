"""Reproduce the surveyed Step 6.8 syntax profiles and family comparisons."""

import argparse
import csv
import hashlib
import json
import re
import runpy
import sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
BASELINES = Path("docs/project/generator-baselines")
RESULT = BASELINES / "SyntaxEvidence/syntax-v1.json"
GRAMMAR = BASELINES / "GrammarSources"
GRAMMAR_PINS = {
    "sources-v1.json": "9b9ec0da29fc595dd2a0c505d9e2ed32a596d2c43104f2f58b351ff4950f23fc",
    "verify.py": "4fc718f1fe57b4ec164c20207b87df791e1786414efb50c50aed753044b665b4",
}
STUDY = "syntax"
DIRECTIONS = {"1", "2"}
MATCHED_CUE = {"86A": "85A", "88A": "87A", "89A": "87A"}
MODIFIERS = ("87A", "88A", "89A")
DEPENDENT_FORMS = ("125A", "126A", "127A", "128A")
NEUTRAL = ("GB131", "GB132", "GB133")
NEUTRAL_AND_FIXED = (*NEUTRAL, "GB136")
QUESTION_STRATEGIES = ("GB260", "GB262", "GB263", "GB264")
LINKED_CLAUSES = ("GB327", "GB328", "GB329", "GB330", "GB331")
MARKING_OMISSION = ("GB089", "GB090", "GB091", "GB092", "GB522")
EXAMPLES = {
    "wals": {
        ("83A", "85A"): {"aar": ("1", "1"), "irq": ("1", "2"), "acg": ("2", "1"), "abu": ("2", "2")},
        ("81A", "81B"): {"ajg": ("7", "1"), "ace": ("7", None)},
        ("81A", "82A"): {"aab": ("2", "1"), "bre": ("2", "2"), "ara": ("2", "3")},
        ("81A", "83A"): {"amc": ("7", "1"), "ami": ("7", "2"), "ace": ("7", "3"), "ats": ("7", None)},
        ("83A", "85A", "86A"): {"aly": ("1", "1", "2"), "tsh": ("1", "3", "1")},
        ("83A", "87A", "88A"): {"chh": ("1", "1", "2")},
        ("83A", "87A", "89A"): {"amb": ("1", "1", "2")},
        ("98A", "105A"): {"fij": ("1", "1"), "grb": ("1", "2"), "ain": ("1", "3")},
        ("119A", "120A"): {"abk": ("1", "1"), "abm": ("1", "2")},
        ("116A",): {"eng": ("4",), "ala": ("6",)},
        ("122A", "123A"): {"abk": ("4", "4"), "aeg": ("4", "3"), "bkr": ("4", "5")},
        DEPENDENT_FORMS: {"ace": ("1", "1", "1", "1"), "war": ("1", "2", "2", "1")},
    },
    "grambank": {
        NEUTRAL_AND_FIXED: {
            "anei1239": ("1", "1", "0", "1"), "abar1238": ("0", "1", "0", "1"),
            "aheu1239": ("0", "1", "0", "0"), "afad1236": ("0", "1", "0", "?"),
            "bamb1266": ("0", "1", "0", None),
        },
        MARKING_OMISSION: {
            "abun1252": ("0", "0", "0", "0", "1"), "bier1244": ("1", "0", "0", "0", "0"),
            "aeky1238": ("0", "0", "0", "0", "?"), "abau1245": ("0", "0", "0", "0", None),
        },
        QUESTION_STRATEGIES: {"bela1254": ("1", "1", "0", "0"), "belh1239": ("?", "0", "1", "0")},
        ("GB134",): {"abar1238": ("0",), "abau1245": ("1",)},
        LINKED_CLAUSES: {"abar1238": ("1", "0", "0", "0", "0"), "acha1249": ("1", "1", "0", "0", "0")},
    },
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
    script_pins = {name: manifest["study_scripts"][name] for name in (STUDY, "category-selection")}
    for name, digest in script_pins.items():
        pinned(root, f"docs/project/{name}-research.py", digest)
    inputs = manifest["inputs"]
    registries = {source: grammar["language_registry"](root, pins["languages"], source)
                  for source, pins in inputs.items()}
    trace, study = grammar["run_study"](root, inputs, registries, STUDY, script_pins[STUDY])
    actual = grammar["signatures"]({"selected_union": {}, "studies": {STUDY: study}})
    expected = manifest["expected"]["studies"][STUDY]
    grammar["require_expected"](actual["studies"][STUDY], expected, "syntax source signatures")
    provenance = {
        "grammar_sources_files_sha256": GRAMMAR_PINS,
        "published_script_sha256": script_pins,
        "syntax_source_signatures": expected,
        "input_pins": inputs,
        "attribution": manifest["attribution"],
    }
    return trace, registries, grammar, provenance


def source_coverage(table, registry):
    observed = Counter(key for records in table.values() for key in records)
    known = Counter(key for records in table.values() for key, code in records.items() if code != "?")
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
    return dict(Counter("/".join(codes) for codes in sample))


def record_state(source, feature, code):
    if code is None:
        return "missing_row"
    if source == "grambank":
        return {"?": "coded_unknown", "0": "explicit_absence", "1": "present"}[code]
    if (feature, code) in {("81A", "7"), ("82A", "3"), ("83A", "3")}:
        return "no_dominant_order"
    return "known_code"


def special_counts(source, axes, known):
    rows = list(known.values())
    if source == "wals":
        if axes == MODIFIERS:
            directions = [row for row in rows if set(row) <= DIRECTIONS]
            return {"directional_rows": len(directions), "directional_profiles": histogram(directions)}
        if axes == DEPENDENT_FORMS:
            return {"all_four_codes_identical": sum(len(set(row)) == 1 for row in rows)}
        if axes == ("83A", "85A"):
            return {"ov_prepositions": rows.count(("1", "2")), "vo_postpositions": rows.count(("2", "1"))}
        return {}
    if axes in (NEUTRAL, LINKED_CLAUSES):
        return {"multiple_positive_answers": sum(row.count("1") > 1 for row in rows)}
    if axes == NEUTRAL_AND_FIXED:
        by_fixed = Counter(row[-1] for row in rows if row[:3].count("1") == 1)
        return {"one_neutral_position_by_fixed_order_code": {key: by_fixed[key] for key in ("0", "1")}}
    if axes == QUESTION_STRATEGIES:
        return {"special_order_and_any_particle_position": sum(row[0] == "1" and "1" in row[1:] for row in rows)}
    if axes == MARKING_OMISSION:
        by_presence = Counter((str(int("1" in row[:4])), row[4]) for row in rows)
        return {"any_surveyed_marking_by_recoverable_omission":
                {f"{a}/{b}": by_presence[a, b] for a in "01" for b in "01"}}
    return {}


def group_profile(source, axes, table, registry):
    records = [table[key] for key in axes]
    rows = {key: tuple(values.get(key) for values in records) for key in registry}
    masks = Counter("".join(str(int(code is not None)) for code in codes) for codes in rows.values())
    observed = {key: codes for key, codes in rows.items() if None not in codes}
    known = {key: codes for key, codes in observed.items() if "?" not in codes}
    examples = []
    for key, expected in EXAMPLES[source].get(axes, {}).items():
        if rows.get(key) != expected:
            raise ValueError(f"{source} {key}: changed example codes for {'/'.join(axes)}")
        examples.append({"source_language_id": key, "codes": list(expected),
                         "row_states": [record_state(source, feature, code) for feature, code in zip(axes, expected)]})
    profiles = histogram(known.values())
    return {
        "features": list(axes),
        "coverage": {
            "registry_ids": len(registry),
            "observed_row_masks": dict(masks),
            "all_rows_observed": len(observed),
            "all_codes_known": len(known),
            "all_rows_observed_with_unknown": len(observed) - len(known),
        },
        "known_code_profiles": profiles,
        "distinct_known_profiles": len(profiles),
        "coded_unknown_profiles": histogram(codes for codes in observed.values() if "?" in codes),
        "published_contrasts": special_counts(source, axes, known),
        "examples": examples,
    }, known


def comparison_axes(label):
    parts = label.split()
    if parts[0] == "Matched":
        return ("83A", MATCHED_CUE[parts[2]], parts[2])
    return tuple(parts[:2])


def comparison_frame(axes, label, rows):
    parts = label.split()
    if parts[0] == "Matched":
        predictor = parts[1]
        index = axes.index(predictor)
        return "matched_direction", predictor, {
            key: (codes[index], codes[-1]) for key, codes in rows.items() if set(codes) <= DIRECTIONS
        }
    if "[" in label:
        return "direction", axes[0], {key: codes for key, codes in rows.items() if set(codes) <= DIRECTIONS}
    return "all_codes_known", axes[0], rows


def published_comparison(holdout, axes, known, trace, grammar, registry):
    source, label = holdout["source"], holdout["comparison"]
    frame, predictor, sample = comparison_frame(axes, label, known)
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
        "predictor": predictor,
        "outcome": axes[-1],
        "directional_eligibility_codes": sorted(DIRECTIONS) if frame != "all_codes_known" else None,
        "excluded_known_rows": len(known) - len(sample),
        "eligible_code_profiles": histogram(sample.values()),
        "published_overall_loss": overall,
        "published_conditional_loss": conditional,
        "published_families_improved": int(improved),
    }


def build_report(root):
    trace, registries, grammar, provenance = load_study(root)
    sources = {}
    for source, table in trace.tables.items():
        registry = registries[source]
        profiles = {}
        for label in trace.joins[source]:
            axes = tuple(label.split())
            profile, known = group_profile(source, axes, table, registry)
            profile["family_comparisons"] = [
                published_comparison(frame, axes, known, trace, grammar, registry)
                for frame in trace.holdouts if frame["source"] == source and comparison_axes(frame["comparison"]) == axes
            ]
            profiles["/".join(axes)] = profile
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
                        help="one source plus one to fourteen literal feature codes")
    args = parser.parse_args()
    if args.profile and (len(args.profile) != 1 or not 2 <= len(args.profile[0]) <= 15):
        parser.error("--profile requires one source and one to fourteen feature codes, once")

    try:
        report = build_report(args.root)
        data = report_bytes(report)
        if (args.root / RESULT).read_bytes() != data:
            raise ValueError(f"{RESULT}: differs from verified source replay")
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        print(f"syntax evidence: {error}", file=sys.stderr)
        return 1
    if args.profile:
        source, *features = args.profile[0]
        data = report_bytes(query(report, source, features))
    sys.stdout.buffer.write(data)
    return 0


if __name__ == "__main__":
    sys.exit(main())
