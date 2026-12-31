"""Replay the two descriptive syllable studies on the pinned C01 inputs."""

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
BANDS = {"1A-1": (6, 14), "1A-2": (15, 18), "1A-3": (19, 25), "1A-4": (26, 33), "1A-5": (34, None)}
CLASSES = {"12A-1": "simple", "12A-2": "moderate", "12A-3": "complex"}
WALS_FILES = ("values.csv", "languages.csv", "codes.csv")
CLUSTERS = ("pl", "lp")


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


def matched_wals_rows(folder, pins, records):
    genera = {row["ID"]: row["Parent_ID"] for row in records(folder, "languages.csv", pins["languages.csv"])}
    observations = {"1A": {}, "12A": {}}
    for row in records(folder, "values.csv", pins["values.csv"]):
        feature = row["Parameter_ID"]
        if feature in observations:
            observations[feature][row["Language_ID"]] = row["Code_ID"]
    consonants, complexity = observations["1A"], observations["12A"]
    return [(genera[language], consonants[language], complexity[language])
            for language in consonants.keys() & complexity.keys()]


def band_evidence(rows, marginals):
    counts, weighted = Counter(), Counter()
    genus_sizes = Counter(genus for genus, _, _ in rows)
    for genus, band, category in rows:
        counts[band, category] += 1
        weighted[band, category] += Fraction(1, genus_sizes[genus])

    report = {}
    for band, limits in BANDS.items():
        by_category = {label: counts[band, code] for code, label in CLASSES.items()}
        masses = {label: weighted[band, code] for code, label in CLASSES.items()}
        matched = sum(by_category.values())
        mass = sum(masses.values())
        observed = marginals.get(band, 0)
        report[band] = {
            "consonant_range": list(limits),
            "observed_consonant_band": observed,
            "missing_complexity": observed - matched,
            "matched_denominator": matched,
            "complexity_counts": by_category,
            "complex_share": str(Fraction(by_category["complex"], matched)) if matched else None,
            "equal_genus_denominator": str(mass),
            "equal_genus_masses": {label: str(value) for label, value in masses.items()},
            "equal_genus_complex_share": str(Fraction(masses["complex"]) / mass) if mass else None,
        }
    return report


def wals_evidence(baseline, matched, require_expected):
    features = baseline["features"]
    join = baseline["pairwise_joins"]["1A/12A"]
    genus_count = baseline["genera_by_sensitivity_sample"]["1A/12A"]
    bands = band_evidence(matched, features["1A"]["code_counts"])
    cells = {f"{band}/{code}": row["complexity_counts"][label]
             for band, row in bands.items() for code, label in CLASSES.items()}
    require_expected(cells, join["cells"], "WALS syllable complexity cells")
    require_expected(len({genus for genus, _, _ in matched}), genus_count, "WALS matched genera")
    complexity_denominators = {}
    for code, label in CLASSES.items():
        observed = features["12A"]["code_counts"][code]
        paired = sum(row["complexity_counts"][label] for row in bands.values())
        complexity_denominators[label] = {
            "code": code, "observed": observed, "matched": paired, "missing_consonant_band": observed - paired,
        }
    either = join["matched"] + join["left_only"] + join["right_only"]
    cohort_size = baseline["study_cohort"]["language_ids"]
    registry_size = baseline["language_registry"]
    return {
        "join_key": "Language_ID",
        "registry_denominator": registry_size,
        "phonology_study_cohort_denominator": cohort_size,
        "features": {feature: features[feature] for feature in ("1A", "12A")},
        "coverage": {
            "matched": join["matched"],
            "consonant_band_only": join["left_only"],
            "syllable_complexity_only": join["right_only"],
            "neither_in_phonology_study_cohort": cohort_size - either,
            "neither_in_registry": registry_size - either,
        },
        "matched_genera": genus_count,
        "genus_field": "Parent_ID",
        "by_consonant_band": bands,
        "complexity_denominators": complexity_denominators,
    }


def phonotacticon_evidence(baseline):
    complete = baseline["all_parts_listed"]
    return {
        "record_identity_in_snapshot": "Glottocode",
        "records": baseline["records"],
        "missing_by_part": baseline["missing_by_part"],
        "records_with_missing_parts": baseline["records"] - complete,
        "markers": {"missing_field": "?", "empty_margin_option": "#"},
        "margins": {
            "complete_fields_denominator": complete,
            "onset_by_coda": baseline["margin_table"],
            "exact_coda_control": {"ordered_tokens": ["#", "n", "ŋ"],
                                   "count": baseline["coda_exact_empty_n_eng"]},
        },
        "literal_clusters": {
            "complete_fields_with_literal_p_and_l_denominator": baseline["p_and_l_sample"],
            "complete_fields_without_both_literal_p_and_l": complete - baseline["p_and_l_sample"],
            "records_listing_token": baseline["literal_clusters"],
        },
    }


def build_report(inventory_dir, phonotacticon_dir):
    sound_manifest, phon_manifest, sound, phonology = load_sources()
    pins = phonology["source_pins"](phon_manifest)
    wals = phonology["summary_wals"](inventory_dir, pins, sound)
    expected = phon_manifest["expected"]
    sound["require_expected"](wals, expected["wals"], "C01 WALS phonology sample")

    entry = phon_manifest["phonotacticon"]
    rows = phonology["phonotacticon_rows"](phonotacticon_dir, entry["sha256"])
    phonotacticon = phonology["summary_phonotacticon"](rows, sound["record_digest"])
    sound["require_expected"](phonotacticon, expected["phonotacticon"], "C01 Phonotacticon sample")
    matched = matched_wals_rows(inventory_dir, pins, sound["records"])

    return {
        "version": 1,
        "sources": {
            "sound_sources_manifest_sha256": SOURCE_PINS[SOUND / "sources-v1.json"],
            "sound_sources_verifier_sha256": SOURCE_PINS[SOUND / "verify.py"],
            "phonology_sources_manifest_sha256": SOURCE_PINS[PHONOLOGY / "sources-v1.json"],
            "phonology_sources_verifier_sha256": SOURCE_PINS[PHONOLOGY / "verify.py"],
            "wals": {
                "revision": sound_manifest["wals_revision"],
                "citation": sound_manifest["attribution"]["wals"]["citation"],
                "snapshot_url": sound_manifest["attribution"]["wals"]["snapshot_url"],
                "chapters": ["https://wals.info/chapter/1", "https://wals.info/chapter/12"],
                "inputs": {name: sound_manifest["inputs"][name] for name in WALS_FILES},
            },
            "phonotacticon": entry,
        },
        "wals": wals_evidence(wals, matched, sound["require_expected"]),
        "phonotacticon": phonotacticon_evidence(phonotacticon),
    }


def compare_consonants(wals, count):
    if count < 0:
        raise ValueError("the consonant count must be nonnegative")
    for code, (minimum, maximum) in BANDS.items():
        if count >= minimum and (maximum is None or count <= maximum):
            band = wals["by_consonant_band"][code]
            if not band["matched_denominator"]:
                return {"status": "unavailable", "consonant_count": count, "wals_band": code,
                        "reason": "no_matched_records_in_band"}
            return {"status": "available", "consonant_count": count, "wals_band": code, **band}
    return {"status": "unavailable", "consonant_count": count, "reason": "outside_observed_wals_bands"}


def compare_cluster(phonotacticon, token):
    sample = phonotacticon["literal_clusters"]
    if token not in CLUSTERS:
        raise ValueError(f"unsupported literal cluster control {token!r}")
    return {
        "token": token,
        "complete_fields_with_literal_p_and_l_denominator": sample["complete_fields_with_literal_p_and_l_denominator"],
        "records_listing_token": sample["records_listing_token"][token],
    }


def report_bytes(report):
    return (json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def verify(inventory_dir, phonotacticon_dir):
    report = build_report(inventory_dir, phonotacticon_dir)
    if report_bytes(report) != (HERE / "syllables-v1.json").read_bytes():
        raise ValueError("syllables-v1.json: differs from the recomputed report")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inventory_dir", type=Path, nargs="?", default=ROOT / ".build/inventory-research")
    parser.add_argument("phonotacticon_dir", type=Path, nargs="?", default=ROOT / ".build/phonotactics-research")
    query = parser.add_mutually_exclusive_group()
    query.add_argument("--consonants", type=int, action="append", metavar="COUNT", help="WALS band for this count")
    query.add_argument("--margins", action="store_true", help="Phonotacticon margin counts and field coverage")
    query.add_argument("--cluster", choices=CLUSTERS, action="append", help="literal Phonotacticon control")
    args = parser.parse_args()
    for name in ("consonants", "cluster"):
        values = getattr(args, name)
        if values and len(values) != 1:
            parser.error(f"--{name} may be supplied only once")
    if args.consonants and args.consonants[0] < 0:
        parser.error("--consonants must be nonnegative")
    try:
        report = verify(args.inventory_dir, args.phonotacticon_dir)
        if args.consonants is not None:
            report = {"wals": compare_consonants(report["wals"], args.consonants[0])}
        elif args.margins:
            evidence = report["phonotacticon"]
            report = {"phonotacticon": {key: evidence[key] for key in
                                        ("records", "missing_by_part", "records_with_missing_parts", "markers", "margins")}}
        elif args.cluster is not None:
            report = {"phonotacticon": compare_cluster(report["phonotacticon"], args.cluster[0])}
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    sys.stdout.buffer.write(report_bytes(report))


if __name__ == "__main__":
    main()
