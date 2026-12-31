"""Reproduce the Step 7.8 syntax comparisons with Python 3.10+ from the workspace."""

import hashlib
import runpy
import zipfile
from collections import Counter, defaultdict
from pathlib import Path
from statistics import mean

ICELANDIC = {
    "dev": "5fb05c09df7ccc66c7a3b94019bdfd20bdcf4395e4c1230b2d5983c4cc608ca6",
    "test": "8505c32888fbe8f07c28d48af25719f3755dbd2a9824f97a17ea672acd049d32",
    "train": "fd77061f24c399a3def766b3026d89d2c09a56c1e7b9f650e817c54745f10203",
}


def sentences():
    seen = set()
    with zipfile.ZipFile(".build/syntax-change/icepahc.zip") as archive:
        for split, digest in ICELANDIC.items():
            data = archive.read(f"UD_Icelandic-IcePaHC-r2.15/is_icepahc-ud-{split}.conllu")
            if hashlib.sha256(data).hexdigest() != digest:
                raise ValueError(f"Check IcePaHC {split}")
            for block in data.decode().strip().split("\n\n"):
                lines = block.splitlines()
                sid, = [line.removeprefix("# sent_id = ") for line in lines if line.startswith("# sent_id = ")]
                if sid in seen:
                    raise ValueError(sid)
                seen.add(sid)
                rows = (line.split("\t") for line in lines if not line.startswith("#"))
                yield sid.split(",")[0], {int(row[0]): row for row in rows if row[0].isdigit()}
    print("Sentences", len(seen))


def examples(rows):
    children = defaultdict(list)
    for i, row in rows.items():
        children[int(row[6])].append(i)
    for verb, row in rows.items():
        if row[3] != "VERB" or row[4] not in ("VB", "VBN", "VAN"):
            continue
        direct = defaultdict(list)
        for i in children[verb]:
            direct[rows[i][7]].append(i)
        if any(len(direct[rel]) != 1 for rel in ("aux", "obj", "nsubj")) or direct["iobj"]:
            continue
        aux, obj = direct["aux"][0], direct["obj"][0]
        if rows[aux][3] != "AUX" or "VerbForm=Fin" not in rows[aux][5].split("|"):
            continue
        kind = rows[obj][3]
        if kind not in ("NOUN", "PROPN", "PRON") or aux >= min(verb, obj):
            continue
        # Compare whole continuous object phrases. Also report the head-only sensitivity check.
        subtree = {obj}
        pending = [obj]
        while pending:
            for i in children[pending.pop()]:
                if i not in subtree:
                    pending.append(i)
                    subtree.add(i)
        left, right = min(subtree), max(subtree)
        whole = (right - left + 1 == len(subtree) and left > aux and (right < verb or left > verb))
        nonfinite = bool({"VerbForm=Inf", "VerbForm=Sup", "VerbForm=Part"} & set(row[5].split("|")))
        yield kind, obj < verb, whole, nonfinite


def icelandic():
    results = []
    texts = set()
    for source, rows in sentences():
        texts.add(source)
        year, _, genre = source.split(".")
        band = "before 1500" if int(year) < 1500 else "1500-1799" if int(year) < 1800 else "1800 onward"
        for kind, before, whole, nonfinite in examples(rows):
            results.append((band, source, genre.startswith("NAR-"), kind, before, whole, nonfinite))
    print("Source labels", len(texts))
    for band in ("before 1500", "1500-1799", "1800 onward"):
        print(band)
        for label in ("all", "noun", "pronoun", "narrative", "head only", "broad tags"):
            by_text = defaultdict(list)
            for era, source, narrative, kind, before, whole, nonfinite in results:
                if band != era or (label != "head only" and not whole):
                    continue
                if label != "broad tags" and not nonfinite:
                    continue
                if (label == "noun" and kind == "PRON") or (label == "pronoun" and kind != "PRON"):
                    continue
                if label == "narrative" and not narrative:
                    continue
                by_text[source].append(before)
            hits = sum(map(sum, by_text.values()))
            total = sum(map(len, by_text.values()))
            print(label, f"{hits}/{total}", f"{hits / total:.1%}", len(by_text), "texts, equal text weight",
                  f"{mean(map(mean, by_text.values())):.1%}")


def grambank():
    helper = runpy.run_path(str(Path(__file__).with_name("category-selection-research.py")))
    panels = ("070 136", "131 132 133 134 136 260", "107 298 299", "107 298 299 139", "421 422")
    data = helper["observations"](
        Path(".build/morphology-research/gb-values.csv"),
        "b5ad64804fb092496c4447938a1a5143f502c95e0799833db97b064c13d22363",
        {"GB" + x for x in " ".join(panels).split()})
    for panel in panels:
        joined = helper["join"](data, *("GB" + x for x in panel.split()))
        known = {k: "".join(v) for k, v in joined.items() if "?" not in v}
        if any(set(bits) - set("01") for bits in known.values()):
            raise ValueError(panel)
        if panel.startswith("131"):
            print("Old English and English", known["olde1238"], known["stan1293"])
            known = {k: bits[3:] for k, bits in known.items() if bits[:3] == "010"}
        print(panel, len(known), sorted(Counter(known.values()).items()))


if __name__ == "__main__":
    icelandic()
    grambank()
