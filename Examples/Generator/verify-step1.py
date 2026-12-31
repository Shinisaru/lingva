"""Run from the package root with the path to the built lingva executable."""
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from zipfile import ZipFile

EXAMPLE = Path(__file__).resolve().parent
CLI = Path(sys.argv[1]).resolve(strict=True)
FIXTURE = EXAMPLE / "step1-review.json"


def check(ok, detail):
    if not ok:
        raise ValueError(detail)


def invoke(*args, expected=(0,)):
    result = subprocess.run([CLI, *args], capture_output=True)
    check(result.returncode in expected, (args, result.returncode, result.stderr))
    stream = result.stderr if result.returncode else result.stdout
    check(bool(result.stderr) != bool(result.stdout) and stream.count(b"\n") == 1, args)
    value = json.loads(stream)
    if result.returncode:
        check(value["category"] == result.returncode and value["action"], value)
    return value


def body(folder, value):
    path = folder / "input.json"
    path.write_text(json.dumps(value), encoding="utf-8")
    return path


def symbols(snapshot):
    return ["".join(item["kind"][0].upper() for item in sorted(
        source["lineages"], key=lambda item: item["slot"])) for source in snapshot["sources"]]


def exercise(folder):
    check([(s["id"], s["path"]) for s in invoke("list")] == [("taxonomy.families", "1")], "catalogue")
    draft = folder / "world.lingva"
    inputs = EXAMPLE / "G04Client/Sources/G04Client/Fixtures/sources.json"
    initial = invoke("create", draft, "--seed", "42", "--sources", inputs)
    first = invoke("run", "1", draft)
    check(invoke("inspect", draft)["sources"] == initial["sources"], "preview applied early")
    invoke("accept", draft, "--token", first["token"])
    baseline = invoke("inspect", draft)
    check(symbols(baseline) == ["FIFI", "FFF", "IFF"], baseline)
    lineage = baseline["sources"][0]["lineages"][1]["id"]
    edits = [{"renameLineage": {"lineageID": lineage, "label": "Aven"}},
             {"protectLineage": {"lineageID": lineage, "isProtected": True}}]
    edit = invoke("edit", draft, "--input", body(folder, edits))
    decisions = [{"changeID": c["id"], "decision": {"accept": {}}} for c in edit["changes"]]
    updated = invoke("decide", draft, "--token", edit["token"], "--input", body(folder, decisions))
    invoke("apply", draft, "--token", updated["token"])
    accepted = invoke("inspect", draft)
    protected = accepted["sources"][0]["lineages"][1]
    check(protected["label"] == "Aven" and protected["isProtected"], protected)
    before = draft.read_bytes()
    invoke("edit", draft, "--input", body(folder, [{"removeLineage": {"lineageID": lineage}}]), expected=(3,))
    incompatible = {"sourceID": accepted["sources"][0]["id"], "counts": {"exact": {"families": 1, "isolates": 0}}}
    blocked = invoke("run", "1", draft, "--input", body(folder, incompatible), expected=(3,))
    check(blocked["code"] == "protectedLineageConflict" and blocked["ownerID"] == lineage, blocked)
    check(draft.read_bytes() == before, "conflicting edit altered draft")
    request = body(folder, {"sourceID": accepted["sources"][1]["id"], "variant": "1"})
    retry = invoke("run", "1", draft, "--input", request)
    check(invoke("review", draft, "--id", retry["id"]) == retry, "lost review")
    frozen = json.dumps({"accepted": accepted, "pending": retry}, sort_keys=True, indent=2)
    frozen = frozen.replace(accepted["projectID"], "example")
    frozen = re.sub(r'(:token:\d+:)[a-f0-9-]{36}', r'\1nonce', frozen) + "\n"
    check(frozen == FIXTURE.read_text(encoding="utf-8"), "snapshot or pending retry changed")
    invoke("discard", draft, "--token", retry["token"])
    check(invoke("inspect", draft)["sources"] == accepted["sources"], "discard changed results")
    stale = invoke("accept", draft, "--token", retry["token"], expected=(3,))
    check(stale["code"] == "staleReview", stale)
    another = invoke("run", "1", draft, "--input", request)
    with ThreadPoolExecutor(max_workers=8) as pool:
        results = list(pool.map(lambda _: invoke("accept", draft, "--token", another["token"],
                                                 expected=(0, 3, 4)), range(8)))
    check(sum("category" not in result for result in results) == 1, results)
    final = invoke("inspect", draft)
    check(symbols(final) == ["FIFI", "FFI", "IFF"] and not final["pending"], final)
    check(final["sources"][::2] == accepted["sources"][::2], "unrelated change")
    check(final["sources"][1]["variant"] == "1", "lost variant")
    check(invoke("review", draft, "--id", updated["id"]) == updated, "lost decisions")
    same = invoke("run", "1", draft)
    check(same["changes"] == [], same)
    check([s["id"] for s in same["sources"]] == [s["id"] for s in final["sources"]], same)
    check([s["variant"] for s in same["sources"]] == ["0", "1", "0"], same)
    check(same["sources"][0]["protectedIDs"] == [lineage], same)
    invoke("discard", draft, "--token", same["token"])
    with ZipFile(draft) as archive:
        check(archive.namelist() == ["generation.json"] and archive.testzip() is None, "draft ZIP")
    broken = folder / "broken.lingva"
    broken.write_bytes(draft.read_bytes()[:-4])
    invoke("inspect", broken, expected=(2,))
    check(not list(folder.glob(".lingva-archive-tmp-*")), "temporary file leaked")


with tempfile.TemporaryDirectory(dir=".build") as directory:
    exercise(Path(directory))
print("Step 1 CLI replay passed, including one winner among eight competing writers.")
