"""Reproduce the WOLD lexical formation counts and exact prompt-cell shares."""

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
from fractions import Fraction
from pathlib import Path
from typing import NamedTuple

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
BASELINES = Path("docs/project/generator-baselines")
RESULT = BASELINES / "FormationEvidence/formation-v1.json"
APPLICABILITY = BASELINES / "ApplicabilityEvidence"
APPLICABILITY_PINS = {
    "applicability.py": "2d084a484914529ee6506c30552aa82df9694b9f63ebfef5e1cd9a9beb440093",
    "results-v1.json": "9a06edb359f1dbc91bf92046defb3a8724994525cc192d07df563b7f05039105",
}
# Preserve the source's whole-expression analysis. A blank is separate from all five labels.
ANALYSIS = {
    "unanalyzable": "unanalyzed",
    "semi-analyzable": "partly_analyzable",
    "analyzable derived": "derived",
    "analyzable compound": "compound",
    "analyzable phrasal": "phrase",
    "": "unknown",
}
KNOWN = tuple(label for label in ANALYSIS.values() if label != "unknown")
NO_BORROWING_EVIDENCE = "5. no evidence for borrowing"
SELECTED_PROMPTS = ("1-81", "1-88", "20-51", "17-27", "5-44", "5-45", "6-41")
SELECTED_CELLS = (
    ("Japanese", "1-88"),
    ("Malagasy", "20-51"),
    ("Japanese", "20-51"),
    ("Indonesian", "1-81"),
    ("Romanian", "1-88"),
    ("Mapudungun", "6-41"),
)
PROMPT = re.compile(r"[1-9][0-9]*(?:-[0-9]+)?")


class Observation(NamedTuple):
    vocabulary: str
    prompt: str
    word: str
    analysis: str
    borrowing: str


def digest(data):
    return hashlib.sha256(data).hexdigest()


def report_bytes(data):
    return (json.dumps(data, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def pinned(root, path, sha256):
    content = (root / path).read_bytes()
    if digest(content) != sha256:
        raise ValueError(f"{path}: SHA-256 mismatch")
    return content


def observations(records, parameters, vocabularies):
    identity = {}
    seen = set()
    for row in records:
        vocab, prompt, word = row["Language_ID"], row["Parameter_ID"], row["Word_ID"]
        if vocab not in vocabularies or prompt not in parameters or not word or not row["Form"]:
            raise ValueError(f"WOLD form {row['ID']}: missing vocabulary, prompt, word ID or form")
        raw_analysis, borrowing = row["Analyzability"], row["Borrowed"]
        if raw_analysis not in ANALYSIS:
            raise ValueError(f"WOLD form {row['ID']}: unknown analysis label")
        code = (raw_analysis, borrowing)
        if identity.setdefault((vocab, word), code) != code:
            raise ValueError(f"WOLD form {row['ID']}: conflicting vocabulary-word analysis or borrowing code")
        key = (vocab, prompt, word)
        if key in seen:
            raise ValueError(f"WOLD form {row['ID']}: duplicate vocabulary-prompt-word")
        seen.add(key)
        yield Observation(vocab, prompt, word, ANALYSIS[raw_analysis], borrowing)


def denominators(records, joined):
    vocabulary_prompts = {(row.vocabulary, row.prompt) for row in records}
    supported_prompts = {prompt for _, prompt in vocabulary_prompts}
    vocabulary_comparisons = {(vocab, joined[prompt]) for vocab, prompt in vocabulary_prompts if prompt in joined}
    return {
        "word_prompt_records": len(records),
        "vocabulary_word_pairs": len({(row.vocabulary, row.word) for row in records}),
        "source_prompts_with_records": len(supported_prompts),
        "vocabulary_prompt_pairs": len(vocabulary_prompts),
        "c01_comparison_ids_with_records": len({concept for _, concept in vocabulary_comparisons}),
        "vocabulary_comparison_pairs": len(vocabulary_comparisons),
        "vocabularies_with_records": len({vocab for vocab, _ in vocabulary_prompts}),
    }


def label_counts(records):
    counts = Counter(row.analysis for row in records)
    return {label: counts[label] for label in ANALYSIS.values()}


def known_shares(records):
    """Both denominators use only eligible records with one of the five known labels."""
    counts = Counter(row.analysis for row in records)
    cells = defaultdict(Counter)
    for row in records:
        cells[row.vocabulary, row.prompt][row.analysis] += 1
    if not cells:
        return {"support": "no_eligible_cells", "word_count_shares": None, "equal_cell_shares": None}
    weights = {label: Fraction(0) for label in KNOWN}
    for counts_by_cell in cells.values():
        n = sum(counts_by_cell.values())
        for label, count in counts_by_cell.items():
            weights[label] += Fraction(count, n)
    return {
        "support": "observed_cells",
        "word_count_shares": {label: str(Fraction(counts[label], len(records))) for label in KNOWN},
        "equal_cell_shares": {label: str(weights[label] / len(cells)) for label in KNOWN},
    }


def summarize(records, joined):
    known = [row for row in records if row.analysis != "unknown"]
    strict = [row for row in known if row.borrowing == NO_BORROWING_EVIDENCE]
    return {
        "all_recorded": {"denominators": denominators(records, joined), "analysis_counts": label_counts(records)},
        "known_analysis": {
            "denominators": denominators(known, joined), "analysis_counts": label_counts(known),
            **known_shares(known),
        },
        "no_borrowing_evidence": {
            "denominators": denominators(strict, joined), "analysis_counts": label_counts(strict),
            **known_shares(strict),
        },
    }


def check_overlap(catalogue, parameters, records, reviewed):
    # The published morphology filter matches all exact C01 IDs in the parameter table.
    # In v4.2 they all belong to the core list used in the applicability baseline.
    joined = {key: row["Concepticon_ID"] for key, row in parameters.items()
              if row["Concepticon_ID"] in catalogue}
    if any(parameters[key]["Core_list"] != "yes" for key in joined):
        raise ValueError("WOLD exact C01 overlap no longer agrees with core-list scope")
    counts = Counter(row.prompt for row in records)
    reconstructed = {key: {} for key in catalogue}
    for prompt, concept in joined.items():
        reconstructed[concept][prompt] = counts[prompt]
    for key, mapping in reconstructed.items():
        if mapping != reviewed[key]["wold_core_prompt_form_counts"]:
            raise ValueError(f"C01 comparison {key}: prompt identity or form count differs from applicability")
    return joined, reconstructed


def build_report(root):
    paths = {name: APPLICABILITY / name for name in APPLICABILITY_PINS}
    reviewed = json.loads(pinned(root, paths["results-v1.json"], APPLICABILITY_PINS["results-v1.json"]))
    pinned(root, paths["applicability.py"], APPLICABILITY_PINS["applicability.py"])
    app = runpy.run_path(str(root / paths["applicability.py"]))
    catalogue, _, _, c01_summary = app["load_c01"](root)
    raw = pinned(root, app["WOLD_ARCHIVE"], app["WOLD_ARCHIVE_SHA256"])
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        parameters = {row["ID"]: row for row in app["wold_rows"](archive, "parameters")}
        vocabularies = {row["ID"]: row for row in app["wold_rows"](archive, "languages")}
        records = list(observations(app["wold_rows"](archive, "forms"), parameters, vocabularies))

    joined, reconstructed = check_overlap(catalogue, parameters, records, reviewed["comparisons"])
    by_prompt, selected_cells = defaultdict(list), defaultdict(list)
    for row in records:
        if row.prompt in joined:
            by_prompt[row.prompt].append(row)
        slot = (row.vocabulary, row.prompt)
        if slot in SELECTED_CELLS:
            selected_cells[slot].append(row)
    profiles = {
        key: {
            "comparison_id": concept,
            "comparison_prompt_ids": sorted(reconstructed[concept]),
            **summarize(by_prompt[key], joined),
        }
        for key, concept in joined.items()
    }
    word_labels = {(r.vocabulary, r.word): r.analysis for r in records}
    word_counts = Counter(word_labels.values())
    wold_source = dict(reviewed["sources"]["wold"])
    wold_source["c01_overlap_selection"] = wold_source.pop("selection")
    matched_count = len(set(joined.values()))
    report = {
        "version": 1,
        "sources": {
            "wold": wold_source,
            "applicability_sha256": APPLICABILITY_PINS,
            "c01_comparison_id_set_sha256": c01_summary["comparison_ids"]["sha256"],
            "c01_provenance_sha256": c01_summary["provenance"]["sha256"],
        },
        "analysis_labels": {label: raw_label for raw_label, label in ANALYSIS.items()},
        "no_borrowing_evidence_code": NO_BORROWING_EVIDENCE,
        "all_wold": {
            "source_prompt_registry_ids": len(parameters),
            "source_vocabulary_registry_ids": len(vocabularies),
            "source_families": len({row["Family"] for row in vocabularies.values()}),
            "denominators": denominators(records, joined),
            "word_prompt_analysis_counts": label_counts(records),
            "distinct_vocabulary_word_analysis_counts": {label: word_counts[label] for label in ANALYSIS.values()},
        },
        "c01_overlap": {
            "catalogue_comparison_ids": len(catalogue),
            "matched_comparison_ids": matched_count,
            "without_exact_match": len(catalogue) - matched_count,
            "matched_source_prompt_ids": len(joined),
            "joined_prompt_profiles_sha256": digest(report_bytes(profiles)),
            **summarize([row for row in records if row.prompt in joined], joined),
        },
        "prompt_examples": {key: profiles[key] for key in SELECTED_PROMPTS},
        "cell_examples": [
            {
                "vocabulary_id": vocabulary, "source_prompt_id": prompt,
                "comparison_id": joined[prompt],
                **summarize(selected_cells[vocabulary, prompt], joined),
            }
            for vocabulary, prompt in SELECTED_CELLS
        ],
    }
    return report, profiles, set(parameters)


def query(profiles, registry, prompt):
    if prompt in profiles:
        return {"status": "matched_prompt", "source_prompt_id": prompt, **profiles[prompt]}
    status = "outside_c01_overlap" if prompt in registry else "unknown_source_prompt"
    return {"status": status, "source_prompt_id": prompt}


def canonical_prompt(arg):
    if not PROMPT.fullmatch(arg):
        raise argparse.ArgumentTypeError("expected an exact numeric WOLD prompt ID such as 1-88")
    return arg


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--root", type=Path, default=ROOT, help="checkout with verified C01 and WOLD inputs")
    parser.add_argument("--prompt", type=canonical_prompt, action="append", help="one exact WOLD prompt ID")
    args = parser.parse_args()
    if args.prompt and len(args.prompt) != 1:
        parser.error("--prompt may only be supplied once")

    try:
        report, profiles, registry = build_report(args.root)
        data = report_bytes(report)
        if (args.root / RESULT).read_bytes() != data:
            raise ValueError(f"{RESULT}: differs from verified source replay")
    except (OSError, ValueError, KeyError, csv.Error, zipfile.BadZipFile) as error:
        print(f"formation evidence: {error}", file=sys.stderr)
        return 1
    sys.stdout.buffer.write(report_bytes(query(profiles, registry, args.prompt[0])) if args.prompt else data)
    return 0


if __name__ == "__main__":
    sys.exit(main())
