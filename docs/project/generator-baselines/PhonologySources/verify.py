"""Verify the frozen phonotactics, stress/tone and pronunciation study sources."""

import argparse
from collections import Counter, defaultdict
import csv
import hashlib
import io
import json
from pathlib import Path
import runpy


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
SOUND = HERE.parent / "SoundSources"
FEATURES = ("1A", "12A", "13A", "14A", "15A", "16A", "17A")
JOINS = (("1A", "12A"), ("12A", "13A"), ("13A", "14A"))
PARTS = ("Onset", "Nucleus", "Coda")
PHONOTACTICON = "Phonotacticon1_0.csv"


def source_pins(manifest):
    if set(manifest["sound_sources"]) != {"sources-v1.json", "verify.py"}:
        raise ValueError("unexpected SoundSources dependency pins")
    for name, digest in manifest["sound_sources"].items():
        if hashlib.sha256((SOUND / name).read_bytes()).hexdigest() != digest:
            raise ValueError(f"SoundSources/{name}: SHA-256 mismatch")
    prior = json.loads((SOUND / "sources-v1.json").read_text(encoding="utf-8"))
    return {name: pin["sha256"] for name, pin in prior["inputs"].items()}


def summary_wals(directory, pins, helpers):
    index = helpers["index_wals"]
    records = helpers["records"]
    languages = index(records(directory, "languages.csv", pins["languages.csv"]), "languages.csv")
    codes = index(records(directory, "codes.csv", pins["codes.csv"]), "codes.csv")
    values = index(records(directory, "values.csv", pins["values.csv"]), "values.csv")
    observations = {feature: {} for feature in FEATURES}
    for row in values.values():
        language, feature, code = row["Language_ID"], row["Parameter_ID"], row["Code_ID"]
        if feature not in observations:
            continue
        if language in observations[feature]:
            raise ValueError(f"WALS duplicate observation for {language}/{feature}")
        if language not in languages:
            raise ValueError(f"WALS unknown language {language} at {row['ID']}")
        definition = codes.get(code, {})
        if (definition.get("Parameter_ID"), definition.get("Number")) != (feature, row["Value"]):
            raise ValueError(f"WALS code {code} disagrees with observation {row['ID']}")
        observations[feature][language] = code

    cohort = set().union(*(sample.keys() for sample in observations.values()))
    features = {
        feature: {
            "observed": len(sample),
            "missing_in_study_cohort": len(cohort) - len(sample),
            "missing_in_language_registry": len(languages) - len(sample),
            "code_counts": dict(Counter(sample.values())),
        }
        for feature, sample in observations.items()
    }
    joins = {}
    for left, right in JOINS:
        first, second = observations[left], observations[right]
        matched = first.keys() & second.keys()
        bins = Counter(f"{first[key]}/{second[key]}" for key in matched)
        joins[f"{left}/{right}"] = {
            "matched": len(matched), "left_only": len(first) - len(matched),
            "right_only": len(second) - len(matched), "cells": dict(bins),
        }

    tone = observations["13A"]
    structure = observations["1A"].keys() & observations["12A"].keys()
    weights = {}
    for name, languages_in_sample in (("13A", tone), ("1A/12A", structure)):
        genera = {languages[language]["Parent_ID"] for language in languages_in_sample}
        if any(not genus.startswith("genus-") for genus in genera):
            raise ValueError(f"WALS {name}: expected a genus for each observation")
        weights[name] = len(genera)

    stress = observations["14A"]
    overlap = tone.keys() & stress.keys()
    tone_stress = {
        group: Counter("nonfixed" if stress[key] == "14A-1" else "fixed"
                       for key in overlap if (tone[key] == "13A-1") == no_tone)
        for group, no_tone in (("no_tone", True), ("tone", False))
    }
    provenance = (
        [feature, language, code, languages[language]["Parent_ID"]]
        for feature, sample in sorted(observations.items()) for language, code in sorted(sample.items())
    )
    return {
        "language_registry": len(languages),
        "study_cohort": {"language_ids": len(cohort), "observations": sum(map(len, observations.values()))},
        "features": features,
        "pairwise_joins": joins,
        "genera_by_sensitivity_sample": weights,
        "tone_and_stress": {key: dict(value) for key, value in tone_stress.items()},
        "observation_provenance_sha256": helpers["record_digest"](provenance),
    }


def phonotacticon_rows(directory, pin):
    path = directory / PHONOTACTICON
    data = path.read_bytes()
    actual = hashlib.sha256(data).hexdigest()
    if actual != pin:
        raise ValueError(f"{PHONOTACTICON}: SHA-256 mismatch (found {actual})")
    reader = csv.DictReader(io.StringIO(data.decode("utf-8"), newline=""), strict=True)
    fields = reader.fieldnames or []
    if not {"Glottocode", "Lect", "Phoneme", *PARTS} <= set(fields) or "" in fields or len(fields) != len(set(fields)):
        raise ValueError(f"{PHONOTACTICON}: missing, empty or repeated column name")
    for row in reader:
        if None in row or None in row.values():
            raise ValueError(f"{PHONOTACTICON} line {reader.line_num}: unexpected row width")
        yield row


def summary_phonotacticon(rows, digest):
    source = {}
    known = []
    missing = {part: {"question_mark": 0, "blank": 0} for part in PARTS}
    for row in rows:
        key = row["Glottocode"]
        if not key.strip() or not row["Lect"].strip() or not row["Phoneme"].strip():
            raise ValueError("Phonotacticon: missing record identity, lect or phoneme field")
        if key in source:
            raise ValueError(f"Phonotacticon: duplicate Glottocode {key}")
        source[key] = row
        parts = {part: row[part].split() for part in PARTS}
        for part, tokens in parts.items():
            if row[part] == "?":
                missing[part]["question_mark"] += 1
            elif not tokens:
                missing[part]["blank"] += 1
            elif "?" in tokens:
                raise ValueError(f"Phonotacticon {key}/{part}: '?' must be the whole missing field")
        if all(row[part] != "?" and parts[part] for part in PARTS):
            known.append({**parts, "Phoneme": row["Phoneme"].split()})

    margins = {onset: {"empty_only": 0, "filled_option": 0} for onset in ("includes_empty", "omits_empty")}
    for row in known:
        onset = "includes_empty" if "#" in row["Onset"] else "omits_empty"
        coda = "empty_only" if row["Coda"] == ["#"] else "filled_option"
        margins[onset][coda] += 1
    with_segments = [row for row in known if {"p", "l"} <= set(row["Phoneme"])]
    return {
        "records": len(source),
        "missing_by_part": missing,
        "all_parts_listed": len(known),
        "margin_table": margins,
        "coda_exact_empty_n_eng": sum(row["Coda"] == ["#", "n", "ŋ"] for row in known),
        "p_and_l_sample": len(with_segments),
        "literal_clusters": {
            cluster: {part: sum(cluster in row[part] for row in with_segments) for part in ("Onset", "Coda")}
            for cluster in ("pl", "lp")
        },
        "row_provenance_sha256": digest(
            [key, [[field, row[field]] for field in sorted(row)]] for key, row in sorted(source.items())
        ),
    }


def summary_pronunciation(rows, digest):
    excluded = {"missing_glottocode": 0, "explicitly_marginal": 0, "outside_consonants_and_vowels": 0}
    row_kinds = {"empty_field": 0, "na_only": 0, "inventory_label_only": 0, "one_other_label": 0, "multiple": 0}
    inventory = {}
    reported, multiple = set(), set()
    codes = defaultdict(set)
    provenance = []
    unknown_marginality = 0
    repeated_label_tokens = 0

    for row in rows:
        key, code, source = row["InventoryID"], row["Glottocode"], row["Source"]
        marginal, kind = row["Marginal"], row["SegmentClass"]
        if row.get("Allophones") is None:
            raise ValueError("PHOIBLE: missing Allophones column")
        if not key or not code or not source or not row["Phoneme"]:
            raise ValueError(f"PHOIBLE {key!r}: missing inventory identity, source or label")
        if marginal not in {"TRUE", "FALSE", "NA"} or kind not in {"consonant", "vowel", "tone"}:
            raise ValueError(f"PHOIBLE {key}: unexpected marginal status or segment class")
        if code == "NA":
            excluded["missing_glottocode"] += 1
            continue
        if marginal == "TRUE":
            excluded["explicitly_marginal"] += 1
            continue
        if kind not in {"consonant", "vowel"}:
            excluded["outside_consonants_and_vowels"] += 1
            continue

        if inventory.setdefault(key, (code, source)) != (code, source):
            raise ValueError(f"PHOIBLE {key}: inconsistent inventory code or source")
        unknown_marginality += marginal == "NA"
        codes[code].add(key)
        tokens = [token for token in row["Allophones"].split() if token != "NA"]
        labels = set(tokens)
        repeated_label_tokens += len(tokens) != len(labels)
        if labels:
            reported.add(key)
            if len(labels) >= 2:
                multiple.add(key)
                row_kinds["multiple"] += 1
            else:
                category = "inventory_label_only" if labels == {row["Phoneme"]} else "one_other_label"
                row_kinds[category] += 1
        else:
            row_kinds["na_only" if row["Allophones"].strip() else "empty_field"] += 1
        provenance.append([key, code, source, kind, marginal, row["Phoneme"], row["Allophones"]])

    counts = Counter(source for _, source in inventory.values())
    by_source = {
        source: {
            "inventories": count,
            "any_label": sum(inventory[key][1] == source for key in reported),
            "multi_label_row": sum(inventory[key][1] == source for key in multiple),
        }
        for source, count in sorted(counts.items())
    }
    repeated = [group for group in codes.values() if len(group) > 1]
    return {
        "eligible_rows": sum(row_kinds.values()),
        "excluded_rows": excluded,
        "eligible_rows_unknown_marginality": unknown_marginality,
        "allophone_row_kinds": row_kinds,
        "rows_with_repeated_usable_label_tokens": repeated_label_tokens,
        "inventories": len(inventory),
        "inventories_any_label": len(reported),
        "inventories_multi_label_row": len(multiple),
        "inventories_no_usable_label": len(inventory) - len(reported),
        "distinct_glottocodes": len(codes),
        "repeated_glottocodes": len(repeated),
        "mixed_reporting_glottocodes": sum(bool(group & reported) and bool(group - reported) for group in repeated),
        "by_source": by_source,
        "reporting_provenance_sha256": digest(sorted(provenance)),
    }


def inspect(inventory_dir, phonotacticon_dir, manifest):
    if manifest["version"] != 1 or manifest["phonotacticon"]["filename"] != PHONOTACTICON:
        raise ValueError("unexpected phonology source manifest version or input name")
    pins = source_pins(manifest)
    helpers = runpy.run_path(str(SOUND / "verify.py"))
    digest = helpers["record_digest"]
    articulation = helpers["records"](inventory_dir, "phoible.csv", pins["phoible.csv"])
    phonotacticon = phonotacticon_rows(phonotacticon_dir, manifest["phonotacticon"]["sha256"])
    return {
        "wals": summary_wals(inventory_dir, pins, helpers),
        "phonotacticon": summary_phonotacticon(phonotacticon, digest),
        "pronunciation_reporting": summary_pronunciation(articulation, digest),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inventory_dir", type=Path, nargs="?", default=ROOT / ".build/inventory-research")
    parser.add_argument("phonotacticon_dir", type=Path, nargs="?", default=ROOT / ".build/phonotactics-research")
    args = parser.parse_args()
    try:
        manifest = json.loads((HERE / "sources-v1.json").read_text(encoding="utf-8"))
        report = inspect(args.inventory_dir, args.phonotacticon_dir, manifest)
        require_expected = runpy.run_path(str(SOUND / "verify.py"))["require_expected"]
        require_expected(report, manifest["expected"])
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    print(json.dumps(report, sort_keys=True, indent=2))


if __name__ == "__main__":
    main()
