"""Verify the reviewed C01 reference index offline."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
BASELINES = Path("docs/project/generator-baselines")
WALS_REVISION = "81298aa26d01fdc11b769bcc7fa87ad9e43d7ccd"
SAMPLES = {
    "C01": {
        ("comparison_id_namespace",): "Concepticon 3.5.0",
        ("membership_sources",): ["ids", "lingva", "lj"],
    },
    "SoundSources": {
        ("wals_revision",): WALS_REVISION,
        ("phoible_release",): "2.0",
    },
    "PhonologySources": {
        ("phonotacticon", "filename"): "Phonotacticon1_0.csv",
        ("phonotacticon", "version"): "1.0",
    },
    "GrammarSources": {
        ("attribution", "wals", "revision"): WALS_REVISION,
        ("attribution", "grambank", "revision"): "v1.0.3",
    },
}
CONCEPTICON_RELEASE = "https://github.com/concepticon/concepticon-data/releases/tag/v3.5.0"
CONCEPTICON_TABLES = "https://raw.githubusercontent.com/concepticon/concepticon-data/v3.5.0/concepticondata"
C01_SOURCES = {
    "concepticon": (
        "Concepticon 3.5.0", ".build/m3-sources/concepticon.tsv",
        CONCEPTICON_RELEASE, f"{CONCEPTICON_TABLES}/concepticon.tsv",
    ),
    "ids": (
        "IDS CLDF v4.4", ".build/m3-sources/ids.csv",
        "https://github.com/intercontinental-dictionary-series/ids/releases/tag/v4.4",
        "https://raw.githubusercontent.com/intercontinental-dictionary-series/ids/v4.4/cldf/parameters.csv",
    ),
    "key": (
        "Concepticon 3.5.0, Key-2016-1310", ".build/m3-sources/key.tsv",
        CONCEPTICON_RELEASE, f"{CONCEPTICON_TABLES}/conceptlists/Key-2016-1310.tsv",
    ),
    "lingva": (
        "fd47f7aa146de46d94c0a698a9a773d895a80c55", "data/common-concepts/concepts.tsv", None, None,
    ),
    "lj": (
        "Concepticon 3.5.0, Tadmor-2009-100", ".build/m3-sources/lj.tsv",
        CONCEPTICON_RELEASE, f"{CONCEPTICON_TABLES}/conceptlists/Tadmor-2009-100.tsv",
    ),
}
DEPENDENCIES = {
    "data/common-concepts/concepts.tsv",
    "data/common-concepts/sources.json",
    "docs/project/diphthong-inventory-research.py",
    "docs/project/morphology-research.py",
    "docs/project/category-selection-research.py",
    "docs/project/syntax-research.py",
}
PUBLIC_REFERENCES = {
    "step_1_settings": {"docs/project/generator-first-handoff.md", "docs/project/generator-calibration.md"},
    "step_2_3_trials": {
        "docs/project/generator-baselines/Step2/README.md",
        "docs/project/generator-baselines/Step3/README.md",
    },
    "author_overrides": {"docs/project/generator-calibration.md"},
    "public_regression": {
        "docs/project/generator-first-handoff.md",
        "docs/project/generator-baselines/Step1/README.md",
        "docs/project/generator-baselines/Step2/README.md",
        "docs/project/generator-baselines/Step3/README.md",
    },
}
RESERVED = {"authority": "lead", "visibility": "reserved", "included_in_index": False}


def unique_members(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON member {key!r}")
        result[key] = value
    return result


def require_mapping(mapping, keys, label):
    if not isinstance(mapping, dict) or set(mapping) != set(keys):
        raise ValueError(f"{label}: unexpected fields or identities")


def require_version(version, label):
    if type(version) is not int or version != 1:
        raise ValueError(f"{label}: expected version 1")


def require_sha256(value, label):
    if not isinstance(value, str) or re.fullmatch(r"[0-9a-f]{64}", value) is None:
        raise ValueError(f"{label}: invalid SHA-256 pin")


def pinned(root, relative, expected):
    require_sha256(expected, str(relative))
    path = root / relative
    if path.resolve() != path:
        raise ValueError(f"{relative}: expected a file at its indexed path")
    data = path.read_bytes()
    if hashlib.sha256(data).hexdigest() != expected:
        raise ValueError(f"{relative}: SHA-256 mismatch")
    return data


def check_context(root, context):
    require_mapping(context, {*PUBLIC_REFERENCES, "reserved_holdouts"}, "context")
    reserved = context["reserved_holdouts"]
    if reserved != RESERVED or reserved["included_in_index"] is not False:
        raise ValueError("reserved holdouts must stay outside the index")
    for group, paths in PUBLIC_REFERENCES.items():
        entry = context[group]
        require_mapping(entry, {"summary", "references"}, group)
        if not isinstance(entry["summary"], str) or not entry["summary"].strip():
            raise ValueError(f"{group}: missing summary")
        references = entry["references"]
        if not isinstance(references, list) or len(references) != len(paths) or set(references) != paths:
            raise ValueError(f"{group}: unexpected public references")
        for relative in references:
            if not (root / relative).is_file():
                raise ValueError(f"{relative}: missing public reference")


def check_c01_sources(manifest, dependencies):
    sources = manifest.get("sources")
    require_mapping(sources, C01_SOURCES, "C01 sources")
    identity_fields = ("release", "path", "release_url", "table_url")
    for key, expected in C01_SOURCES.items():
        source = sources[key]
        if not isinstance(source, dict) or tuple(source.get(field) for field in identity_fields) != expected:
            raise ValueError(f"C01: unexpected source identity for {key}")

    lingva_path = C01_SOURCES["lingva"][1]
    if sources["lingva"].get("sha256") != dependencies[lingva_path]:
        raise ValueError("C01: Lingva table pin disagrees with tracked dependencies")
    attribution_path = "data/common-concepts/sources.json"
    if manifest.get("attribution_index") != {"path": attribution_path, "sha256": dependencies[attribution_path]}:
        raise ValueError("C01: attribution index pin disagrees with tracked dependencies")


def check_source_identity(name, manifest, index):
    for fields, expected in SAMPLES[name].items():
        value = manifest
        for field in fields:
            value = value.get(field) if isinstance(value, dict) else None
        if value != expected:
            raise ValueError(f"{name}: unexpected source manifest identity ({'.'.join(fields)})")

    if name == "C01":
        check_c01_sources(manifest, index["tracked_dependencies"])
    if name == "PhonologySources":
        sound = index["samples"]["SoundSources"]
        if manifest.get("sound_sources") != {
            "sources-v1.json": sound["manifest_sha256"], "verify.py": sound["verifier_sha256"],
        }:
            raise ValueError(f"{name}: unexpected SoundSources dependency pins")
    if name == "GrammarSources":
        dependencies = index["tracked_dependencies"]
        if manifest.get("study_scripts") != {
            study: dependencies[f"docs/project/{study}-research.py"]
            for study in ("category-selection", "morphology", "syntax")
        }:
            raise ValueError(f"{name}: unexpected study dependency pins")


def check_metadata(root, index):
    require_mapping(index, {"version", "samples", "tracked_dependencies", "context"}, "index")
    require_version(index["version"], "index")
    require_mapping(index["samples"], SAMPLES, "sample index")
    require_mapping(index["tracked_dependencies"], DEPENDENCIES, "tracked dependencies")
    check_context(root, index["context"])
    for path, digest in sorted(index["tracked_dependencies"].items()):
        pinned(root, path, digest)

    for name in SAMPLES:
        entry = index["samples"][name]
        require_mapping(entry, {
            "version", "manifest_sha256", "guide_sha256", "verifier_sha256", "report_sha256",
            "sample", "missingness", "limitations", "attribution",
        }, name)
        require_version(entry["version"], name)
        for field in ("sample", "missingness", "limitations", "attribution"):
            if not isinstance(entry[field], str) or not entry[field].strip():
                raise ValueError(f"{name}: missing {field}")
        require_sha256(entry["report_sha256"], f"{name} report")
        folder = BASELINES / name
        raw = pinned(root, folder / "sources-v1.json", entry["manifest_sha256"])
        manifest = json.loads(raw, object_pairs_hook=unique_members)
        if not isinstance(manifest, dict):
            raise ValueError(f"{name}: unexpected source manifest identity")
        require_version(manifest.get("version"), f"{name} source manifest")
        check_source_identity(name, manifest, index)
        pinned(root, folder / "README.md", entry["guide_sha256"])
        pinned(root, folder / "verify.py", entry["verifier_sha256"])


def replay(root, name, expected):
    command = [sys.executable, "-B"]
    if sys.flags.optimize:
        command.append("-O")
    command.append(str(root / BASELINES / name / "verify.py"))
    result = subprocess.run(command, cwd=root, capture_output=True, check=False)
    if result.returncode:
        diagnostic = result.stderr.decode("utf-8", errors="replace").strip()
        raise ValueError(f"{name}: verifier failed (status {result.returncode}): {diagnostic}")
    if result.stderr:
        raise ValueError(f"{name}: verifier wrote unexpected stderr")
    digest = hashlib.sha256(result.stdout).hexdigest()
    if digest != expected:
        raise ValueError(f"{name}: report SHA-256 mismatch (found {digest})")
    return digest


def verify(root, index, metadata_only):
    root = root.resolve()
    check_metadata(root, index)
    results = []
    for name in SAMPLES:
        entry = index["samples"][name]
        item = {"sample": name, "version": entry["version"], "manifest_sha256": entry["manifest_sha256"]}
        if not metadata_only:
            item["report_sha256"] = replay(root, name, entry["report_sha256"])
        results.append(item)
    return {
        "index_version": index["version"],
        "mode": "metadata-only" if metadata_only else "empirical",
        "empirical_replay": not metadata_only,
        "samples": results,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--metadata-only", action="store_true", help="check tracked references and pins without replay")
    args = parser.parse_args()
    try:
        index = json.loads((HERE / "index-v1.json").read_bytes(), object_pairs_hook=unique_members)
        report = verify(ROOT, index, args.metadata_only)
    except (OSError, ValueError, TypeError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    print(json.dumps(report, sort_keys=True, indent=2))


if __name__ == "__main__":
    main()
