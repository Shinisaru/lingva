"""Measure live format 1 draft bytes and model disposable Step 2 appendices."""

import argparse
from collections import Counter
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


LIMIT = 16 * 1024 * 1024
MEMBER = "generation.json"
ROUNDS = (0, 1, 8, 32, 128)
SEARCH_THROUGH = 4096
CASES = {
    "typical": (3, 3, 1),
    "high": (8, 128, 16),
    "ceiling": (32, 256, 0),
}
LABELS = ('Stone', 'Élan / 岬 "Ford"', 'Nước 🌊', 'Pā / 海岸')
LONG_LABEL = '界' * 84 + '🌊'  # 256 UTF-8 bytes


def encode(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode("utf-8")


def size(value):
    return len(encode(value))


def invoke(cli, *args, status=0):
    result = subprocess.run([cli, *args], capture_output=True, timeout=180, check=False)
    if result.returncode != status:
        # CLI failures can include real draft identifiers. Keep those in private logs.
        raise RuntimeError(f"{args[0]} returned {result.returncode}: {result.stderr!r}")
    return json.loads(result.stdout if status == 0 else result.stderr)


def payload(draft):
    with ZipFile(draft) as archive:
        if archive.namelist() != [MEMBER]:
            raise ValueError("Expected one generation.json member")
        data = archive.read(MEMBER)  # ZipFile verifies CRC on read.
    if len(data) > LIMIT or json.loads(data)["format"] != 1 or not data.endswith(b"}"):
        raise ValueError("Expected a compact format 1 draft within the limit")
    return data


def capture(cli, folder, count, families, isolates):
    draft = folder / "world.lingva"
    inputs = folder / "input.json"

    def body(value):
        inputs.write_bytes(encode(value))
        return inputs

    specs = [
        {"counts": {"exact": {"families": families, "isolates": isolates}},
         "name": f"{LABELS[index % len(LABELS)]} {index + 1}"}
        for index in range(count)
    ]
    invoke(cli, "create", draft, "--seed", "42", "--sources", body(specs))
    counts = {"created": len(payload(draft))}
    first = invoke(cli, "run", "1", draft)
    counts["generation_pending"] = len(payload(draft))
    invoke(cli, "accept", draft, "--token", first["token"])
    counts["generation_accepted"] = len(payload(draft))
    accepted = invoke(cli, "inspect", draft)
    roots = []
    if len(accepted["sources"]) != count:
        raise ValueError("Unexpected source count")
    for source in accepted["sources"]:
        kinds = Counter(item["kind"] for item in source["lineages"])
        if kinds != {"family": families, **({"isolate": isolates} if isolates else {})}:
            raise ValueError(f"Unexpected Step 1 lineage counts: {kinds}")
        roots.extend(item["id"] for item in source["lineages"] if item["kind"] == "family")
    edits = [
        {"renameLineage": {"lineageID": roots[0], "label": LONG_LABEL}},
        {"protectLineage": {"lineageID": roots[0], "isProtected": True}},
    ]
    edit = invoke(cli, "edit", draft, "--input", body(edits))
    counts["edit_pending"] = len(payload(draft))
    if invoke(cli, "review", draft, "--id", edit["id"]) != edit:
        raise ValueError("The live CLI lost the pending edit on reopen")
    if invoke(cli, "inspect", draft)["sources"] != accepted["sources"]:
        raise ValueError("The pending edit changed the accepted state")
    invoke(cli, "accept", draft, "--token", edit["token"])
    data = payload(draft)
    counts["edit_accepted"] = len(data)
    edited = invoke(cli, "inspect", draft)
    target = next(item for item in edited["sources"][0]["lineages"] if item["id"] == roots[0])
    if target["label"] != LONG_LABEL or not target["isProtected"] or edited["pending"]:
        raise ValueError("The live CLI lost the accepted edit on reopen")
    return counts, roots, draft


def boundary_replay(cli, draft):
    original = draft.read_bytes()
    base = payload(draft)
    expected = invoke(cli, "inspect", draft)
    outcomes = {}
    for length in (LIMIT - 1, LIMIT, LIMIT + 1):
        # Only the disposable copy gets the padding or the rewritten ZIP.
        probe = draft.with_name(f"boundary-{length}.lingva")
        info = ZipInfo(MEMBER, date_time=(2000, 1, 1, 0, 0, 0))
        info.external_attr = 0o100600 << 16
        with ZipFile(probe, mode="x", compression=ZIP_DEFLATED) as archive:
            archive.writestr(info, base + b" " * (length - len(base)), compress_type=ZIP_DEFLATED)
        # Re-read the declared size independently of the calculation.
        with ZipFile(probe) as archive:
            if archive.getinfo(MEMBER).file_size != length:
                raise ValueError("Boundary ZIP size mismatch")
        if length <= LIMIT:
            if invoke(cli, "inspect", probe) != expected:
                raise ValueError("Padding changed the decoded project")
            outcomes[str(length)] = "opened"
        else:
            issue = invoke(cli, "inspect", probe, status=2)
            if (issue["code"], issue["path"]) != ("payloadLimit", [MEMBER]):
                raise ValueError("Expected payloadLimit at generation.json")
            outcomes[str(length)] = issue["code"]
    if draft.read_bytes() != original:
        raise ValueError("Boundary probes changed the original CLI draft")
    return outcomes


def family(root, serial, depth, generation, replacing):
    """Flat records for one deliberately uniform narrow or full family."""
    routes = [""]
    for level in range(depth):
        routes.extend(route + direction for route in routes[:] if len(route) == level
                      for direction in "LR")
    edited = "L" * depth

    def branch_id(index, occurrence):
        # Prefix length matches a project UUID prefix. Ordinals have fixed width.
        ordinal = serial * 100_000 + occurrence * 16 + index
        return f"project-{'0' * 36}:branch:{ordinal:010d}"

    ids = {route: branch_id(index, generation if replacing and route == edited else 0)
           for index, route in enumerate(routes) if route}
    ids[""] = root
    records = [{"children": [ids["L"], ids["R"]], "id": root}]
    for index, route in enumerate(routes[1:]):
        terminal = len(route) == depth
        changed = route == edited and generation % 2 == 1
        records.append({
            "children": [] if terminal else [ids[route + "L"], ids[route + "R"]],
            "id": ids[route],
            "label": LONG_LABEL if changed else LABELS[index % len(LABELS)],
            "origin": "automatic",
            "parent": ids[route[:-1]],
            "protected": changed and not replacing,
            "role": "terminal" if terminal else "split",
            "root": root,
            "route": route,
        })
    return records


def sides(before, after, layout):
    if layout == "subtrees":
        return before, after
    old = {item["id"]: item for item in before}
    new = {item["id"]: item for item in after}
    return ([item for item in before if new.get(item["id"]) != item],
            [item for item in after if old.get(item["id"]) != item])


def change(root, serial, depth, generation, replacing, layout):
    before, after = sides(family(root, serial, depth, generation, replacing),
                          family(root, serial, depth, generation + 1, replacing), layout)
    return {"after": after, "before": before, "root": root}


def review(status, generation, changes):
    return {"changes": changes, "id": f"review-{generation:010d}", "status": status}


def array_size(parts_bytes, count):
    return 2 + parts_bytes + max(count - 1, 0)


def template_report(base_bytes, roots, depth, replacing, edited_count, layout):
    """Compute sizes exactly using representative IDs of each observed byte length."""
    root_lengths = Counter(map(len, roots))
    edited_lengths = Counter(map(len, roots[:edited_count]))
    parities = []
    for parity in (0, 1):
        # All live root IDs use unescaped ASCII. Synthetic branch and review IDs
        # stay the same length across the bounded history, including retirements.
        accepted_bytes = sum(
            (count - edited_lengths[length]) * size(family("r" * length, 1, depth, 0, replacing))
            + edited_lengths[length] * size(family("r" * length, 1, depth, parity, replacing))
            for length, count in root_lengths.items()
        )
        change_bytes = sum(
            count * size(change("r" * length, 1, depth, parity, replacing, layout))
            for length, count in edited_lengths.items()
        )
        changes_growth = array_size(change_bytes, edited_count) - size([])
        pending = size(review("pending", parity, [])) + changes_growth
        history = size(review("applied", parity, [])) + changes_growth
        parities.append((array_size(accepted_bytes, len(roots)), pending, history))

    # Remove the three measured values and the extra opening brace. The
    # closing brace from the appendix replaces the base's closing brace, and
    # a comma joins the two objects.
    scaffold = size({"step2": {"accepted": None, "pending": None, "history": None}}) - 3 * size(None) - 1

    def measure(rounds):
        accepted, pending, _ = parities[rounds % 2]
        history_records = ((rounds + 1) // 2 * parities[0][2]
                           + rounds // 2 * parities[1][2])
        history = array_size(history_records, rounds)
        expanded = base_bytes + scaffold + accepted + pending + history
        return {
            "accepted_bytes": accepted, "pending_bytes": pending, "history_bytes": history,
            "payload_bytes": expanded, "headroom_bytes": LIMIT - expanded,
        }

    first_over = next((rounds for rounds in range(SEARCH_THROUGH + 1)
                       if measure(rounds)["headroom_bytes"] < 0), None)
    samples = set(ROUNDS)
    if first_over is not None:
        samples.update(rounds for rounds in (first_over - 1, first_over, first_over + 1)
                       if 0 <= rounds <= SEARCH_THROUGH)
    return {
        "edited_families": edited_count, "first_over_limit": first_over,
        "rounds": {str(rounds): measure(rounds) for rounds in sorted(samples)},
    }


def project(base_bytes, roots):
    if any(not lineage.isascii() or size(lineage) != len(lineage) + 2 for lineage in roots):
        raise ValueError("The sizing model expects live root IDs to use unescaped ASCII")
    return {
        shape: {
            scope: {
                identity: {
                    layout: template_report(base_bytes, roots, depth, replacement, edited_count, layout)
                    for layout in ("subtrees", "changes")
                }
                for identity, replacement in (("retain", False), ("replace_leaf", True))
            }
            for scope, edited_count in (("first_family", 1), ("all_families", len(roots)))
        }
        for shape, depth in (("narrow", 1), ("full", 3))
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", required=True, type=Path)
    parser.add_argument("--scratch", required=True, type=Path,
                        help="Existing workspace-local directory for disposable drafts")
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    cli = args.cli.resolve(strict=True)
    results = {
        "limit_bytes": LIMIT, "history_rounds_searched_through": SEARCH_THROUGH,
        "cases": {},
    }
    with TemporaryDirectory(prefix="draft-budget-", dir=args.scratch) as temporary:
        for name, (count, families, isolates) in CASES.items():
            folder = Path(temporary) / name
            folder.mkdir()
            measured, roots, draft = capture(cli, folder, count, families, isolates)
            results["cases"][name] = {
                "inputs": {"sources": count, "families_per_source": families,
                           "isolates_per_source": isolates, "seed": 42},
                "format_1_payload_bytes": measured,
                "live_root_id_bytes_histogram": dict(sorted(Counter(map(len, roots)).items())),
                "projected": project(measured["edit_accepted"], roots),
            }
            if name == "typical":
                results["live_limit_check"] = boundary_replay(cli, draft)
    args.output.write_text(json.dumps(results, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
                           encoding="utf-8")


if __name__ == "__main__":
    main()
