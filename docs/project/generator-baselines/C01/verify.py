"""Verify the frozen R61 comparison IDs and their source provenance offline."""

import argparse
from collections import Counter, defaultdict
import csv
import hashlib
import io
import json
from pathlib import Path
import re


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
MEMBERS = ("ids", "lingva", "lj")
CANONICAL_ID = r"[1-9][0-9]*"
ROW_KEY_PATTERNS = {
    "concepticon": CANONICAL_ID,
    "ids": r"[1-9][0-9]*-(?:0|[1-9][0-9]*)",
    "key": r"Key-2016-1310-[1-9][0-9]*",
    "lingva": r"m3-[0-9]{3,}",
    "lj": r"Tadmor-2009-100-[1-9][0-9]*",
}


def pinned_bytes(root, pin):
    path = root / pin["path"]
    data = path.read_bytes()
    actual = hashlib.sha256(data).hexdigest()
    if actual != pin["sha256"]:
        raise ValueError(f"{pin['path']}: SHA-256 mismatch (found {actual})")
    return data


def table(root, name, pin):
    data = pinned_bytes(root, pin)
    stream = io.StringIO(data.decode("utf-8-sig"), newline="")
    reader = csv.DictReader(stream, delimiter=pin["delimiter"], strict=True)
    fields = reader.fieldnames or []
    key_field = pin["row_key"]
    target_field = pin["comparison_id"]
    label_field = pin["prompt_label"]
    required = {key_field, target_field, label_field, *pin.get("link_fields", [])}
    if not required <= set(fields) or len(set(fields)) != len(fields) or "" in fields:
        raise ValueError(f"{name}: missing, empty or repeated column name")

    optional = "REPLACEMENT_ID" if name == "concepticon" and fields[-1] == "REPLACEMENT_ID" else None
    output = {}
    for row in reader:
        if None in row or any(value is None and field != optional for field, value in row.items()):
            raise ValueError(f"{name} line {reader.line_num}: unexpected row width")
        key = row[key_field]
        if not re.fullmatch(ROW_KEY_PATTERNS[name], key):
            raise ValueError(f"{name} line {reader.line_num}: invalid {key_field}")
        if key in output:
            raise ValueError(f"{name}: duplicate row key {key}")
        if not re.fullmatch(CANONICAL_ID, row[target_field]):
            raise ValueError(f"{name} {key}: missing or invalid comparison ID")
        if not row[label_field]:
            raise ValueError(f"{name} {key}: missing prompt label")
        output[key] = row
    return output


def targets(name, records, pin, registry):
    groups = defaultdict(list)
    for key, row in records.items():
        target = row[pin["comparison_id"]]
        groups[target].append(key)
        if name != "concepticon" and (target not in registry or registry[target]["REPLACEMENT_ID"]):
            raise ValueError(f"{name} {key}: comparison ID {target} is absent or retired")
        if "comparison_gloss" in pin and row[pin["comparison_gloss"]] != registry[target]["GLOSS"]:
            raise ValueError(f"{name} {key}: comparison gloss differs from Concepticon ID {target}")
    return groups


def registry_summary(registry):
    retired = 0
    omitted = 0
    for key, row in registry.items():
        replacement = row["REPLACEMENT_ID"]
        if replacement is None:
            omitted += 1
        if replacement:
            retired += 1
            if replacement not in registry or registry[replacement]["REPLACEMENT_ID"]:
                raise ValueError(f"concepticon {key}: replacement {replacement} is absent or retired")
    return {
        "active_ids": len(registry) - retired,
        "retired_ids": retired,
        "omitted_replacement_fields": omitted,
    }


def ids_key_summary(ids, key_rows):
    by_ids_key = {}
    for row_key, row in key_rows.items():
        ids_key = row["IDS_ID"]
        if ids_key in by_ids_key:
            raise ValueError(f"key {row_key}: duplicate IDS_ID {ids_key}")
        by_ids_key[ids_key] = row

    without_key = sorted(ids.keys() - by_ids_key.keys())
    without_ids = sorted(by_ids_key.keys() - ids.keys())
    if without_key or without_ids:
        raise ValueError(f"IDS/Key join gaps: without Key {without_key}, without IDS {without_ids}")
    for ids_key, row in ids.items():
        counterpart = by_ids_key[ids_key]
        if row["Concepticon_ID"] != counterpart["CONCEPTICON_ID"]:
            raise ValueError(f"IDS/Key mapping disagreement at {ids_key}")
        if row["Name"] != counterpart["ENGLISH"]:
            raise ValueError(f"IDS/Key prompt label disagreement at {ids_key}")
    return {"matched_rows": len(ids), "without_key": len(without_key), "without_ids": len(without_ids)}


def lingva_summary(tables, sources):
    selected = set()
    counts = Counter()
    for key, row in tables["lingva"].items():
        name, entry = row["source"], row["entry"]
        if name not in ("ids", "lj") or entry not in tables[name]:
            raise ValueError(f"lingva {key}: absent upstream row {name}/{entry}")
        if (name, entry) in selected:
            raise ValueError(f"lingva {key}: duplicate upstream row {name}/{entry}")
        selected.add((name, entry))
        target = sources[name]["comparison_id"]
        if row["concepticon_id"] != tables[name][entry][target]:
            raise ValueError(f"lingva {key}: comparison ID disagrees with {name}/{entry}")
        counts[name] += 1
    return dict(counts)


def membership_summary(groups, tables, sources):
    by_id = defaultdict(list)
    labels = defaultdict(list)
    for name in MEMBERS:
        pin = sources[name]
        for target in groups[name]:
            by_id[target].append(name)
        for row in tables[name].values():
            labels[row[pin["prompt_label"]]].append(row[pin["comparison_id"]])

    canonical_ids = "".join(f"{key}\n" for key in sorted(by_id, key=int))
    repeated_labels = [values for values in labels.values() if len(values) > 1]
    return {
        "count": len(by_id),
        "sha256": hashlib.sha256(canonical_ids.encode("ascii")).hexdigest(),
        "membership_profiles": dict(Counter("+".join(names) for names in by_id.values())),
        "repeated_exact_label_groups": len(repeated_labels),
        "repeated_exact_label_groups_with_distinct_ids": sum(len(set(values)) > 1 for values in repeated_labels),
    }


def provenance_summary(tables):
    digest = hashlib.sha256()
    for name, records in sorted(tables.items()):
        for key, row in sorted(records.items()):
            record = json.dumps([name, key, row], sort_keys=True, ensure_ascii=False, separators=(",", ":"))
            digest.update((record + "\n").encode("utf-8"))
    return {"rows": sum(map(len, tables.values())), "sha256": digest.hexdigest()}


def inspect(root, manifest):
    sources = manifest["sources"]
    if (
        manifest["version"] != 1
        or manifest["comparison_id_namespace"] != "Concepticon 3.5.0"
        or manifest["membership_sources"] != list(MEMBERS)
        or set(sources) != set(ROW_KEY_PATTERNS)
    ):
        raise ValueError("unexpected source manifest version or source identities")
    attribution = json.loads(pinned_bytes(root, manifest["attribution_index"]))
    for name, pin in sources.items():
        if not set(pin.get("attribution_keys", [])) <= attribution.keys():
            raise ValueError(f"{name}: unknown attribution key")
    tables = {name: table(root, name, pin) for name, pin in sorted(sources.items())}
    registry = tables["concepticon"]
    registry_counts = registry_summary(registry)
    groups = {name: targets(name, rows, sources[name], registry) for name, rows in tables.items()}
    return {
        "comparison_ids": membership_summary(groups, tables, sources),
        "ids_key_crosswalk": ids_key_summary(tables["ids"], tables["key"]),
        "lingva_source_rows": lingva_summary(tables, sources),
        "provenance": provenance_summary(tables),
        "registry": registry_counts,
        "sources": {
            name: {
                "rows": len(tables[name]),
                "distinct_comparison_ids": len(group),
                "missing_comparison_ids": len(group.get("", [])),
                "repeated_comparison_ids": {key: sorted(keys) for key, keys in group.items() if len(keys) > 1},
            }
            for name, group in groups.items()
        },
    }


def require_expected(actual, expected, path="expected"):
    if isinstance(actual, dict) and isinstance(expected, dict):
        if actual.keys() != expected.keys():
            raise ValueError(f"{path}: different keys")
        for key in sorted(actual):
            require_expected(actual[key], expected[key], f"{path}.{key}")
    elif actual != expected:
        raise ValueError(f"{path}: expected {expected!r}, found {actual!r}")


def verify(root, manifest):
    actual = inspect(root, manifest)
    require_expected(actual, manifest["expected"])
    return actual


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT, help="checkout with the pinned input paths")
    args = parser.parse_args()
    try:
        manifest = json.loads((HERE / "sources-v1.json").read_text(encoding="utf-8"))
        report = verify(args.root, manifest)
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    print(json.dumps(report, sort_keys=True, indent=2))


if __name__ == "__main__":
    main()
