"""Reproduce the morphological profile evidence from the workspace root."""

import csv
import hashlib
import io
import statistics
import zipfile
from collections import Counter, defaultdict
from pathlib import Path

BASE = Path(".build/morphology-research")
WALS = Path(".build/inventory-research")
WOLD = {
    "forms": "a2179913f05b19d66b5ba0ed90a1f253dcf0f91c0ea5e6bdf3d4b4e315bc3084",
    "parameters": "bf8b7935da08662353fd4d21e61f44b7b575686cc62d477cfaf7fb89083f1ebc",
    "languages": "acec1a4778939e2ffb933bf22763446d3376c276851837b5297a1e032b5a38a3",
}
CATEGORIES = ("unanalyzable", "semi-analyzable", "analyzable derived",
              "analyzable compound", "analyzable phrasal")


def checked(data, digest):
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f"Expected SHA-256 {digest}")
    return csv.DictReader(io.StringIO(data.decode("utf-8-sig"), newline=""))


def observations(path, digest, features):
    table = {k: {} for k in features}
    for r in checked(path.read_bytes(), digest):
        k, language = r["Parameter_ID"], r["Language_ID"]
        if k not in table:
            continue
        if language in table[k] or not r["Value"]:
            raise ValueError((k, language))
        table[k][language] = r["Value"]
    return table


def joined(table, *keys):
    for language in sorted(set.intersection(*(set(table[key]) for key in keys))):
        yield language, tuple(table[key][language] for key in keys)


def audit_grammar():
    features = "20A 21A 21B 22A 26A 27A 33A 34A 51A 69A".split()
    wals = observations(WALS / "pinned-values.csv",
                        "2d672f80dbe8cf1839061af0301650bde60c326bbb486835c93ab7304b5b06cd", features)
    family = {r["ID"]: r["Family"] for r in checked(
        (WALS / "pinned-languages.csv").read_bytes(),
        "10e0742f158dadd4ef9484797ef7606a337306ee49a110a58c8e658826d3290e")}
    print("WALS complete", len(list(joined(wals, *features))))
    for a, b in [("20A", "22A"), ("26A", "27A")]:
        table = list(joined(wals, a, b))
        print(a, b, len(table), "first code by second", sorted(Counter(
            y for _, (x, y) in table if x == "1").items()))
    plural = list(joined(wals, "33A", "34A"))
    print("Plural", len(plural), "discordant absence labels",
          sum((x == "9") != (y == "1") for _, (x, y) in plural))
    pairs = list(joined(wals, "33A", "69A"))
    directions = Counter()
    training = defaultdict(list)
    by_family = defaultdict(list)
    for language, (noun, verb) in pairs:
        if {noun, verb} <= {"1", "2"}:
            training[family[language]].append((noun, int(verb == "2")))
            directions[noun, verb] += 1
            by_family[family[language]].append(noun == verb)
    print("Plural and tense-aspect", len(pairs), "directions", sorted(directions.items()))
    print("Families", len(by_family), "with mismatch", sum(not all(g) for g in by_family.values()),
          "equal family agreement", round(statistics.mean(map(statistics.mean, by_family.values())), 4))

    # Each family has unit total weight before conditioning.
    errors = []
    for held_out, tests in training.items():
        others = [(side, y, 1 / len(items)) for group, items in training.items()
                  if group != held_out for side, y in items]
        forecasts = {}
        for rule in (None, "1", "2"):
            relevant = [(y, w) for side, y, w in others if rule is None or rule == side]
            forecasts[rule] = sum(y * w for y, w in relevant) / sum(w for _, w in relevant)
        errors.append(average([((forecasts[None] - y) ** 2, (forecasts[x] - y) ** 2)
                               for x, y in tests]))
    print("Direction losses", [round(x, 6) for x in average(errors)],
          "families improved", sum(b < a for a, b in errors))

    gb = observations(BASE / "gb-values.csv",
                      "b5ad64804fb092496c4447938a1a5143f502c95e0799833db97b064c13d22363",
                      "GB044 GB318 GB048 GB081 GB158 GB079 GB080".split())
    for k, entries in gb.items():
        print(k, sorted(Counter(entries.values()).items()))
    for a, b in [("GB044", "GB318"), ("GB081", "GB158"), ("GB079", "GB080")]:
        pairs = list(joined(gb, a, b))
        known = Counter(p for _, p in pairs if "?" not in p)
        print(a, b, "jointly observed", len(pairs), "known", sum(known.values()), sorted(known.items()))


def catalogue():
    ids = set()
    for path, key, delimiter in [
        ("data/common-concepts/concepts.tsv", "concepticon_id", "\t"),
        (".build/m3-sources/lj.tsv", "CONCEPTICON_ID", "\t"),
        (".build/m3-sources/ids.csv", "Concepticon_ID", ","),
    ]:
        with open(path, encoding="utf-8-sig", newline="") as stream:
            ids.update(row[key] for row in csv.DictReader(stream, delimiter=delimiter))
    if len(ids) != 1317 or "" in ids:
        raise ValueError("Check catalogue inputs")
    return ids


def wold_rows(table):
    with zipfile.ZipFile(BASE / "wold.zip") as archive:
        return checked(archive.read("wold-4.2/cldf/" + table + ".csv"), WOLD[table])


def average(vectors):
    return tuple(map(statistics.fmean, zip(*vectors)))


def normalized(vector):
    total = sum(vector)
    return tuple(x / total for x in vector)


def loss(predicted, observed):
    return sum((p - y) ** 2 for p, y in zip(predicted, observed))


def evaluate(cells, parameters, families):
    """Hold out families for the prompt estimates. Adapt only from other fields."""
    def keys(m):
        p = parameters[m]
        return (None, p["Semantic_category"], (p["Semantic_category"], p["Semantic_field"]), m)

    observed = {}
    groups = defaultdict(lambda: defaultdict(list))
    for (lang, m), choices in cells.items():
        counts = Counter(choices.values())
        observed[lang, m] = normalized([counts[c] for c in CATEGORIES])
        for key in keys(m):
            groups[key][lang].append(observed[lang, m])

    # Equal weight per language within each source family, then per family.
    training = {}
    for key, languages in groups.items():
        pool = defaultdict(list)
        for lang, vectors in languages.items():
            pool[families[lang]].append(average(vectors))
        training[key] = {family: average(vectors) for family, vectors in pool.items()}

    held = {}
    predictions = {}
    by_field = defaultdict(lambda: defaultdict(list))
    for lang, m in cells:
        family = families[lang]
        estimates = []
        for key in keys(m):
            if (family, key) not in held:
                others = [v for f, v in training[key].items() if f != family]
                held[family, key] = average(others) if others else None
            estimate = held[family, key]
            if estimate is None and not estimates:
                raise ValueError("No training families")
            estimates.append(estimate if estimate is not None else estimates[-1])
        predictions[lang, m] = estimates
        by_field[lang][parameters[m]["Semantic_field"]].append(m)

    scores = defaultdict(list)
    for lang, fields in by_field.items():
        errors = []
        for field, targets in fields.items():
            excluded = {w for m in targets for w in cells[lang, m]}
            actual = [1.0] * len(CATEGORIES)
            expected = [1.0] * len(CATEGORIES)
            for other, prompts in fields.items():
                if other == field:
                    continue
                for m in prompts:
                    if not excluded.isdisjoint(cells[lang, m]):
                        continue
                    for i, (a, e) in enumerate(zip(observed[lang, m], predictions[lang, m][-1])):
                        actual[i] += a
                        expected[i] += e
            ratios = [a / e for a, e in zip(actual, expected)]
            for m in targets:
                base = predictions[lang, m]
                adapted = normalized([p * r for p, r in zip(base[-1], ratios)])
                errors.append([loss(v, observed[lang, m]) for v in [*base, adapted]])
        scores[families[lang]].append(average(errors))
    results = [average(v) for v in scores.values()]
    print("Family mean losses", [round(x, 6) for x in average(results)])
    print("Families improved, prompt vs field and adapted vs prompt",
          sum(v[3] < v[2] for v in results), sum(v[4] < v[3] for v in results))


def audit_words():
    ids = catalogue()
    parameters = {r["ID"]: r for r in wold_rows("parameters")}
    families = {r["ID"]: r["Family"] for r in wold_rows("languages")}
    overlap = {p["Concepticon_ID"] for p in parameters.values()} & ids
    print("WOLD languages, families, catalogue IDs", len(families), len(set(families.values())),
          len(overlap))
    words = {}
    choices = defaultdict(dict)
    rows = 0
    for r in wold_rows("forms"):
        rows += 1
        lang, meaning, word = r["Language_ID"], r["Parameter_ID"], r["Word_ID"]
        code = (r["Analyzability"], r["Borrowed"])
        if code[0] and code[0] not in CATEGORIES:
            raise ValueError(code)
        if not word or words.setdefault((lang, word), code) != code:
            raise ValueError((lang, word))
        if word in choices[meaning, lang]:
            raise ValueError((lang, meaning, word))
        choices[meaning, lang][word] = code
    print("Rows, word IDs, analysis counts", rows, len(words), Counter(a for a, _ in words.values()))
    for key in ("1-81", "1-88", "20-51", "17-27"):
        cells = [cell for (m, _), cell in choices.items() if m == key]
        counts = Counter(a for cell in cells for a, _ in cell.values())
        print(parameters[key]["Name"], len(cells), sum(counts.values()), [counts[c] for c in CATEGORIES])
    for strict in (False, True):
        scores = defaultdict(Counter)
        cells = {}
        for (m, lang), cell in choices.items():
            if parameters[m]["Concepticon_ID"] not in ids:
                continue
            analyses = {word: a for word, (a, b) in cell.items()
                        if a and (not strict or b == "5. no evidence for borrowing")}
            if analyses:
                cells[lang, m] = analyses
            for a in analyses.values():
                scores[lang][a] += 1 / len(analyses)
        print("Word-prompt rows", sum(map(len, cells.values())))
        evaluate(cells, parameters, families)
        print("No borrowing evidence only", strict, "language-prompt cells",
              round(sum(sum(c.values()) for c in scores.values())))
        for c in CATEGORIES:
            rates = [100 * x[c] / sum(x.values()) for x in scores.values()]
            print(c, "min, median, max", *(round(n, 2) for n in
                                          (min(rates), statistics.median(rates), max(rates))))


if __name__ == "__main__":
    audit_grammar()
    audit_words()
