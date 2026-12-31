"""Reproduce the exact comparison-ID applicability audit from pinned local sources."""

import argparse
import csv
import hashlib
import io
import json
import re
import runpy
import sys
import zipfile
from collections import Counter, defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
BASELINES = Path("docs/project/generator-baselines")
RESULT = BASELINES / "ApplicabilityEvidence/results-v1.json"
C01_PINS = {
    "sources-v1.json": "169a5becfb812932a66e8faf91634d5ce2f1bf34a0f1eedb6021c4d1058e9427",
    "verify.py": "226be39eb7bc77f9f40dea540990f2b499255012c0118d43f5fcb6347a058d4c",
}
WOLD_ARCHIVE = ".build/morphology-research/wold.zip"
WOLD_ARCHIVE_SHA256 = "d0349d227c58bd86dbdc11d773553f4d9013bd657a948799230de2650422d704"
WOLD_TABLES = {
    "forms": ("a2179913f05b19d66b5ba0ed90a1f253dcf0f91c0ea5e6bdf3d4b4e315bc3084",
              {"ID", "Parameter_ID", "Language_ID", "Word_ID", "Form", "salience"}),
    "languages": ("acec1a4778939e2ffb933bf22763446d3376c276851837b5297a1e032b5a38a3", {"ID"}),
    "parameters": ("bf8b7935da08662353fd4d21e61f44b7b575686cc62d477cfaf7fb89083f1ebc",
                   {"ID", "Concepticon_ID", "Core_list"}),
}
ASSESSMENTS = {
    "": "blank",
    "no information": "no_information",
    "not applicable": "not_applicable",
    "not present": "absent",
    "present in pre-contact environment": "pre_contact",
    "present only since contact": "since_contact",
}
PRESENCE = {"pre_contact", "since_contact", "absent"}
FISHING = ("3-650", "3-652", "3-653", "3-654", "8-960", "20-510",
           "20-520", "20-530", "20-540", "20-550", "20-560")
CANNON = "3203"
HUP = {"615", "936", "938", "1647"}


def checked(data, expected, label):
    if hashlib.sha256(data).hexdigest() != expected:
        raise ValueError(f"{label}: SHA-256 mismatch")
    return data


def comparison_ids(tables, sources, members):
    """Index prompt identities within each source namespace."""
    by_id = defaultdict(lambda: defaultdict(list))
    for source in members:
        for prompt_id, row in tables[source].items():
            by_id[row[sources[source]["comparison_id"]]][source].append(prompt_id)

    for prompt_id, row in tables["key"].items():
        target = row[sources["key"]["comparison_id"]]
        if target not in by_id:
            raise ValueError(f"Key prompt {prompt_id}: outside comparison membership")
        by_id[target]["key"].append(prompt_id)

    return {target: {source: sorted(prompts) for source, prompts in by_source.items()}
            for target, by_source in by_id.items()}


def load_c01(root):
    paths = {name: root / BASELINES / "C01" / name for name in C01_PINS}
    pinned = {name: checked(path.read_bytes(), C01_PINS[name], str(path))
              for name, path in paths.items()}
    manifest = json.loads(pinned["sources-v1.json"])
    c01 = runpy.run_path(str(paths["verify.py"]))
    summary = c01["verify"](root, manifest)
    sources = manifest["sources"]
    tables = {name: c01["table"](root, name, pin) for name, pin in sources.items()}
    by_id = comparison_ids(tables, sources, manifest["membership_sources"])
    canonical = "".join(f"{key}\n" for key in sorted(by_id, key=int)).encode("ascii")
    checked(canonical, summary["comparison_ids"]["sha256"], "C01 comparison ID set")
    return by_id, tables["concepticon"], tables["ids"], summary


def wold_rows(archive, name):
    digest, required = WOLD_TABLES[name]
    member = f"wold-4.2/cldf/{name}.csv"
    raw = checked(archive.read(member), digest, member)
    stream = io.StringIO(raw.decode("utf-8-sig"), newline="")
    reader = csv.DictReader(stream, strict=True)
    fields = reader.fieldnames or []
    if not required <= set(fields) or len(set(fields)) != len(fields):
        raise ValueError(f"WOLD {name}: missing or duplicate columns")
    seen = set()
    for row in reader:
        key = row["ID"]
        if None in row or None in row.values() or not key or key in seen:
            raise ValueError(f"WOLD {name} line {reader.line_num}: invalid width or record ID")
        seen.add(key)
        yield row


def matched_forms(rows, prompts, vocabularies):
    for row in rows:
        prompt = row["Parameter_ID"]
        if prompt not in prompts:
            continue
        vocabulary, word = row["Language_ID"], row["Word_ID"]
        if vocabulary not in vocabularies or not word or not row["Form"]:
            raise ValueError(f"WOLD form {row['ID']}: missing vocabulary, word ID or form")
        if row["salience"] not in ASSESSMENTS:
            raise ValueError(f"WOLD form {row['ID']}: unknown salience")
        yield prompt, vocabulary, word, ASSESSMENTS[row["salience"]], row["ID"]


def overlap_index(catalogue, prompts, forms):
    matches = defaultdict(dict)
    for prompt, concept in prompts.items():
        matches[concept][prompt] = 0

    records = defaultdict(Counter)
    word_pairs = defaultdict(set)
    prompt_vocabs = defaultdict(set)
    presence = defaultdict(lambda: defaultdict(set))
    absent_meanings = set()
    absent_words = set()
    hup_rows = {}
    for prompt, vocabulary, word, assessment, form in forms:
        concept = prompts[prompt]
        matches[concept][prompt] += 1
        records[concept][assessment] += 1
        word_pairs[concept].add((vocabulary, word))
        prompt_vocabs[prompt].add(vocabulary)
        states = presence[concept][vocabulary]
        if assessment in PRESENCE:
            states.add(assessment)
        if assessment == "absent":
            absent_meanings.add((vocabulary, concept))
            absent_words.add((vocabulary, word))
            if vocabulary == "Hup" and concept in HUP:
                hup_rows[form] = {"comparison_id": concept, "word_id": word}

    index = {}
    coverage = Counter()
    total_records = Counter({name: 0 for name in ASSESSMENTS.values()})
    three_way = []
    vocabularies = set()
    for concept, source_prompts in catalogue.items():
        prompt_counts = matches.get(concept, {})
        statuses = presence.get(concept, {})
        counted = records.get(concept, {})
        witnesses = Counter(next(iter(states)) for states in statuses.values() if len(states) == 1)
        if PRESENCE <= witnesses.keys():
            three_way.append(concept)
        disposition = ("matched_forms" if counted
                       else "matched_prompt_without_forms" if prompt_counts
                       else "no_matched_core_prompt")
        index[concept] = {
            "source_prompt_ids": source_prompts,
            "wold_core_prompt_form_counts": prompt_counts,
            "wold_overlap": disposition,
            "form_records_by_assessment": dict(counted),
            "vocabularies_with_forms": len(statuses),
            "vocabulary_prompt_pairs": sum(len(prompt_vocabs.get(p, ())) for p in prompt_counts),
            "vocabulary_word_pairs": len(word_pairs.get(concept, ())),
            "uncontested_presence_vocabularies": dict(witnesses),
            "conflicting_presence_vocabularies": sum(len(states) > 1 for states in statuses.values()),
        }
        total_records.update(counted)
        coverage[disposition] += 1
        vocabularies.update(statuses)

    absence = {
        "form_records": total_records["absent"],
        "vocabularies": len({v for v, _ in absent_meanings}),
        "comparison_ids": len({i for _, i in absent_meanings}),
        "vocabulary_meaning_pairs": len(absent_meanings),
        "vocabulary_word_pairs": len(absent_words),
    }
    summary = {
        "comparison_id_coverage": {status: coverage[status] for status in (
            "matched_forms", "matched_prompt_without_forms", "no_matched_core_prompt")},
        "matched_core_prompts": len(prompts),
        "matched_core_prompts_without_forms": sum(
            count == 0 for counts in matches.values() for count in counts.values()
        ),
        "matched_form_records": sum(total_records.values()),
        "form_records_by_assessment": dict(total_records),
        "vocabularies_with_forms": len(vocabularies),
        "vocabulary_meaning_pairs": sum(map(len, presence.values())),
        "vocabulary_prompt_pairs": sum(map(len, prompt_vocabs.values())),
        "vocabulary_word_pairs": len(set().union(*word_pairs.values())),
        "vocabulary_meaning_pairs_with_conflicting_presence": sum(
            entry["conflicting_presence_vocabularies"] for entry in index.values()
        ),
        "comparison_ids_with_all_three_uncontested_presence_states": sorted(three_way, key=int),
        "explicit_absence": absence,
    }
    return index, summary, hup_rows


def fishing_control(catalogue, registry, ids):
    field = {target: registry[target]["SEMANTICFIELD"] for target in catalogue}
    prompts = {prompt: ids[prompt]["Concepticon_ID"] for prompt in FISHING}
    touched = {field[target] for target in prompts.values()}
    counts = Counter(value for value in field.values() if value in touched)
    return {
        "catalogue_field_count": len(set(field.values())),
        "modern_world_comparison_ids": sorted(target for target, value in field.items()
                                              if value == "Modern world"),
        "selected_ids_prompts": prompts,
        "distinct_selected_comparison_ids": len(set(prompts.values())),
        "comparison_ids_by_touched_field": dict(counts),
        "comparison_ids_in_touched_fields": sum(counts.values()),
        "cannon_or_gun_control": {
            "comparison_id": CANNON,
            "in_touched_field": field[CANNON] in touched,
            "from_selected_prompt": CANNON in prompts.values(),
        },
    }


def build_report(root):
    catalogue, registry, ids, c01 = load_c01(root)
    raw = checked((root / WOLD_ARCHIVE).read_bytes(), WOLD_ARCHIVE_SHA256, WOLD_ARCHIVE)
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        vocabularies = {row["ID"] for row in wold_rows(archive, "languages")}
        core = {row["ID"]: row["Concepticon_ID"] for row in wold_rows(archive, "parameters")
                if row["Core_list"] == "yes"}
        prompts = {prompt: target for prompt, target in core.items() if target in catalogue}
        index, summary, hup_rows = overlap_index(
            catalogue, prompts, matched_forms(wold_rows(archive, "forms"), prompts, vocabularies)
        )
    summary["wold_core_prompt_coverage"] = {
        "matched_c01": len(prompts),
        "mapped_outside_c01": sum(bool(target) for target in core.values()) - len(prompts),
        "missing_comparison_id": sum(not target for target in core.values()),
        "total": len(core),
    }
    return {
        "version": 1,
        "comparison_id_namespace": "Concepticon 3.5.0",
        "sources": {
            "c01": {
                "baseline": str(BASELINES / "C01"),
                "comparison_ids": c01["comparison_ids"]["count"],
                "comparison_ids_sha256": c01["comparison_ids"]["sha256"],
                "provenance_sha256": c01["provenance"]["sha256"],
                "files_sha256": C01_PINS,
            },
            "wold": {
                "release": "WOLD 4.2",
                "release_url": "https://github.com/lexibank/wold/tree/v4.2/cldf",
                "archive_path": WOLD_ARCHIVE,
                "archive_sha256": WOLD_ARCHIVE_SHA256,
                "tables_sha256": {name: pin[0] for name, pin in WOLD_TABLES.items()},
                "selection": {"core_list": "yes", "comparison": "exact Concepticon_ID"},
            },
        },
        "summary": summary,
        "controls": {
            "fishing_fields": fishing_control(catalogue, registry, ids),
            "hup_explicit_absence": {"vocabulary_id": "Hup", "form_ids": hup_rows},
        },
        "comparisons": index,
    }


def report_bytes(report):
    return (json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def query(report, comparison_id):
    evidence = report["comparisons"].get(comparison_id)
    return {
        "comparison_id": comparison_id,
        "comparison_id_namespace": report["comparison_id_namespace"],
        "version": report["version"],
        "in_c01": evidence is not None,
        **({"evidence": evidence} if evidence is not None else {}),
    }


def canonical_id(arg):
    if not re.fullmatch(r"[1-9][0-9]*", arg):
        raise argparse.ArgumentTypeError("expected a canonical positive decimal Concepticon ID")
    return arg


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--root", type=Path, default=ROOT, help="checkout with the pinned inputs")
    parser.add_argument("--id", type=canonical_id, action="append", help="one exact comparison ID")
    args = parser.parse_args()
    if args.id and len(args.id) != 1:
        parser.error("--id may only be supplied once")

    try:
        report = build_report(args.root)
        data = report_bytes(report)
        if (args.root / RESULT).read_bytes() != data:
            raise ValueError(f"{RESULT}: differs from verified source replay")
    except (OSError, ValueError, KeyError, csv.Error, zipfile.BadZipFile) as error:
        print(f"applicability: {error}", file=sys.stderr)
        return 1
    sys.stdout.buffer.write(report_bytes(query(report, args.id[0])) if args.id else data)
    return 0


if __name__ == "__main__":
    sys.exit(main())
