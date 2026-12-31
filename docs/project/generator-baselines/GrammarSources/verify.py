"""Verify the frozen observation frames of the three grammar studies."""

import argparse
from collections import Counter
from contextlib import redirect_stdout
import csv
import hashlib
import io
import json
from pathlib import Path
import runpy


HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1]
ROOT = HERE.parents[3]
STUDIES = {
    "morphology": ("morphology-research.py", ("audit_grammar",)),
    "category-selection": ("category-selection-research.py", ("audit_wals", "audit_grambank")),
    "syntax": ("syntax-research.py", ("wals", "grambank")),
}
SOURCES = ("wals", "grambank")
VALUE_FIELDS = {"ID", "Language_ID", "Parameter_ID", "Value", "Code_ID"}


def bytes_digest(data):
    return hashlib.sha256(data).hexdigest()


def json_digest(value):
    return bytes_digest(json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8"))


def record_digest(rows):
    digest = hashlib.sha256()
    for row in rows:
        digest.update((json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8"))
    return digest.hexdigest()


def records(root, pin, required):
    path = root / pin["path"]
    with path.open("rb") as stream:
        digest = hashlib.sha256()
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
        if digest.hexdigest() != pin["sha256"]:
            raise ValueError(f"{pin['path']}: SHA-256 mismatch (found {digest.hexdigest()})")
        stream.seek(0)
        with io.TextIOWrapper(stream, encoding="utf-8-sig", newline="") as text:
            reader = csv.DictReader(text, strict=True)
            fields = reader.fieldnames or []
            if not required <= set(fields) or "" in fields or len(fields) != len(set(fields)):
                raise ValueError(f"{pin['path']}: missing, empty or repeated column name")
            for row in reader:
                if None in row or None in row.values():
                    raise ValueError(f"{pin['path']} line {reader.line_num}: unexpected row width")
                yield row


def language_registry(root, pin, source):
    family_fields = {"Family"} if source == "wals" else {"Family_level_ID", "Language_level_ID"}
    registry = {}
    for row in records(root, pin, {"ID", *family_fields}):
        key = row["ID"]
        if not key or key in registry:
            raise ValueError(f"{source}: missing or duplicate language ID {key!r}")
        registry[key] = row
    return registry


def family_assignment(source, row):
    if source == "wals":
        return "Family", row["Family"]
    if row["Family_level_ID"]:
        return "Family_level_ID", row["Family_level_ID"]
    return "Language_level_ID", row["Language_level_ID"]


def selected_records(root, pin, source, registry, features):
    table = {feature: {} for feature in features}
    identifiers = set()
    provenance = []
    for row in records(root, pin, VALUE_FIELDS):
        feature, language = row["Parameter_ID"], row["Language_ID"]
        if feature not in table:
            continue
        key, value, code = row["ID"], row["Value"], row["Code_ID"]
        if not key or key in identifiers or language in table[feature]:
            raise ValueError(f"{source}: missing ID or duplicate selected observation at {language}/{feature}")
        if language not in registry:
            raise ValueError(f"{source}: unknown language ID {language!r} at {key}")
        if source == "grambank" and value == "?":
            valid = code == ""
        else:
            allowed = value in {"0", "1"} if source == "grambank" else value.isascii() and value.isdecimal()
            valid = allowed and code == f"{feature}-{value}"
        if not valid:
            raise ValueError(f"{source}: invalid value or code at {language}/{feature}: {value!r}/{code!r}")
        identifiers.add(key)
        table[feature][language] = value
        provenance.append([source, feature, language, sorted(row.items())])
    if empty := sorted(key for key, values in table.items() if not values):
        raise ValueError(f"{source}: no observations for {', '.join(empty)}")
    return table, record_digest(sorted(provenance))


def feature_summary(table, registry):
    summaries = {}
    for feature, values in table.items():
        counts = Counter(values.values())
        outcome = {
            "observed": len(values),
            "missing_from_registry": len(registry) - len(values),
            "codes": dict(counts),
        }
        if feature.startswith("GB"):
            outcome.update(uncertain=counts["?"], explicit_absence=counts["0"], present=counts["1"])
        summaries[feature] = outcome
    return summaries


class StudyTrace:
    """Observe the released selectors and comparisons while supplying verified input rows."""

    def __init__(self, root, pins, registries, original):
        self.root = root
        self.pins = pins
        self.registries = registries
        self.original = original
        self.tables = {}
        self.source = None
        self.selections = {}
        self.joins = {}
        self.holdouts = []
        self.output = io.StringIO()

    def observations(self, path, _released_digest, features):
        source = self.role(path, "values")
        self.source = source
        registry = self.registries[source]
        table, signature = selected_records(self.root, self.pins[source]["values"], source, registry, features)
        self.tables[source] = table
        ids = sorted(set().union(*(feature.keys() for feature in table.values())))
        families = [[source, key, *family_assignment(source, registry[key])] for key in ids]
        self.selections[source] = {
            "languages": len(ids),
            "observations": sum(map(len, table.values())),
            "features": feature_summary(table, registry),
            "family_groups": len({row[3] for row in families if row[3]}),
            "fallback_languages": sum(row[2] == "Language_level_ID" for row in families),
            "selection_sha256": signature,
            "family_assignments_sha256": record_digest(families),
        }
        return table

    def role(self, path, kind):
        for source in SOURCES:
            if path.name == Path(self.pins[source][kind]["path"]).name:
                return source
        raise ValueError(f"unrecognized released {kind} input {path.name}")

    def read(self, path, _released_digest):
        return iter(self.registries[self.role(path, "languages")].values())

    def checked(self, data, _released_digest):
        # The morphology grammar audit reads its WALS registry as bytes.
        if bytes_digest(data) != self.pins["wals"]["languages"]["sha256"]:
            raise ValueError("morphology WALS language registry changed")
        return iter(self.registries["wals"].values())

    def record_join(self, keys, sample):
        nested = self.joins.setdefault(self.source, {})
        known = [row for row in sample.values() if "?" not in row]
        nested[" ".join(keys)] = {
            "observed": len(sample),
            "known": len(known),
            "uncertain": len(sample) - len(known),
            "known_code_profiles": dict(Counter("/".join(row) for row in known)),
            "observation_sha256": record_digest(
                [self.source, key, sample[key]] for key in sorted(sample)
            ),
        }

    def join(self, table, *keys):
        sample = self.original["join"](table, *keys)
        self.record_join(keys, sample)
        return sample

    def joined(self, table, *keys):
        sample = dict(self.original["joined"](table, *keys))
        self.record_join(keys, sample)
        if keys == ("33A", "69A"):
            directional = {key: (noun, int(verb == "2")) for key, (noun, verb) in sample.items()
                           if {noun, verb} <= {"1", "2"}}
            self.record_holdout("33A to 69A, scalar loss", directional)
        return iter(sample.items())

    def record_holdout(self, label, sample):
        registry = self.registries[self.source]
        assignments = [(key, family_assignment(self.source, registry[key]), sample[key]) for key in sorted(sample)]
        if any(not group for _, (_, group), _ in assignments):
            raise ValueError(f"{self.source}: missing holdout family in {label}")
        self.holdouts.append({
            "source": self.source,
            "comparison": label,
            "eligible_rows": len(assignments),
            "families": len({group for _, (_, group), _ in assignments}),
            "fallback_languages": sum(kind == "Language_level_ID" for _, (kind, _), _ in assignments),
            "eligible_groups_sha256": record_digest(
                [self.source, key, kind, group] for key, (kind, group), _ in assignments
            ),
            "sample_sha256": record_digest(
                [self.source, key, kind, group, pair] for key, (kind, group), pair in assignments
            ),
        })

    def compare(self, sample, families):
        registry = self.registries[self.source]
        if any(families[key] != family_assignment(self.source, registry[key])[1] for key in sample):
            raise ValueError(f"{self.source}: published holdout family disagrees with source")
        label = self.output.getvalue().rsplit("\n", 1)[-1].strip()
        self.record_holdout(label, sample)
        self.original["compare"](sample, families)


def run_study(root, pins, registries, name, pin):
    filename, entrypoints = STUDIES[name]
    path = PROJECT / filename
    if pin != bytes_digest(path.read_bytes()):
        raise ValueError(f"{filename}: released research script SHA-256 mismatch")
    original = runpy.run_path(str(path))
    trace = StudyTrace(root, pins, registries, original)
    # Substitute byte-checked trace readers inside this private execution namespace.
    # The retained functions still supply the released selectors and scores.
    namespace = original[entrypoints[0]].__globals__
    for key in ("observations", "read", "checked", "join", "joined", "compare"):
        if key in namespace:
            namespace[key] = getattr(trace, key)
    namespace["WALS"] = root / Path(pins["wals"]["languages"]["path"]).parent
    with redirect_stdout(trace.output):
        for entrypoint in entrypoints:
            original[entrypoint]()
    return trace, {
        "selections": trace.selections,
        "joins": trace.joins,
        "holdouts": trace.holdouts,
        "published_audit_stdout_sha256": bytes_digest(trace.output.getvalue().encode("utf-8")),
    }


def inspect(root, manifest):
    if manifest["version"] != 1 or set(manifest["inputs"]) != set(SOURCES) or set(manifest["study_scripts"]) != set(STUDIES):
        raise ValueError("unexpected grammar source manifest version or identities")
    pins = manifest["inputs"]
    registries = {source: language_registry(root, pins[source]["languages"], source) for source in SOURCES}
    union = {source: {} for source in SOURCES}
    reports = {}
    for name in STUDIES:
        trace, reports[name] = run_study(root, pins, registries, name, manifest["study_scripts"][name])
        for source, table in trace.tables.items():
            union[source].update(table)
    totals = {}
    for source, table in union.items():
        registry = registries[source]
        ids = set().union(*(sample.keys() for sample in table.values()))
        assignments = [family_assignment(source, registry[key]) for key in ids]
        counts = Counter(value for sample in table.values() for value in sample.values())
        totals[source] = {
            "registry_languages": len(registry), "selected_features": len(table), "selected_languages": len(ids),
            "observations": sum(counts.values()), "missing_registry_cells": len(registry) * len(table) - sum(counts.values()),
            "families": len({family for _, family in assignments if family}),
            "fallback_languages": sum(kind == "Language_level_ID" for kind, _ in assignments),
        }
        if source == "grambank":
            totals[source].update(uncertain=counts["?"], explicit_absence=counts["0"], present=counts["1"])
    return {"selected_union": totals, "studies": reports}


def signatures(report):
    return {
        "selected_union": report["selected_union"],
        "studies": {
            name: {
                "selection_sha256": {src: data["selection_sha256"] for src, data in study["selections"].items()},
                "family_assignments_sha256": {src: data["family_assignments_sha256"] for src, data in study["selections"].items()},
                "join_samples_sha256": json_digest(study["joins"]),
                "holdouts_sha256": json_digest(study["holdouts"]),
                "published_audit_stdout_sha256": study["published_audit_stdout_sha256"],
                "summary_sha256": json_digest(study),
            }
            for name, study in report["studies"].items()
        },
    }


def require_expected(actual, expected, path="expected"):
    if isinstance(actual, dict) and isinstance(expected, dict):
        if actual.keys() != expected.keys():
            raise ValueError(f"{path}: different keys")
        for key in actual:
            require_expected(actual[key], expected[key], f"{path}.{key}")
    elif actual != expected:
        raise ValueError(f"{path}: expected {expected!r}, found {actual!r}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT, help="checkout with original local cache paths")
    args = parser.parse_args()
    try:
        manifest = json.loads((HERE / "sources-v1.json").read_text(encoding="utf-8"))
        report = inspect(args.root, manifest)
        require_expected(signatures(report), manifest["expected"])
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    print(json.dumps(report, sort_keys=True, indent=2))


if __name__ == "__main__":
    main()
