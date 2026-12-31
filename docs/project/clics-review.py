"""Reproduce the CLICS 4 review from the workspace root with Python 3.10+."""

import csv
import hashlib
import io
import zipfile
from collections import Counter, defaultdict
from pathlib import Path

BASE = Path(".build/clics-review")
DIGESTS = {
    "values.csv.zip": "4df35aec125874f4ff3569af04b1c903749ae97cad8609c63273b709074c7837",
    "languages.csv": "762f91d186c4c2f221f0f622e3fcdf0eab061dee8b19c510746c08d394d2a08f",
    "concepts.csv.zip": "6d34a0bb000c765cff69503b89c81b56e19887f249bd1193b7b5fd5333d10ed7",
    "forms.csv.zip": "2a39e8aa2225ae8b802928ca51b4a8ff4d58036ae4aae76bc40d0abecb81a987",
    "colexifications.csv.zip": "93d45851afb8cca84e52b912f1015098be6f8bb841b981d2599418cbc83afeea",
}
PAIRS = ("ARM/HAND", "HAND/FIVE", "ARM/FIVE", "WOOD/TREE", "FOREST/WOOD",
         "FOREST/TREE", "MOON/MONTH", "FACE/HUNDRED")


def rows(table):
    filename = table + (".csv" if table == "languages" else ".csv.zip")
    data = (BASE / filename).read_bytes()
    if table == "languages":
        data = data.replace(b"\r\n", b"\n")
    if hashlib.sha256(data).hexdigest() != DIGESTS[filename]:
        raise ValueError(f"Check source revision of {filename}")
    if table == "languages":
        yield from csv.DictReader(io.StringIO(data.decode("utf-8-sig")))
    else:
        with zipfile.ZipFile(io.BytesIO(data)) as archive, archive.open(table + ".csv") as f:
            yield from csv.DictReader(io.TextIOWrapper(f, encoding="utf-8-sig", newline=""))


def catalogue():
    ids = set()
    for path, key, delimiter in [
        ("data/common-concepts/concepts.tsv", "concepticon_id", "\t"),
        (".build/m3-sources/lj.tsv", "CONCEPTICON_ID", "\t"),
        (".build/m3-sources/ids.csv", "Concepticon_ID", ","),
    ]:
        with open(path, encoding="utf-8-sig", newline="") as f:
            ids.update(row[key] for row in csv.DictReader(f, delimiter=delimiter))
    if len(ids) != 1317 or "" in ids:
        raise ValueError("Check catalogue inputs")
    return ids


def main():
    csv.field_size_limit(8_000_000)
    inventory = catalogue()
    languages = {r["ID"]: r for r in rows("languages")}
    concepts = {r["ID"]: (r["Concepticon_ID"], r["Concepticon_Gloss"]) for r in rows("concepts")}
    overlap = {cid for cid, _ in concepts.values()} & inventory
    labels = {gloss for cid, gloss in concepts.values() if cid in overlap}
    print("Source varieties, catalogue IDs in common, outside", len(languages), len(overlap),
          len(inventory - overlap))
    wanted = {label for name in PAIRS for label in name.split("/")}
    if not wanted <= labels:
        raise ValueError(f"Check catalogue overlap for {wanted - labels}")
    if len(labels) != len(overlap):
        raise ValueError("Check ambiguous CLICS glosses before joining")
    pairs_by_name = {}
    # Include the separate arm and hand controls even when no edge links them.
    needed = {"407-arm-1", "407-hand-1", "407-arm-2", "407-hand-2"}
    for edge in rows("colexifications"):
        pair = edge["Source_Concept"], edge["Target_Concept"]
        if not set(pair) <= labels:
            continue
        name = edge["Name"]
        if name != "/".join(pair) or name in pairs_by_name:
            raise ValueError(name)
        pairs = [tuple(key.removeprefix("clics4-") for key in item.split("/"))
                 for item in edge["Forms"].split()]
        if len(pairs) != int(edge["Form_Count"]):
            raise ValueError(name)
        pairs_by_name[name] = (pairs, int(edge["Variety_Count"]))
        for pair_ids in pairs:
            needed.update(pair_ids)
    forms = {}
    covered = defaultdict(set)
    for r in rows("forms"):
        label = concepts[r["Parameter_ID"]][1]
        direct = not r["ConceptInSource"] and bool(r["Local_ID"])
        variety = r["Language_ID"]
        if label in wanted and direct:
            covered[label].add(variety)
        if r["ID"] in needed:
            if r["ID"] in forms:
                raise ValueError(r["ID"])
            forms[r["ID"]] = (variety, label, r["Local_ID"], direct, r["Segments"], r["Form"])

    if len(forms) != len(needed):
        raise ValueError("Missing or repeated source forms")
    counts_by_support = Counter()
    mismatched_forms = 0
    pair_count = 0
    selected = {}
    for name, (pairs, variety_count) in pairs_by_name.items():
        a, b = name.split("/")
        seen, matches = set(), set()
        for left, right in pairs:
            x, y = forms[left], forms[right]
            if x[0] != y[0] or {x[1], y[1]} != {a, b} or not x[4] or x[4] != y[4]:
                raise ValueError((left, right))
            pair_count += 1
            mismatched_forms += x[5] != y[5]
            seen.add(x[0])
            if x[3] and y[3] and x[2] != y[2]:
                matches.add(x[0])
        if len(seen) != variety_count:
            raise ValueError(name)
        families = {languages[v]["Family"] for v in matches} - {""}
        counts_by_support[min(2, len(families))] += 1
        if name in PAIRS:
            selected[name] = (len(pairs), len(seen), matches)

    # Check two contrasted source records before interpreting the aggregate counts.
    if forms["407-arm-1"][2] != forms["407-hand-1"][2] or forms["407-arm-1"][3]:
        raise ValueError("Check combined Xuzhang prompt")
    if (not forms["407-arm-2"][3] or not forms["407-hand-2"][3]
            or forms["407-arm-2"][4] == forms["407-hand-2"][4]):
        raise ValueError("Check separate Xuzhang prompts")
    if "202" not in selected["WOOD/TREE"][2]:
        raise ValueError("Check Hawaiian wood/tree witness")
    print("Within catalogue, concept pairs, form pairs, differing Form strings",
          len(pairs_by_name), pair_count, mismatched_forms)
    print("Zero, one or multiple recorded families after screening", sorted(counts_by_support.items()))
    print("Pair, published forms, varieties, direct coverage, direct matches, Glottocodes, families")
    for name in PAIRS:
        a, b = name.split("/")
        n, varieties, matches = selected[name]
        eligible = covered[a] & covered[b]
        if not matches <= eligible:
            raise ValueError(name)
        counts = [len({languages[v][key] for v in matches} - {""})
                  for key in ("Glottocode", "Family")]
        print(name, n, varieties, len(eligible), len(matches), *counts)

    values = set()
    for r in rows("values"):
        if r["Language_ID"] == "202" and r["Parameter_ID"] == "2308":
            values.add(r["Value"])
    print("Hawaiian 202, wood/tree 2308, published values", sorted(values))
    if values != {"0", "1"}:
        raise ValueError("Review updated values table")


if __name__ == "__main__":
    main()
