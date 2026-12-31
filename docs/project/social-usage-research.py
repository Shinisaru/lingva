"""Reproduce the Step 8.3 comparisons with the pinned tables from the workspace."""

import runpy
from collections import Counter, defaultdict
from pathlib import Path
from statistics import mean

helpers = runpy.run_path(str(Path(__file__).with_name("morphology-research.py")))
observations = helpers["observations"]
wals = observations(
    helpers["WALS"] / "pinned-values.csv",
    "2d672f80dbe8cf1839061af0301650bde60c326bbb486835c93ab7304b5b06cd",
    ["45A", "101A"],
)
languages = {row["ID"]: row for row in helpers["checked"](
    (helpers["WALS"] / "pinned-languages.csv").read_bytes(),
    "10e0742f158dadd4ef9484797ef7606a337306ee49a110a58c8e658826d3290e")}
gb = observations(
    helpers["BASE"] / "gb-values.csv",
    "b5ad64804fb092496c4447938a1a5143f502c95e0799833db97b064c13d22363",
    ["GB415"],
)["GB415"]

address = wals["45A"]
subjects = wals["101A"]
codes = sorted(set(address.values()))
families = defaultdict(Counter)
matches = Counter()
glottocodes = Counter(languages[k]["Glottocode"] for k in address)
for key, value in address.items():
    language = languages[key]
    families[language["Family"]][value] += 1
    code = language["Glottocode"]
    if code and glottocodes[code] == 1 and gb.get(code) in {"0", "1"}:
        matches[value, gb[code]] += 1

print("45A", len(address), "family labels", len(families), "GB415", sorted(Counter(gb.values()).items()))
print("45A, N, percent per language, percent per family, 101A counts (1-6), GB415 counts (0-1)")
for code in codes:
    selected = [k for k in address if address[k] == code]
    balanced = mean(f[code] / f.total() for f in families.values())
    syntax = Counter(subjects[k] for k in selected if k in subjects)
    print(code, len(selected), round(100 * len(selected) / len(address), 1),
          round(100 * balanced, 1), [syntax[x] for x in "123456"],
          [matches[code, x] for x in "01"])
print("101A overlap", len(address.keys() & subjects.keys()), "GB415 overlap", matches.total())
print("45A avoidance", sorted((languages[k]["Name"], subjects.get(k))
                                for k in address if address[k] == "4"))

# Zinken and Ogiermann (2013), Table 1, seven rows in publication order.
english = (2, 35, 19, 4, 3, 1, 23)
polish = (61, 13, 8, 11, 10, 5, 23)
assert (sum(english), sum(polish)) == (87, 131)
print("Request sequences by format", [a + b for a, b in zip(english, polish)])
print("Remaining five formats", sum(english[2:]) + sum(polish[2:]))
