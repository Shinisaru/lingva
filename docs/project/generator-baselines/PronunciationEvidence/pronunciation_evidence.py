"""Replay the published PHOIBLE allophone documentation comparison."""

import argparse
from collections import Counter, defaultdict
import csv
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
ROW_KINDS = ("empty_field", "na_only", "inventory_label_only", "one_other_label", "multiple")
INVENTORY_KINDS = ("no_usable_label", "inventory_label_only", "one_other_label_and_no_multiple_row", "multi_label_row")
REPEATED_GROUPS = ("all_records_with_labels", "no_records_with_labels", "mixed")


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


def row_evidence(field, inventory_label):
    tokens = [token for token in field.split() if token != "NA"]
    labels = set(tokens)
    if not labels:
        kind = "na_only" if field.strip() else "empty_field"
    elif len(labels) > 1:
        kind = "multiple"
    else:
        kind = "inventory_label_only" if labels == {inventory_label} else "one_other_label"
    return kind, len(labels), len(tokens) != len(labels)


def repeated_code_evidence(by_code):
    groups = {name: {"glottocodes": 0, "inventories_with_labels": 0, "inventories_without_labels": 0}
              for name in REPEATED_GROUPS}
    for inventories in by_code.values():
        if len(inventories) < 2:
            continue
        labeled = sum(count > 0 for count in inventories.values())
        unlabeled = len(inventories) - labeled
        if labeled and unlabeled:
            kind = "mixed"
        elif labeled:
            kind = "all_records_with_labels"
        else:
            kind = "no_records_with_labels"
        group = groups[kind]
        group["glottocodes"] += 1
        group["inventories_with_labels"] += labeled
        group["inventories_without_labels"] += unlabeled
    return {
        "distinct_glottocodes": len(by_code),
        "repeated_glottocode_denominator": sum(group["glottocodes"] for group in groups.values()),
        "inventories_in_repeated_codes": sum(group["inventories_with_labels"] + group["inventories_without_labels"]
                                             for group in groups.values()),
        "groups": groups,
    }


def coverage_details(rows):
    by_source = defaultdict(Counter)
    inventories = {}
    single_other_inventories = set()
    by_code = defaultdict(dict)
    repeated_tokens = Counter()
    unknown_marginality = Counter()

    for row in rows:
        key, code, source = (row[field] for field in ("InventoryID", "Glottocode", "Source"))
        if code == "NA" or row["Marginal"] == "TRUE" or row["SegmentClass"] not in {"consonant", "vowel"}:
            continue
        kind, count, repeats = row_evidence(row["Allophones"], row["Phoneme"])
        by_source[source][kind] += 1
        if kind == "one_other_label":
            single_other_inventories.add(key)
        repeated_tokens[source] += repeats
        unknown_marginality[source] += row["Marginal"] == "NA"
        inventories[key] = source
        code_records = by_code[code]
        code_records[key] = max(code_records.get(key, 0), count)

    inventory_counts = defaultdict(Counter)
    for code_records in by_code.values():
        for key, maximum_label_count in code_records.items():
            counts = inventory_counts[inventories[key]]
            if not maximum_label_count:
                kind = "no_usable_label"
            elif maximum_label_count > 1:
                kind = "multi_label_row"
            elif key in single_other_inventories:
                kind = "one_other_label_and_no_multiple_row"
            else:
                kind = "inventory_label_only"
            counts[kind] += 1

    source_rows = {}
    for source, row_counts in by_source.items():
        counts = inventory_counts[source]
        total = sum(counts.values())
        source_rows[source] = {
            "inventories": total,
            "any_label": total - counts["no_usable_label"],
            "multi_label_row": counts["multi_label_row"],
            "inventories_no_usable_label": counts["no_usable_label"],
            "inventory_coverage_kinds": {kind: counts[kind] for kind in INVENTORY_KINDS},
            "eligible_rows": sum(row_counts.values()),
            "allophone_row_kinds": {kind: row_counts[kind] for kind in ROW_KINDS},
            "eligible_rows_unknown_marginality": unknown_marginality[source],
            "rows_with_repeated_usable_label_tokens": repeated_tokens[source],
        }
    return source_rows, repeated_code_evidence(by_code)


def reconcile(baseline, sources, repeated, require_expected):
    require_expected(
        {source: {key: counts[key] for key in ("inventories", "any_label", "multi_label_row")}
         for source, counts in sources.items()},
        baseline["by_source"], "PHOIBLE source inventory counts",
    )
    require_expected(
        {kind: sum(counts["allophone_row_kinds"][kind] for counts in sources.values()) for kind in ROW_KINDS},
        baseline["allophone_row_kinds"], "PHOIBLE source row kind totals",
    )
    for key in ("eligible_rows", "eligible_rows_unknown_marginality", "rows_with_repeated_usable_label_tokens"):
        require_expected(sum(counts[key] for counts in sources.values()), baseline[key], f"PHOIBLE {key} totals")
    require_expected(repeated["distinct_glottocodes"], baseline["distinct_glottocodes"], "PHOIBLE Glottocodes")
    require_expected(repeated["repeated_glottocode_denominator"], baseline["repeated_glottocodes"],
                     "PHOIBLE repeated Glottocode denominator")
    require_expected(repeated["groups"]["mixed"]["glottocodes"], baseline["mixed_reporting_glottocodes"],
                     "PHOIBLE Glottocodes with mixed reporting")


def build_report(folder):
    sound_manifest, phon_manifest, sound, phonology = load_sources()
    pin = phonology["source_pins"](phon_manifest)["phoible.csv"]
    entry = sound_manifest["inputs"]["phoible.csv"]

    def records():
        return sound["records"](folder, "phoible.csv", pin)

    baseline = phonology["summary_pronunciation"](records(), sound["record_digest"])
    sound["require_expected"](baseline, phon_manifest["expected"]["pronunciation_reporting"],
                               "C01 pronunciation reporting")
    details, repeated = coverage_details(records())
    reconcile(baseline, details, repeated, sound["require_expected"])
    raw_rows = baseline["eligible_rows"] + sum(baseline["excluded_rows"].values())
    sound["require_expected"](raw_rows, sound_manifest["expected"]["phoible"]["inventory"]["rows"],
                              "PHOIBLE source rows")
    return {
        "version": 1,
        "source": {
            "release": sound_manifest["phoible_release"],
            "attribution": sound_manifest["attribution"]["phoible"],
            "table_url": entry["table_url"],
            "input_sha256": pin,
            "sound_sources_manifest_sha256": SOURCE_PINS[SOUND / "sources-v1.json"],
            "sound_sources_verifier_sha256": SOURCE_PINS[SOUND / "verify.py"],
            "phonology_sources_manifest_sha256": SOURCE_PINS[PHONOLOGY / "sources-v1.json"],
            "phonology_sources_verifier_sha256": SOURCE_PINS[PHONOLOGY / "verify.py"],
        },
        "sample": {
            **{key: value for key, value in baseline.items() if key != "by_source"},
            "source_rows": raw_rows,
            "inventory_coverage_kinds": {
                kind: sum(source["inventory_coverage_kinds"][kind] for source in details.values())
                for kind in INVENTORY_KINDS
            },
        },
        "by_source": details,
        "repeated_code_coverage": repeated,
    }


def query_source(report, code):
    if code not in report["by_source"]:
        return {"source_code": code, "status": "unavailable", "reason": "source_not_in_pinned_sample"}
    return {"source_code": code, "status": "available", **report["by_source"][code]}


def report_bytes(report):
    return (json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def verify(folder):
    report = build_report(folder)
    if report_bytes(report) != (HERE / "pronunciation-v1.json").read_bytes():
        raise ValueError("pronunciation-v1.json: differs from the recomputed report")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?", default=ROOT / ".build/inventory-research")
    query = parser.add_mutually_exclusive_group()
    query.add_argument("--source", action="append", metavar="CODE", help="coverage for one PHOIBLE source collection")
    query.add_argument("--repeated-codes", action="store_true", help="coverage across repeated Glottocodes")
    args = parser.parse_args()
    if args.source is not None and len(args.source) != 1:
        parser.error("--source may be supplied only once")
    try:
        report = verify(args.folder)
        if args.source is not None:
            report = {"by_source": query_source(report, args.source[0])}
        elif args.repeated_codes:
            report = {"repeated_code_coverage": report["repeated_code_coverage"]}
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    sys.stdout.buffer.write(report_bytes(report))


if __name__ == "__main__":
    main()
