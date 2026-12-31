"""Replay family-balanced WALS sound comparisons on the reviewed matched records."""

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
BASELINES = HERE.parent
SOUND = BASELINES / "SoundSources"
ROOT = HERE.parents[3]
SOURCE_PINS = {
    SOUND / "sources-v1.json": "7494a7324a25ee300e51c84fed83e0ef66cb8af137532de6be3cbf6d523f2096",
    SOUND / "verify.py": "9eb3c5330dd41fc1dde52184076ec9c6f16b6468c5d03c7bc354661731dc01a9",
    BASELINES / "InventoryEvidence/inventory-v1.json": "953ac044d009712719dbdac4a5051dd4280533a91f9d50d34df804c94f0131f3",
    BASELINES / "SyllableEvidence/syllables-v1.json": "01f1dad89c62f9b2e85564763944a70c07e156e6f0de41d275ca77fb3bbfd490",
    BASELINES / "ProsodyEvidence/prosody-v1.json": "93707a36453113ec8778c5f17fc4424e0695ec7fac461a37e22ddb9757196338",
}
PAIRS = {
    "consonant_band_to_vowel_band": ("1A", "2A"),
    "consonant_band_to_syllable_complexity": ("1A", "12A"),
    "syllable_complexity_to_tone": ("12A", "13A"),
    "tone_presence_to_stress_placement": ("13A", "14A"),
}
CLASSES = {
    "1A": ("1A-1", "1A-2", "1A-3", "1A-4", "1A-5"),
    "2A": ("2A-1", "2A-2", "2A-3"),
    "12A": ("12A-1", "12A-2", "12A-3"),
    "13A": ("13A-1", "13A-2", "13A-3"),
    "14A": ("14A-1", "14A-2", "14A-3", "14A-4", "14A-5", "14A-6", "14A-7"),
}
STRUCTURE = dict(zip(CLASSES["12A"], ("simple", "moderate", "complex")))
INPUTS = ("values.csv", "languages.csv", "codes.csv")
PRECISION = 12


def load_sources():
    files = {path: path.read_bytes() for path in SOURCE_PINS}
    for path, digest in SOURCE_PINS.items():
        if sha256(files[path]).hexdigest() != digest:
            raise ValueError(f"{path.relative_to(BASELINES)}: SHA-256 mismatch")
    manifest = json.loads(files[SOUND / "sources-v1.json"])
    artifacts = {path.parent.name: json.loads(data) for path, data in files.items() if path.parent != SOUND}
    return manifest, runpy.run_path(str(SOUND / "verify.py")), artifacts


def read_wals(folder, manifest, sound):
    def records(name):
        return sound["records"](folder, name, manifest["inputs"][name]["sha256"])

    index = sound["index_wals"]
    languages = index(records("languages.csv"), "languages.csv")
    codes = index(records("codes.csv"), "codes.csv")
    observations = {feature: {} for feature in CLASSES}
    for row in records("values.csv"):
        feature, language, code = (row[field] for field in ("Parameter_ID", "Language_ID", "Code_ID"))
        if feature not in observations:
            continue
        if language not in languages or language in observations[feature]:
            raise ValueError(f"WALS {feature}/{language}: unknown language or duplicate observation")
        definition = codes.get(code, {})
        if code not in CLASSES[feature] or (definition.get("Parameter_ID"), definition.get("Number")) != (
            feature, row["Value"],
        ):
            raise ValueError(f"WALS {feature}/{language}: unexpected or inconsistent code {code!r}")
        observations[feature][language] = code
    return languages, observations


def check_published_counts(artifacts, observations, require_expected):
    inventory = artifacts["InventoryEvidence"]["wals"]
    syllable = artifacts["SyllableEvidence"]["wals"]
    prosody = artifacts["ProsodyEvidence"]
    marginals = {
        "1A": inventory["size_bands"]["1A"]["code_counts"],
        "2A": inventory["size_bands"]["2A"]["code_counts"],
        "12A": syllable["features"]["12A"]["code_counts"],
        "13A": prosody["features"]["13A"]["code_counts"],
        "14A": prosody["features"]["14A"]["code_counts"],
    }
    for feature, counts in marginals.items():
        require_expected(dict(Counter(observations[feature].values())), counts, f"WALS {feature} marginal")

    cells = {
        ("1A", "2A"): inventory["joint_size_bands"]["cells"],
        ("1A", "12A"): {
            code: {key: row["complexity_counts"][value] for key, value in STRUCTURE.items()}
            for code, row in syllable["by_consonant_band"].items()
        },
        **{pair: {code: row["counts"] for code, row in prosody["joins"]["/".join(pair)]["left_rows"].items()}
           for pair in (("12A", "13A"), ("13A", "14A"))},
    }
    for (left, right), expected in cells.items():
        first, second = observations[left], observations[right]
        counts = Counter((first[key], second[key]) for key in first.keys() & second.keys())
        actual = {a: {b: counts[a, b] for b in CLASSES[right]} for a in CLASSES[left]}
        require_expected(actual, expected, f"WALS {left}/{right} matched cells")


def fold_training(total_mass, held_out_mass):
    remaining = total_mass - held_out_mass
    pooled = Counter()
    conditional = defaultdict(Counter)
    for (predictor, outcome), weight in remaining.items():
        pooled[outcome] += weight
        conditional[predictor][outcome] += weight
    return pooled, conditional


def loss(counts, observed, outcomes):
    total = sum(counts.values())
    return sum((Fraction(counts[category], total) - (category == observed)) ** 2 for category in outcomes)


def decimal_score(value):
    scaled = round(value * 10 ** PRECISION)
    whole, part = divmod(abs(scaled), 10 ** PRECISION)
    sign = "-" if scaled < 0 else ""
    return f"{sign}{whole}.{part:0{PRECISION}d}"


def evaluate(records, outcomes):
    groups = defaultdict(Counter)
    for family, _, predictor, outcome in records:
        if not family.strip():
            raise ValueError("matched WALS row has no Family")
        if outcome not in outcomes:
            raise ValueError(f"unknown outcome {outcome!r}")
        groups[family][predictor, outcome] += 1
    sample = {
        "records": len(records),
        "families": len(groups),
        "singleton_families": sum(sum(counts.values()) == 1 for counts in groups.values()),
    }
    if len(groups) < 2:
        return {"status": "unavailable", "reason": "fewer_than_two_families", **sample}

    total_mass = Counter()
    family_masses = {}
    for family, counts in groups.items():
        size = sum(counts.values())
        mass = Counter({pair: Fraction(n, size) for pair, n in counts.items()})
        family_masses[family] = mass
        total_mass.update(mass)

    pooled_total = conditional_total = Fraction(0)
    helped = hurt = families_with_fallback = 0
    fallback_by_predictor = Counter()
    for family, held_out in groups.items():
        pooled, conditional = fold_training(total_mass, family_masses[family])
        pooled_loss = conditional_loss = Fraction(0)
        fallback = False
        for (predictor, outcome), count in held_out.items():
            pooled_loss += count * loss(pooled, outcome, outcomes)
            if predictor not in conditional:
                fallback_by_predictor[predictor] += count
                fallback = True
            conditional_loss += count * loss(conditional.get(predictor, pooled), outcome, outcomes)

        size = sum(held_out.values())
        pooled_total += pooled_loss / size
        conditional_total += conditional_loss / size
        helped += conditional_loss < pooled_loss
        hurt += conditional_loss > pooled_loss
        families_with_fallback += fallback

    total = len(groups)
    fallbacks = sum(fallback_by_predictor.values())
    return {
        "status": "available",
        **sample,
        "unconditional_loss": decimal_score(pooled_total / total),
        "conditional_loss_with_fallback": decimal_score(conditional_total / total),
        "conditional_minus_unconditional": decimal_score((conditional_total - pooled_total) / total),
        "families_helped": helped,
        "families_hurt": hurt,
        "families_tied": total - helped - hurt,
        "records_with_predictor_support": len(records) - fallbacks,
        "records_using_fallback": fallbacks,
        "families_with_fallback": families_with_fallback,
        "fallback_records_by_predictor": dict(fallback_by_predictor),
    }


def comparison(languages, observations, left, right):
    first, second = observations[left], observations[right]
    matched = first.keys() & second.keys()
    records = []
    outcomes = CLASSES[right]
    if (left, right) == ("13A", "14A"):
        outcomes = ("nonfixed", "fixed")
    for language in sorted(matched):
        row = languages[language]
        predictor, outcome = first[language], second[language]
        if (left, right) == ("13A", "14A"):
            predictor = "no-tone" if predictor == "13A-1" else "tone"
            outcome = "nonfixed" if outcome == "14A-1" else "fixed"
        records.append((row["Family"], row["Macroarea"], predictor, outcome))

    areas = Counter(area for _, area, _, _ in records)
    families = {family for family, _, _, _ in records}
    exclusions = {}
    for area, count in sorted(areas.items()):
        if not area:
            continue
        retained = [row for row in records if row[1] != area]
        exclusions[area] = {
            "records_removed": count,
            "families_removed_entirely": len(families - {family for family, _, _, _ in retained}),
            **evaluate(retained, outcomes),
        }
    return {
        "predictor_feature": left,
        "outcome_feature": right,
        "outcome_categories": list(outcomes),
        "matched_predictor_counts": dict(Counter(predictor for _, _, predictor, _ in records)),
        "matched_outcome_counts": dict(Counter(outcome for _, _, _, outcome in records)),
        "coverage": {
            "predictor_observed": len(first),
            "outcome_observed": len(second),
            "matched": len(matched),
            "predictor_only": len(first) - len(matched),
            "outcome_only": len(second) - len(matched),
            "neither_in_registry": len(languages) - len(first.keys() | second.keys()),
            "matched_rows_without_macroarea": areas[""],
            "matched_rows_by_macroarea": {area: count for area, count in sorted(areas.items()) if area},
        },
        "all_matched": evaluate(records, outcomes),
        "exclude_one_macroarea": exclusions,
    }


def build_report(folder):
    manifest, sound, artifacts = load_sources()
    languages, observations = read_wals(folder, manifest, sound)
    check_published_counts(artifacts, observations, sound["require_expected"])
    return {
        "version": 1,
        "source": {
            "wals_revision": manifest["wals_revision"],
            "citation": manifest["attribution"]["wals"]["citation"],
            "snapshot_url": manifest["attribution"]["wals"]["snapshot_url"],
            "input_sha256": {name: manifest["inputs"][name]["sha256"] for name in INPUTS},
            "reference_sha256": {str(path.relative_to(BASELINES)): digest for path, digest in SOURCE_PINS.items()},
            "language_registry_denominator": len(languages),
        },
        "method": {
            "join_field": "Language_ID",
            "family_field": "Family",
            "area_field": "Macroarea",
            "holdout": "one whole family per fold",
            "training_weights": "equal mass per training family before conditioning",
            "unseen_predictor": "unconditional training distribution",
            "loss": "sum of squared class errors, mean within held-out families, equal mean across families",
            "area_sensitivity": "delete one Macroarea then refit and evaluate on the remaining sample",
            "decimal_places": PRECISION,
        },
        "comparisons": {name: comparison(languages, observations, *pair) for name, pair in PAIRS.items()},
    }


def report_bytes(report):
    return (json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def verify(folder):
    report = build_report(folder)
    if report_bytes(report) != (HERE / "results-v1.json").read_bytes():
        raise ValueError("results-v1.json: differs from the recomputed report")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?", default=ROOT / ".build/inventory-research")
    args = parser.parse_args()
    try:
        report = verify(args.folder)
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    sys.stdout.buffer.write(report_bytes(report))


if __name__ == "__main__":
    main()
