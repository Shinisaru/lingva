"""Reproduce the published WALS and Grambank morphology profiles offline."""

import argparse
import csv
import hashlib
import itertools
import json
import runpy
import sys
from collections import Counter, defaultdict
from fractions import Fraction
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
BASELINES = Path("docs/project/generator-baselines")
RESULT = BASELINES / "MorphologyEvidence/morphology-v1.json"
GRAMMAR = BASELINES / "GrammarSources"
GRAMMAR_PINS = {
    "sources-v1.json": "9b9ec0da29fc595dd2a0c505d9e2ed32a596d2c43104f2f58b351ff4950f23fc",
    "verify.py": "4fc718f1fe57b4ec164c20207b87df791e1786414efb50c50aed753044b665b4",
}
FEATURE_UNITS = {
    "wals": {
        "20A": "phonological fusion of selected inflectional formatives",
        "21A": "exponence of selected inflectional formatives",
        "21B": "exponence of tense-aspect-mood inflection",
        "22A": "maximum inflectional synthesis of the verb",
        "26A": "prefixing versus suffixing in selected inflection",
        "27A": "reported morphological reduplication, distinguishing full and partial",
        "33A": "primary coding of nominal plural",
        "34A": "occurrence and animacy or obligatoriness distribution of nominal plurality",
        "51A": "position of case affixes or relevant clitics",
        "69A": "primary position of surveyed verbal tense-aspect affixes",
    },
    "grambank": {
        "GB044": "productive bound marking of nominal plural under the survey restrictions",
        "GB318": "free plural element in the noun phrase",
        "GB048": "productive formation of agent nouns from verbs",
        "GB081": "verbal infixes under the survey restrictions",
        "GB158": "copying of verb roots under the survey restrictions",
        "GB079": "verbal prefixes or proclitics under the survey restrictions",
        "GB080": "verbal suffixes or enclitics under the survey restrictions",
    },
}
PAIRS = {
    "wals": (("20A", "22A"), ("26A", "27A"), ("33A", "34A"), ("33A", "69A")),
    "grambank": (("GB044", "GB318"), ("GB081", "GB158"), ("GB079", "GB080")),
}
EXAMPLES = {
    "wals": {
        ("20A", "22A"): {"may": ("1", "1"), "koa": ("1", "7")},
        ("33A", "34A"): {"nia": ("1", "1"), "aly": ("9", "4")},
        ("33A", "69A"): {"alw": ("1", "2")},
    },
    "grambank": {
        ("GB044", "GB318"): {"lugb1240": ("1", "1"), "agut1237": ("1", "1"),
                            "ainu1240": ("?", "0"), "abau1245": ("0", None)},
        ("GB081", "GB158"): {"abkh1244": ("1", "1")},
        ("GB079", "GB080"): {"abad1241": ("1", "1")},
    },
}
PLURAL_ABSENCE = ("9", "1")
SIDES = {"1": "prefix", "2": "suffix"}


def report_bytes(data):
    return (json.dumps(data, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def pinned(root, name):
    path = root / GRAMMAR / name
    data = path.read_bytes()
    if hashlib.sha256(data).hexdigest() != GRAMMAR_PINS[name]:
        raise ValueError(f"{path}: SHA-256 mismatch")
    return data


def load_grammar(root):
    manifest = json.loads(pinned(root, "sources-v1.json"))
    pinned(root, "verify.py")
    grammar = runpy.run_path(str(root / GRAMMAR / "verify.py"))
    inputs = manifest["inputs"]
    study_pin = manifest["study_scripts"]["morphology"]
    study_path = root / "docs/project/morphology-research.py"
    if hashlib.sha256(study_path.read_bytes()).hexdigest() != study_pin:
        raise ValueError(f"{study_path}: released research script SHA-256 mismatch")
    registries = {source: grammar["language_registry"](root, pins["languages"], source)
                  for source, pins in inputs.items()}
    trace, study = grammar["run_study"](root, inputs, registries, "morphology", study_pin)
    actual = grammar["signatures"]({"selected_union": {}, "studies": {"morphology": study}})
    expected = manifest["expected"]["studies"]["morphology"]
    grammar["require_expected"](actual["studies"]["morphology"], expected, "morphology source signatures")
    provenance = {
        "grammar_sources_files_sha256": GRAMMAR_PINS,
        "published_morphology_script_sha256": study_pin,
        "morphology_source_signatures": expected,
        "input_pins": inputs,
        "attribution": manifest["attribution"],
    }
    return trace.tables, registries, provenance


def source_coverage(table, registry):
    row_counts = Counter(language for records in table.values() for language in records)
    known_counts = Counter(language for records in table.values() for language, code in records.items()
                           if code != "?")
    width = len(table)
    distribution = Counter(row_counts[language] for language in registry)
    return {
        "registry_ids": len(registry),
        "selected_features": width,
        "observed_cells": sum(row_counts.values()),
        "missing_cells": len(registry) * width - sum(row_counts.values()),
        "known_cells": sum(known_counts.values()),
        "ids_by_number_of_observed_features": {str(n): distribution[n] for n in range(width + 1)},
        "ids_without_any_selected_feature": distribution[0],
        "ids_with_partial_records": sum(distribution[n] for n in range(1, width)),
        "ids_with_all_features_observed": distribution[width],
        "ids_with_all_features_known": sum(count == width for count in known_counts.values()),
    }


def feature_profiles(source, table, registry):
    features = {}
    for feature, definition in FEATURE_UNITS[source].items():
        counts = Counter(table[feature].values())
        observed = sum(counts.values())
        profile = {
            "unit": definition,
            "observed": observed,
            "known": observed - counts["?"],
            "coded_unknown": counts["?"],
            "missing_from_registry": len(registry) - observed,
            "literal_code_counts": dict(counts),
        }
        if source == "grambank":
            profile.update(explicit_absence=counts["0"], present=counts["1"])
        features[feature] = profile
    return features


def pair_profile(first, second, registry):
    both = first.keys() & second.keys()
    raw = Counter((first[key], second[key]) for key in both)
    known_axes = [sorted(set(values.values()) - {"?"}) for values in (first, second)]
    codes = {"/".join(pair): raw[pair] for pair in itertools.product(*known_axes)}
    uncertain = {"/".join(pair): n for pair, n in raw.items() if "?" in pair}
    return {
        "axis_codes": known_axes,
        "coverage": {
            "registry_ids": len(registry),
            "both_rows_observed": len(both),
            "only_first_row_observed": len(first.keys() - second.keys()),
            "only_second_row_observed": len(second.keys() - first.keys()),
            "neither_row_observed": len(registry) - len(first.keys() | second.keys()),
            "both_known": sum(codes.values()),
            "at_least_one_coded_unknown": sum(uncertain.values()),
        },
        "known_code_pairs": codes,
        "unknown_code_pairs": uncertain,
    }


def plural_absence(pair):
    left, right = PLURAL_ABSENCE
    counts = Counter()
    for codes, n in pair["known_code_pairs"].items():
        a, b = codes.split("/")
        key = ("both" if (a, b) == PLURAL_ABSENCE else
               "strategy_only" if a == left else "occurrence_only" if b == right else "neither")
        counts[key] += n
    return {
        "absence_codes": {"33A": left, "34A": right},
        "counts": {key: counts[key] for key in ("both", "strategy_only", "occurrence_only", "neither")},
        "discordant": counts["strategy_only"] + counts["occurrence_only"],
    }


def primary_sides(first, second, registry):
    families = defaultdict(Counter)
    counts = Counter()
    for key in first.keys() & second.keys():
        a, b = first[key], second[key]
        if a in SIDES and b in SIDES:
            family = registry[key]["Family"]
            if not family:
                raise ValueError(f"WALS {key}: no family for directional profile")
            families[family][a, b] += 1
            counts[a, b] += 1
    if not counts:
        raise ValueError("WALS directional profile: no eligible prefix/suffix records")

    total = sum(counts.values())
    agree = sum(counts[a, a] for a in SIDES)
    side_counts, family_shares = {}, {}
    for a, b in itertools.product(SIDES, repeat=2):
        label = f"{SIDES[a]}/{SIDES[b]}"
        side_counts[label] = counts[a, b]
        family_shares[label] = sum(Fraction(f[a, b], sum(f.values())) for f in families.values()) / len(families)
    family_agreement = sum(family_shares[f"{side}/{side}"] for side in SIDES.values())
    return {
        "eligible_code_labels": SIDES,
        "eligible_descriptions": total,
        "eligible_families": len(families),
        "counts": side_counts,
        "agreement_count": agree,
        "description_weighted_agreement": str(Fraction(agree, total)),
        "equal_family_shares": {key: str(share) for key, share in family_shares.items()},
        "equal_family_agreement": str(family_agreement),
        "families_with_a_mismatch": sum(any(a != b for a, b in f) for f in families.values()),
    }


def example_rows(source, pair, first, second, registry):
    examples = []
    for key, expected in EXAMPLES[source].get(pair, {}).items():
        codes = (first.get(key), second.get(key))
        if key not in registry or codes != expected:
            raise ValueError(f"{source} {key}: changed example codes for {'/'.join(pair)}")
        meanings = {None: "missing_row", "?": "coded_unknown"}
        if source == "grambank":
            meanings.update({"0": "explicit_absence", "1": "present"})
        states = [meanings.get(code, "known_code") for code in codes]
        examples.append({"source_language_id": key, "codes": list(codes), "row_states": states})
    return examples


def build_report(root):
    tables, registries, provenance = load_grammar(root)
    sources = {}
    for source, pairs in PAIRS.items():
        table, registry = tables[source], registries[source]
        if table.keys() != FEATURE_UNITS[source].keys():
            raise ValueError(f"{source}: changed feature selection")
        profiles = {}
        for pair in pairs:
            first, second = (table[feature] for feature in pair)
            profile = pair_profile(first, second, registry)
            profile.update(features=list(pair), examples=example_rows(source, pair, first, second, registry))
            if pair == ("33A", "34A"):
                profile["absence_contrast"] = plural_absence(profile)
            if pair == ("33A", "69A"):
                profile["primary_side_contrast"] = primary_sides(first, second, registry)
            profiles["/".join(pair)] = profile
        sources[source] = {
            "coverage": source_coverage(table, registry),
            "features": feature_profiles(source, table, registry),
            "pair_profiles": profiles,
        }
    return {"version": 1, "provenance": provenance, "sources": sources}


def query(report, source, first, second):
    requested = {"source": source, "requested_features": [first, second]}
    if source not in report["sources"]:
        reason = "source_outside_scope"
    else:
        lookup = report["sources"][source]
        profile = lookup["pair_profiles"].get(f"{first}/{second}") or lookup["pair_profiles"].get(f"{second}/{first}")
        if profile is not None:
            return {**requested, "status": "supported_pair", "profile": profile}
        reason = ("feature_outside_scope" if any(k not in lookup["features"] for k in (first, second))
                  else "same_feature" if first == second else "pair_not_reviewed")
    return {**requested, "status": "unsupported_pair", "reason": reason}


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--root", type=Path, default=ROOT, help="checkout with verified grammar inputs")
    parser.add_argument("--pair", nargs=3, metavar=("SOURCE", "FIRST", "SECOND"), action="append",
                        help="one source and two feature codes")
    args = parser.parse_args()
    if args.pair and len(args.pair) != 1:
        parser.error("--pair may only be supplied once")

    try:
        report = build_report(args.root)
        data = report_bytes(report)
        if (args.root / RESULT).read_bytes() != data:
            raise ValueError(f"{RESULT}: differs from verified source replay")
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        print(f"morphology evidence: {error}", file=sys.stderr)
        return 1
    sys.stdout.buffer.write(report_bytes(query(report, *args.pair[0])) if args.pair else data)
    return 0


if __name__ == "__main__":
    sys.exit(main())
