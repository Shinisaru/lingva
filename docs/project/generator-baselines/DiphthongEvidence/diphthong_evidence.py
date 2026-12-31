"""Replay the published exact movement-set comparisons on pinned PHOIBLE data."""

import argparse
from collections import Counter
import csv
from fractions import Fraction
from hashlib import sha256
import json
from pathlib import Path
import runpy
from statistics import quantiles
import sys


HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1]
SOURCES = HERE.parent / "SoundSources"
ROOT = HERE.parents[3]
SOURCE_PINS = {
    SOURCES / "sources-v1.json": "7494a7324a25ee300e51c84fed83e0ef66cb8af137532de6be3cbf6d523f2096",
    SOURCES / "verify.py": "9eb3c5330dd41fc1dde52184076ec9c6f16b6468c5d03c7bc354661731dc01a9",
    PROJECT / "diphthong-inventory-research.py": "2a84f9f80c5f04ad6db2c88425671083f326bf95848ae20bb7a8bd8880a23aa9",
}
BANDS = {"small": (1, 2), "medium": (3, 5), "large": (6, None)}
CONTROL_SETS = (("ai", "au"), ("ai", "au", "oi"), ("ai", "au", "eu"))
EXAMPLES = (1140, 1144, 2157, 2184, 2252)


def load_sources():
    files = {path: path.read_bytes() for path in SOURCE_PINS}
    for path, digest in SOURCE_PINS.items():
        if sha256(files[path]).hexdigest() != digest:
            raise ValueError(f"{path.relative_to(PROJECT)}: SHA-256 mismatch")
    manifest = json.loads(files[SOURCES / "sources-v1.json"])
    return manifest, runpy.run_path(str(SOURCES / "verify.py")), runpy.run_path(
        str(PROJECT / "diphthong-inventory-research.py")
    )


def band_for_size(size):
    for name, (minimum, maximum) in BANDS.items():
        if size >= minimum and (maximum is None or size <= maximum):
            return name
    raise ValueError("the positive movement bands require at least one movement")


def inventory_sets(labels):
    return {
        inventory: frozenset(pair for pair, marginal in rows.values() if not marginal)
        for inventory, rows in labels.items()
    }


def bands_with_positive_code_weights(movements, codes):
    counts = Counter(codes[inventory] for inventory, group in movements.items() if group)
    sample = Counter()
    masses = Counter()
    for inventory, group in movements.items():
        if group:
            name = band_for_size(len(group))
            sample[name] += 1
            masses[name] += Fraction(1, counts[codes[inventory]])
    return {
        name: {
            "range": list(bounds),
            "count": sample[name],
            "equal_positive_glottocode_mass": str(masses[name]),
        }
        for name, bounds in BANDS.items()
    }


def unmatched_endpoints(movements, standalone):
    return {letter for pair in movements for letter in pair if letter not in standalone}


def compare_movements(report, requested):
    if not requested:
        raise ValueError("supply at least one ordered movement")
    alphabet = set(report["base_pair_filter"]["vowel_base_letters"])
    selected = set()
    for pair in requested:
        if len(pair) != 2 or pair[0] == pair[1] or not set(pair) <= alphabet:
            raise ValueError(f"movement {pair!r}: expected two different vowel base letters")
        if pair in selected:
            raise ValueError(f"duplicate movement {pair!r}")
        selected.add(pair)

    individual = Counter()
    exact, containing = 0, 0
    for row in report["movement_sets"]["complete_sets"]:
        group = set(row["movements"])
        count = row["count"]
        for pair in selected & group:
            individual[pair] += count
        if selected <= group:
            containing += count
            if selected == group:
                exact += count

    return {
        "movements": sorted(selected),
        "size_band": band_for_size(len(selected)),
        "positive_inventory_denominator": report["sample"]["positive_inventory_denominator"],
        "exact_count": exact,
        "containing_count": containing,
        "strict_containing_count": containing - exact,
        "individual_movement_counts": {pair: individual[pair] for pair in sorted(selected)},
    }


def build_report(folder):
    manifest, sound, study = load_sources()
    entry = manifest["inputs"]["phoible.csv"]
    expected = manifest["expected"]["phoible"]
    metadata, stats, _, _, _ = sound["index_phoible"](sound["records"](folder, "phoible.csv", entry["sha256"]))
    sound["require_expected"](stats, expected["inventory"], "PHOIBLE inventory")
    path = folder / "phoible.csv"
    summary = sound["summary_diphthongs"](path, metadata)
    sound["require_expected"](summary, expected["diphthongs"], "PHOIBLE diphthong study")

    codes, sources, labels, standalone = study["load"](path)
    movements = inventory_sets(labels)
    observed = Counter(group for group in movements.values() if group)
    complete_sets = [{"movements": sorted(group), "count": count}
                     for group, count in sorted(observed.items(), key=lambda row: (len(row[0]), sorted(row[0])))]
    baseline = summary["modes"]["base pairs"]
    report = {
        "version": 1,
        "source": {
            "release": manifest["phoible_release"],
            "attribution": manifest["attribution"]["phoible"],
            "table_url": entry["table_url"],
            "input_sha256": entry["sha256"],
            "sound_sources_manifest_sha256": SOURCE_PINS[SOURCES / "sources-v1.json"],
            "sound_sources_verifier_sha256": SOURCE_PINS[SOURCES / "verify.py"],
            "study_sha256": SOURCE_PINS[PROJECT / "diphthong-inventory-research.py"],
        },
        "sample": {
            "observation_unit": "InventoryID",
            "source_rows": stats["rows"],
            "inventory_count": stats["inventories"],
            "excluded_uncoded_inventories": stats["inventories"] - summary["coded_inventories"],
            "excluded_uncoded_rows": stats["rows_without_glottocode"],
            "coded_inventory_denominator": summary["coded_inventories"],
            "coded_glottocodes": stats["distinct_glottocodes"],
            "positive_inventory_denominator": baseline["positive"],
            "zero_proxy_matches": baseline["zero_matches"],
            "positive_glottocode_denominator": summary["glottocodes_with_positive_inventory"],
            "glottocodes_with_positive_and_zero": summary["glottocodes_with_positive_and_zero"],
        },
        "base_pair_filter": {
            "vowel_base_letters": sorted(study["VOWELS"]),
            "required_distinct_base_letters": 2,
            "segment_class": "vowel",
            "exclude_uncoded_inventories": True,
            "exclude_explicitly_marginal_entries": True,
            "retain_unknown_marginality": True,
            "base_letter_order_matters": True,
        },
        "size_counts": {
            "histogram": summary["base_pair_histogram"],
            "median_positive_count": baseline["positive_median"],
            "positive_quartiles": quantiles([len(group) for group in movements.values() if group]),
            "maximum_observed_count": baseline["max"],
            "positive_size_bands": bands_with_positive_code_weights(movements, codes),
        },
        "movement_sets": {
            "complete_sets": complete_sets,
            "distinct_positive_sets": summary["distinct_positive_sets"],
            "positive_sets_seen_once": summary["positive_sets_seen_once"],
            "distinct_medium_sets": summary["distinct_medium_sets"],
        },
        "endpoints": {
            "positive_inventory_denominator": baseline["positive"],
            "positive_inventories_with_unmatched_standalone_base_letter":
                summary["inventories_with_unmatched_endpoint"],
        },
        "sensitivity": summary["modes"],
        "examples": [
            {
                "inventory_id": str(inventory),
                "source": sources[inventory],
                "url": f"https://phoible.org/inventories/view/{inventory}",
                "movements": sorted(movements[inventory]),
                "unmatched_standalone_base_letters": sorted(
                    unmatched_endpoints(movements[inventory], standalone[inventory])
                ),
            }
            for inventory in EXAMPLES
        ],
    }
    report["movement_sets"]["published_comparisons"] = [
        compare_movements(report, requested) for requested in CONTROL_SETS
    ]
    return report


def report_bytes(report):
    return (json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def verify(folder):
    report = build_report(folder)
    if report_bytes(report) != (HERE / "diphthongs-v1.json").read_bytes():
        raise ValueError("diphthongs-v1.json: differs from the recomputed report")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?", default=ROOT / ".build/inventory-research")
    parser.add_argument("--movements", action="append", nargs="+", metavar="PAIR",
                        help="complete set of ordered base pairs, supplied once")
    args = parser.parse_args()
    if args.movements is not None and len(args.movements) != 1:
        parser.error("--movements may be supplied only once")
    try:
        report = verify(args.folder)
        if args.movements is not None:
            report = compare_movements(report, args.movements[0])
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    sys.stdout.buffer.write(report_bytes(report))


if __name__ == "__main__":
    main()
