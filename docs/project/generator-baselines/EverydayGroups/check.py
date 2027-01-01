"""Verify the bounded C03 editorial fixture and display its scoped decisions."""

import argparse
import hashlib
import json
import re
import runpy
import sys
from collections import Counter, defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
BASELINES = Path("docs/project/generator-baselines")
FIXTURE = BASELINES / "EverydayGroups/groups-v1.json"
APPLICABILITY = BASELINES / "ApplicabilityEvidence"
PINS = {
    "applicability.py": "2d084a484914529ee6506c30552aa82df9694b9f63ebfef5e1cd9a9beb440093",
    "results-v1.json": "9a06edb359f1dbc91bf92046defb3a8724994525cc192d07df563b7f05039105",
}
STATES = ("included", "excluded", "pending")
SLUG = re.compile(r"[a-z][a-z0-9]*(?:[-_][a-z0-9]+)*")


def unique_keys(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key {key}")
        result[key] = value
    return result


def read_fixture(path):
    return json.loads(path.read_bytes(), object_pairs_hook=unique_keys)


def verified_comparisons(root):
    paths = {name: root / APPLICABILITY / name for name in PINS}
    for name, path in paths.items():
        if hashlib.sha256(path.read_bytes()).hexdigest() != PINS[name]:
            raise ValueError(f"{path}: SHA-256 mismatch")
    audit = runpy.run_path(str(paths["applicability.py"]))
    report = audit["build_report"](root)
    if audit["report_bytes"](report) != paths["results-v1.json"].read_bytes():
        raise ValueError("applicability result differs from pinned C01 and WOLD replay")
    return report["comparisons"]


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def fields(value, names, path):
    require(isinstance(value, dict) and value.keys() == set(names.split()), f"{path}: invalid fields")


def token(value):
    return isinstance(value, str) and SLUG.fullmatch(value) is not None


def text(value):
    return isinstance(value, str) and bool(value.strip())


def distinct_ids(values, known):
    return (isinstance(values, list) and all(isinstance(value, str) and value in known for value in values)
            and len(values) == len(set(values)))


def claims_checked(claims, meanings, path, seen=()):
    require(isinstance(claims, list), f"{path}: expected a list of claims")
    identities = set(seen)
    for i, row in enumerate(claims):
        here = f"{path}/{i}"
        fields(row, "id meaning situation state reason protected", here)
        key = row["id"]
        require(token(key) and key not in identities, f"{here}/id: invalid or repeated claim ID")
        identities.add(key)
        require(isinstance(row["meaning"], str) and row["meaning"] in meanings,
                f"{here}/meaning: outside the fixture")
        require(token(row["situation"]) and row["state"] in STATES and text(row["reason"])
                and type(row["protected"]) is bool, f"{here}: invalid situation, state, reason or protection")
    return identities


def check_fixture(fixture, catalogue):
    fields(fixture, "version scope comparisons additions groups base_claims scenarios", "fixture")
    require(type(fixture["version"]) is int and fixture["version"] == 1, "fixture: unknown version")
    fields(fixture["scope"], "ancestor stage", "scope")
    require(all(map(token, fixture["scope"].values())), "scope: invalid ancestor or stage")
    for section in ("comparisons", "additions", "groups", "scenarios"):
        require(isinstance(fixture[section], dict) and fixture[section], f"{section}: expected nonempty object")

    for key, record in fixture["comparisons"].items():
        fields(record, "label source_prompt_ids", f"comparisons/{key}")
        require(key in catalogue, f"comparisons/{key}: outside the verified C01 set")
        require(text(record["label"]) and record["source_prompt_ids"] == catalogue[key]["source_prompt_ids"],
                f"comparisons/{key}: missing label or changed source prompt IDs")
    for key, record in fixture["additions"].items():
        fields(record, "label reason comparisons", f"additions/{key}")
        require(key.startswith("local:") and token(key.removeprefix("local:")) and key not in catalogue,
                f"additions/{key}: expected a distinct local meaning ID")
        related = record["comparisons"]
        require(text(record["label"]) and text(record["reason"]) and isinstance(related, dict) and related
                and all(k in fixture["comparisons"] and v in ("narrower", "related") for k, v in related.items()),
                f"additions/{key}: invalid rationale or scoped comparison link")

    meanings = fixture["comparisons"].keys() | fixture["additions"].keys()
    accounted = set()
    for key, group in fixture["groups"].items():
        fields(group, "origin situation reason members", f"groups/{key}")
        require(token(key) and group["origin"] in ("everyday_default", "authored_group")
                and token(group["situation"]) and text(group["reason"])
                and distinct_ids(group["members"], meanings) and group["members"],
                f"groups/{key}: invalid origin, situation, reason or distinct members")
        accounted.update(group["members"])
    base = claims_checked(fixture["base_claims"], meanings, "base_claims")
    accounted.update(row["meaning"] for row in fixture["base_claims"])
    require(accounted == meanings, "fixture: a meaning needs a group or base claim")
    for key, scene in fixture["scenarios"].items():
        fields(scene, "omit_groups claims expected_counts", f"scenarios/{key}")
        require(token(key) and distinct_ids(scene["omit_groups"], fixture["groups"]),
                f"scenarios/{key}: invalid name or group omission")
        claims_checked(scene["claims"], meanings, f"scenarios/{key}/claims", base)
        expected = scene["expected_counts"]
        fields(expected, "included excluded pending", f"scenarios/{key}/expected_counts")
        require(all(type(value) is int and value >= 0 for value in expected.values())
                and sum(expected.values()) == len(meanings), f"scenarios/{key}: invalid partition counts")


def situation_decision(groups, claims):
    explicit = {claim["state"] for claim in claims}
    if len(explicit) > 1:
        state, basis = "pending", "conflicting_claims"
    elif explicit:
        state = next(iter(explicit))
        basis = "explicit_uncertainty" if state == "pending" else "explicit_claim"
    elif any(group["active"] for group in groups):
        state, basis = "included", "group_reason"
    else:
        state, basis = "excluded", "group_reason_withdrawn"
    return {
        "state": state,
        "basis": basis,
        "group_reasons": sorted(groups, key=lambda group: group["id"]),
        "claims": sorted(claims, key=lambda claim: claim["id"]),
    }


def evaluate(fixture, scene):
    # Every reason is scoped to the displayed ancestor, stage, meaning and situation.
    groups, claims = defaultdict(list), defaultdict(list)
    for group_id, group in fixture["groups"].items():
        for meaning in group["members"]:
            groups[meaning, group["situation"]].append({
                "id": group_id,
                "origin": group["origin"],
                "reason": group["reason"],
                "active": group_id not in scene["omit_groups"],
            })
    for claim in fixture["base_claims"] + scene["claims"]:
        claims[claim["meaning"], claim["situation"]].append(claim)

    by_meaning = defaultdict(dict)
    for meaning, situation in sorted(groups.keys() | claims.keys()):
        slot = (meaning, situation)
        by_meaning[meaning][situation] = situation_decision(groups.get(slot, []), claims.get(slot, []))

    decisions = {}
    for key, situations in by_meaning.items():
        states = {slot["state"] for slot in situations.values()}
        overall = next(state for state in ("pending", "included", "excluded") if state in states)
        decisions[key] = {"state": overall, "situations": situations}
    counts = Counter(item["state"] for item in decisions.values())
    return {
        "counts": {state: counts[state] for state in STATES},
        "decisions": decisions,
        "pending_ids": [key for key, item in decisions.items() if item["state"] == "pending"],
    }


def report(fixture, catalogue, scenario=None):
    check_fixture(fixture, catalogue)
    all_scenarios = {}
    for key, scene in fixture["scenarios"].items():
        data = evaluate(fixture, scene)
        require(data["counts"] == scene["expected_counts"],
                f"scenarios/{key}: observed partition {data['counts']} differs from expected counts")
        all_scenarios[key] = data
    require(scenario is None or scenario in all_scenarios, f"unknown scenario {scenario!r}")
    outside = sorted(catalogue.keys() - fixture["comparisons"].keys(), key=int)
    return {
        "version": fixture["version"],
        "scope": fixture["scope"],
        "fixture_comparisons": fixture["comparisons"],
        "author_additions": fixture["additions"],
        "outside_fixture_comparison_ids": outside,
        "coverage": {
            "c01_comparison_ids": len(catalogue),
            "fixture_comparison_ids": len(fixture["comparisons"]),
            "outside_fixture": len(outside),
            "author_additions": len(fixture["additions"]),
        },
        "scenarios": all_scenarios if scenario is None else {scenario: all_scenarios[scenario]},
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--root", type=Path, default=ROOT, help="checkout with verified C01 and WOLD inputs")
    parser.add_argument("--scenario", help="display just one of the checked scenarios")
    args = parser.parse_args()
    try:
        fixture = read_fixture(args.root / FIXTURE)
        result = report(fixture, verified_comparisons(args.root), args.scenario)
    except (OSError, ValueError, KeyError) as error:
        print(f"everyday groups: {error}", file=sys.stderr)
        return 1
    print(json.dumps(result, indent=2, ensure_ascii=False, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
