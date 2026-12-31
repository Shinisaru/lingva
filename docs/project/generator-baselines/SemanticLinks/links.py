"""Replay the eight reviewed CLICS pairs and the catalogue-wide exact-ID screen."""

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
from typing import NamedTuple

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
BASELINES = Path("docs/project/generator-baselines")
RESULT = BASELINES / "SemanticLinks/results-v1.json"
C01_PINS = {
    "sources-v1.json": "169a5becfb812932a66e8faf91634d5ce2f1bf34a0f1eedb6021c4d1058e9427",
    "verify.py": "226be39eb7bc77f9f40dea540990f2b499255012c0118d43f5fcb6347a058d4c",
}
CLICS_BASE = Path(".build/clics-review")
CLICS_REVISION = "1ddece619d026d7fc11a4dcab3fa71ecd059efe7"
# As in the published audit, only the language CSV is pinned after CRLF-to-LF conversion.
CLICS_TABLES = {
    "languages": ("762f91d186c4c2f221f0f622e3fcdf0eab061dee8b19c510746c08d394d2a08f",
                  {"ID", "Glottocode", "Family", "Contribution_ID"}),
    "concepts": ("6d34a0bb000c765cff69503b89c81b56e19887f249bd1193b7b5fd5333d10ed7",
                 {"ID", "Concepticon_ID", "Concepticon_Gloss"}),
    "colexifications": ("93d45851afb8cca84e52b912f1015098be6f8bb841b981d2599418cbc83afeea",
                        {"ID", "Name", "Source_Concept", "Target_Concept", "Forms", "Form_Count",
                         "Variety_Count", "Language_Count", "Family_Count"}),
    "forms": ("2a39e8aa2225ae8b802928ca51b4a8ff4d58036ae4aae76bc40d0abecb81a987",
              {"ID", "Parameter_ID", "Language_ID", "Local_ID", "ConceptInSource",
               "Segments", "Form", "Value"}),
    "values": ("4df35aec125874f4ff3569af04b1c903749ae97cad8609c63273b709074c7837",
               {"ID", "Parameter_ID", "Language_ID", "Value", "Source"}),
}
# The curated references are IDs in both namespaces. Labels do not identify a pair.
REVIEWED = (
    ("15853", "1673", "1277"),
    ("16058", "1277", "493"),
    ("15854", "1673", "493"),
    ("2308", "1803", "906"),
    ("2195", "420", "1803"),
    ("2197", "420", "906"),
    ("2886", "1313", "1370"),
    ("14520", "1560", "1634"),
)
TRACE_PAIRS = (
    ("15853", "407-arm-1", "407-hand-1"),
    ("15853", "407-arm-1", "407-hand-2"),
    ("15853", "407-arm-2", "407-hand-2"),
    ("15853", "279-arm-1", "279-hand-1"),
    ("15853", "6-arm-1", "6-hand-1"),
    ("16058", "6-hand-1", "6-five-1"),
    ("15854", "6-arm-1", "6-five-1"),
    ("2308", "202-tree-1", "202-wood-1"),
    ("2195", "202-forest-1", "202-wood-1"),
    ("2197", "202-forest-1", "202-tree-1"),
    ("2886", "6-moon-1", "6-month-1"),
    ("2886", "202-moon-1", "202-month-1"),
    ("14520", "300-face-1", "300-hundred-1"),
)
FOREST_FORMS = tuple(f"202-forest-{n}" for n in range(1, 5))
DECIMAL = re.compile(r"[1-9][0-9]*")


class Form(NamedTuple):
    variety: str
    concept: str
    local_item: str
    broader_prompt: bool
    segments: str
    form: str
    original_value: str

    def direct(self):
        return bool(self.local_item) and not self.broader_prompt


class Edge(NamedTuple):
    id: str
    pairs: list
    counts: tuple


def pair_key(a, b):
    return tuple(sorted((a, b), key=lambda identifier: (len(identifier), identifier)))


def digest(data):
    return hashlib.sha256(data).hexdigest()


def checked_bytes(path, expected, normalize_crlf=False):
    data = path.read_bytes()
    if normalize_crlf:
        data = data.replace(b"\r\n", b"\n")
    if digest(data) != expected:
        raise ValueError(f"{path}: SHA-256 mismatch")
    return data


def id_set_digest(ids):
    canonical = "".join(f"{key}\n" for key in sorted(ids, key=lambda identifier: (len(identifier), identifier)))
    return digest(canonical.encode("ascii"))


def catalogue(root):
    c01 = root / BASELINES / "C01"
    manifest, script = (c01 / name for name in C01_PINS)
    source = json.loads(checked_bytes(manifest, C01_PINS[manifest.name]))
    checked_bytes(script, C01_PINS[script.name])
    helper = runpy.run_path(str(script))
    summary = helper["verify"](root, source)
    ids = set()
    for name in source["membership_sources"]:
        pin = source["sources"][name]
        ids.update(row[pin["comparison_id"]] for row in helper["table"](root, name, pin).values())
    if id_set_digest(ids) != summary["comparison_ids"]["sha256"]:
        raise ValueError("C01 comparison ID set does not match the reviewed manifest")
    return ids, summary["provenance"]["sha256"]


def filename(table):
    return f"{table}.csv" + ("" if table == "languages" else ".zip")


def csv_rows(stream, required, table):
    reader = csv.DictReader(stream, strict=True)
    fields = reader.fieldnames or []
    if not required <= set(fields) or len(set(fields)) != len(fields):
        raise ValueError(f"{table}: missing or duplicate columns")
    for row in reader:
        if None in row or None in row.values() or not row["ID"]:
            raise ValueError(f"{table} line {reader.line_num}: invalid width or record ID")
        yield row


def rows(root, table):
    sha256, required = CLICS_TABLES[table]
    languages = table == "languages"
    raw = checked_bytes(root / CLICS_BASE / filename(table), sha256, normalize_crlf=languages)
    if languages:
        yield from csv_rows(io.StringIO(raw.decode("utf-8-sig"), newline=""), required, table)
    else:
        with zipfile.ZipFile(io.BytesIO(raw)) as archive, archive.open(f"{table}.csv") as data:
            with io.TextIOWrapper(data, encoding="utf-8-sig", newline="") as stream:
                yield from csv_rows(stream, required, table)


def keyed(records, key, label):
    result = {}
    for row in records:
        identifier = row[key]
        if not identifier or identifier in result:
            raise ValueError(f"{label}: missing or duplicate {key} {identifier}")
        result[identifier] = row
    return result


def concepts(root):
    records = keyed(rows(root, "concepts"), "ID", "CLICS concepts")
    by_label = keyed(records.values(), "Concepticon_Gloss", "CLICS concepts")
    by_id = keyed(records.values(), "Concepticon_ID", "CLICS concepts")
    if not all(map(DECIMAL.fullmatch, by_id)):
        raise ValueError("CLICS concepts: invalid Concepticon ID")
    return ({key: row["Concepticon_ID"] for key, row in records.items()},
            {label: row["Concepticon_ID"] for label, row in by_label.items()})


def linked_pairs(edge):
    pairs = []
    for token in edge["Forms"].split():
        keys = token.split("/")
        if len(keys) != 2 or not all(key.startswith("clics4-") and key[7:] for key in keys):
            raise ValueError(f"CLICS pair {edge['ID']}: malformed form link")
        pairs.append(tuple(key[7:] for key in keys))
    if len(pairs) != int(edge["Form_Count"]) or len(set(map(frozenset, pairs))) != len(pairs):
        raise ValueError(f"CLICS pair {edge['ID']}: inconsistent or repeated form links")
    return pairs


def screen_edges(records, labels, overlap):
    edges = {}
    edge_ids = set()
    needed = {key for _, a, b in TRACE_PAIRS for key in (a, b)} | set(FOREST_FORMS)
    for row in records:
        a, b = row["Source_Concept"], row["Target_Concept"]
        pair = pair_key(labels[a], labels[b])
        if not set(pair) <= overlap:
            continue
        if row["Name"] != f"{a}/{b}" or a == b or pair in edges or row["ID"] in edge_ids:
            raise ValueError(f"CLICS pair {row['ID']}: ambiguous comparison identity")
        pairs = linked_pairs(row)
        counts = tuple(int(row[key]) for key in ("Variety_Count", "Language_Count", "Family_Count"))
        edges[pair] = Edge(row["ID"], pairs, counts)
        edge_ids.add(row["ID"])
        for form_pair in pairs:
            needed.update(form_pair)
    for identifier, a, b in REVIEWED:
        if pair_key(a, b) not in edges or edges[pair_key(a, b)].id != identifier:
            raise ValueError(f"Reviewed pair {a}/{b} does not match CLICS row {identifier}")
    return edges, needed


def collect_forms(records, concept_ids, varieties, wanted, needed):
    forms = {}
    covered = defaultdict(set)
    forest_forms = set()
    for row in records:
        key, variety = row["ID"], row["Language_ID"]
        concept = concept_ids[row["Parameter_ID"]]
        broader = bool(row["ConceptInSource"])
        if concept in wanted and row["Local_ID"] and not broader:
            covered[concept].add(variety)
            if concept == "420" and variety == "202":
                forest_forms.add(key)
        if key in needed:
            if key in forms or variety not in varieties:
                raise ValueError(f"CLICS form {key}: duplicate record or unknown source variety")
            forms[key] = Form(variety, concept, row["Local_ID"], broader,
                              row["Segments"], row["Form"], row["Value"])
    if forms.keys() != needed or any(not v <= varieties.keys() for v in covered.values()):
        raise ValueError("CLICS forms: missing trace records or unknown source varieties in coverage")
    if forest_forms != set(FOREST_FORMS):
        raise ValueError("Hawaiian 202 forest: changed direct form identities")
    return forms, covered


def direct_pair(a, b):
    return a.direct() and b.direct() and a.local_item != b.local_item


def check_edge(pair, edge, forms):
    published, direct, items = set(), set(), set()
    differing_forms = direct_count = 0
    for a_id, b_id in edge.pairs:
        a, b = forms[a_id], forms[b_id]
        if a.variety != b.variety or pair_key(a.concept, b.concept) != pair or not a.segments or a.segments != b.segments:
            raise ValueError(f"CLICS pair {edge.id}: inconsistent linked forms {a_id}/{b_id}")
        published.add(a.variety)
        differing_forms += a.form != b.form
        if direct_pair(a, b):
            direct.add(a.variety)
            direct_count += 1
            items.update(((a.variety, a.local_item), (b.variety, b.local_item)))
    if len(published) != edge.counts[0]:
        raise ValueError(f"CLICS pair {edge.id}: inconsistent variety count")
    return published, direct, differing_forms, direct_count, len(items)


def variety_counts(ids, varieties):
    rows = [varieties[key] for key in ids]
    codes = Counter(row["Glottocode"] for row in rows)
    missing = codes.pop("", 0)
    repeated = [count for count in codes.values() if count > 1]
    return {
        "source_varieties": len(ids),
        "contribution_datasets": len({row["Contribution_ID"] for row in rows} - {""}),
        "recorded_glottocodes": len(codes),
        "varieties_without_glottocode": missing,
        "glottocodes_with_repeated_varieties": len(repeated),
        "varieties_in_repeated_glottocodes": sum(repeated),
        "recorded_families": len({row["Family"] for row in rows} - {""}),
        "varieties_without_family": sum(not row["Family"] for row in rows),
    }


def summarize(edges, forms, covered, varieties):
    by_id = {identifier: (a, b) for identifier, a, b in REVIEWED}
    by_support = Counter()
    mismatched = total = 0
    selected = {}
    for pair, edge in edges.items():
        published, direct, differing, direct_count, item_count = check_edge(pair, edge, forms)
        families = {varieties[key]["Family"] for key in direct} - {""}
        by_support[min(2, len(families))] += 1
        total += len(edge.pairs)
        mismatched += differing
        if edge.id not in by_id:
            continue
        eligible = covered[pair[0]] & covered[pair[1]]
        if not direct <= eligible:
            raise ValueError(f"CLICS pair {edge.id}: direct matches outside coverage")
        published_counts = variety_counts(published, varieties)
        if (published_counts["recorded_glottocodes"], published_counts["recorded_families"]) != edge.counts[1:]:
            raise ValueError(f"CLICS pair {edge.id}: inconsistent published Glottocode or family count")
        a, b = by_id[edge.id]
        selected[edge.id] = {
            "comparison_ids": [a, b],
            "clics_pair_id": edge.id,
            "published_form_pairs": len(edge.pairs),
            "published_pairs_with_different_form_fields": differing,
            "published_varieties": published_counts,
            "covered_varieties": variety_counts(eligible, varieties),
            "direct_match_varieties": variety_counts(direct, varieties),
            "direct_matching_form_pairs": direct_count,
            "direct_matching_source_items": item_count,
            "covered_varieties_without_direct_match": len(eligible - direct),
        }
    return {
        "published_pairs_inside_overlap": len(edges),
        "published_linked_form_pairs": total,
        "linked_pairs_with_different_form_fields": mismatched,
        "pairs_by_directly_matching_recorded_families": {
            "zero": by_support[0], "one": by_support[1], "two_or_more": by_support[2],
        },
    }, [selected[key] for key in by_id]


def trace_controls(edges, forms, varieties, value_rows):
    reviewed = {key for key, _, _ in REVIEWED}
    by_id = {edge.id: (pair, set(map(frozenset, edge.pairs))) for pair, edge in edges.items()
             if edge.id in reviewed}
    trace = []
    for edge_id, a_id, b_id in TRACE_PAIRS:
        a, b = forms[a_id], forms[b_id]
        pair, links = by_id[edge_id]
        if a.variety != b.variety or pair_key(a.concept, b.concept) != pair:
            raise ValueError(f"Trace {edge_id}: inconsistent form identities")
        source = varieties[a.variety]
        trace.append({
            "clics_pair_id": edge_id,
            "source_variety_id": a.variety,
            "contribution_id": source["Contribution_ID"],
            "glottocode": source["Glottocode"],
            "forms": [{"id": key, "comparison_id": f.concept, "local_item_id": f.local_item,
                       "direct": f.direct()} for key, f in ((a_id, a), (b_id, b))],
            "published_link": frozenset((a_id, b_id)) in links,
            "distinct_direct_source_items": direct_pair(a, b),
            "equal_ordered_segments": bool(a.segments) and a.segments == b.segments,
            "equal_original_values": bool(a.original_value) and a.original_value == b.original_value,
        })
    forest_pairs = [links for key, (_, links) in by_id.items() if key in {"2195", "2197"}]
    forest_ids = set(FOREST_FORMS)
    forest_link = any(any(link & forest_ids for link in links) for links in forest_pairs)
    values = keyed((r for r in value_rows if r["Language_ID"] == "202" and r["Parameter_ID"] == "2308"),
                   "ID", "Hawaiian wood/tree values")
    binary = {row["Value"] for row in values.values()}
    if binary != {"0", "1"}:
        raise ValueError("Hawaiian 202 wood/tree 2308: expected conflicting binary values")
    if not any(row["clics_pair_id"] == "2308" and row["source_variety_id"] == "202"
               and row["published_link"] and row["distinct_direct_source_items"] for row in trace):
        raise ValueError("Hawaiian 202 wood/tree 2308: missing direct positive witness")
    return {
        "source_form_comparisons": trace,
        "hawaiian_202_forest": {
            "comparison_id": "420",
            "source_variety_id": "202",
            "direct_form_ids": [key for key in FOREST_FORMS if forms[key].direct()],
            "published_forest_tree_or_wood_link": forest_link,
        },
        "hawaiian_202_wood_tree_values": {
            "clics_pair_id": "2308",
            "source_variety_id": "202",
            "value_rows": [{"id": key, "binary_value": int(row["Value"]), "source_id": row["Source"]}
                           for key, row in sorted(values.items())],
        },
    }


def build_report(root):
    csv.field_size_limit(8_000_000)
    inventory, provenance = catalogue(root)
    varieties = keyed(rows(root, "languages"), "ID", "CLICS varieties")
    concept_ids, labels = concepts(root)
    overlap = set(concept_ids.values()) & inventory
    if not {key for _, a, b in REVIEWED for key in (a, b)} <= overlap:
        raise ValueError("Reviewed comparison IDs outside the exact C01 overlap")
    edges, needed = screen_edges(rows(root, "colexifications"), labels, overlap)
    wanted = {concept for _, a, b in REVIEWED for concept in (a, b)}
    forms, covered = collect_forms(rows(root, "forms"), concept_ids, varieties, wanted, needed)
    screen, reviewed = summarize(edges, forms, covered, varieties)
    report = {
        "version": 1,
        "comparison_id_namespace": "Concepticon 3.5.0",
        "sources": {
            "c01": {
                "baseline": str(BASELINES / "C01"),
                "manifest_and_verifier_sha256": C01_PINS,
                "comparison_id_set_sha256": id_set_digest(inventory),
                "provenance_sha256": provenance,
            },
            "clics": {
                "release": "CLICS 4 v1.0",
                "revision": CLICS_REVISION,
                "release_url": "https://zenodo.org/records/19608447",
                "cache_path": str(CLICS_BASE),
                "table_sha256": {filename(name): pin[0] for name, pin in CLICS_TABLES.items()},
                "hash_normalization": {"languages.csv": "CRLF to LF"},
            },
        },
        "catalogue_overlap": {
            **variety_counts(varieties.keys(), varieties),
            "c01_comparison_ids": len(inventory),
            "clics_concepticon_ids": len(concept_ids),
            "overlap_ids": len(overlap),
            "overlap_id_set_sha256": id_set_digest(overlap),
            "c01_ids_without_clics_concept": sorted(inventory - overlap, key=int),
        },
        "mechanical_catalogue_screen": screen,
        "individually_reviewed_pairs": reviewed,
        "source_controls": trace_controls(edges, forms, varieties, rows(root, "values")),
    }
    return report, inventory, overlap, {pair: edge.id for pair, edge in edges.items()}


def report_bytes(report):
    return (json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def query(replay, a, b):
    report, inventory, overlap, edge_ids = replay
    pair = pair_key(a, b)
    result = {
        "version": report["version"],
        "comparison_id_namespace": report["comparison_id_namespace"],
        "comparison_ids": list(pair),
    }
    if outside := [key for key in pair if key not in inventory]:
        return {**result, "status": "outside_c01", "ids_outside_c01": outside}
    if missing := [key for key in pair if key not in overlap]:
        return {**result, "status": "unknown_clics_coverage", "ids_without_clics_concept": missing}
    if pair not in edge_ids:
        return {**result, "status": "no_published_clics_pair"}
    edge = edge_ids[pair]
    reviewed = next((p for p in report["individually_reviewed_pairs"] if p["clics_pair_id"] == edge), None)
    if reviewed is None:
        return {**result, "status": "screened_only", "clics_pair_id": edge}
    return {**result, "status": "individually_reviewed", "evidence": reviewed}


def canonical_id(arg):
    if not DECIMAL.fullmatch(arg):
        raise argparse.ArgumentTypeError("expected a canonical positive decimal Concepticon ID")
    return arg


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--root", type=Path, default=ROOT, help="checkout with the pinned inputs")
    parser.add_argument("--pair", nargs=2, metavar=("ID", "ID"), type=canonical_id, action="append",
                        help="two distinct exact Concepticon IDs in either order")
    args = parser.parse_args()
    if args.pair and (len(args.pair) != 1 or len(set(args.pair[0])) != 2):
        parser.error("--pair requires two distinct IDs and may only be supplied once")

    try:
        replay = build_report(args.root)
        data = report_bytes(replay[0])
        if (args.root / RESULT).read_bytes() != data:
            raise ValueError(f"{RESULT}: differs from verified source replay")
    except (OSError, ValueError, KeyError, csv.Error, zipfile.BadZipFile) as error:
        print(f"semantic links: {error}", file=sys.stderr)
        return 1
    sys.stdout.buffer.write(report_bytes(query(replay, *args.pair[0])) if args.pair else data)
    return 0


if __name__ == "__main__":
    sys.exit(main())
