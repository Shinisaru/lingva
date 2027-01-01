"""Scoped group, exception, identity and changed-input controls."""

import copy
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import check


class EverydayGroupsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.fixture = check.read_fixture(check.ROOT / check.FIXTURE)
        cls.catalogue = check.verified_comparisons(check.ROOT)
        cls.result = check.report(cls.fixture, cls.catalogue)

    def test_partition_and_exact_prompt_identity(self):
        result = self.result
        self.assertEqual(result["coverage"], {
            "c01_comparison_ids": 1317, "fixture_comparison_ids": 23,
            "author_additions": 1, "outside_fixture": 1294,
        })
        inside = result["fixture_comparisons"]
        outside = set(result["outside_fixture_comparison_ids"])
        self.assertEqual(outside | inside.keys(), self.catalogue.keys())
        self.assertFalse(outside & inside.keys())
        self.assertEqual(inside["1277"]["source_prompt_ids"]["ids"], ["4-330"])
        self.assertEqual(inside["1673"]["source_prompt_ids"]["ids"], ["4-310"])
        self.assertEqual(inside["1474"]["source_prompt_ids"]["ids"], ["1-320"])
        self.assertEqual(inside["645"]["source_prompt_ids"]["ids"], ["1-329"])
        for scene in result["scenarios"].values():
            self.assertEqual(scene["decisions"].keys(), inside.keys() | result["author_additions"].keys())
            self.assertEqual(sum(scene["counts"].values()), 24)

    def test_editable_defaults_and_independent_reasons(self):
        source = self.result["scenarios"]
        before = source["baseline"]["decisions"]
        after = source["remove-fishing"]["decisions"]
        self.assertEqual(source["baseline"]["counts"], {"included": 19, "excluded": 5, "pending": 0})
        self.assertEqual(source["remove-fishing"]["counts"], {"included": 14, "excluded": 10, "pending": 0})
        self.assertEqual({key for key, decision in after.items() if decision["state"] != before[key]["state"]},
                         {"19", "388", "389", "1071", "local:bone-fishhook"})
        fish = after["227"]
        self.assertEqual(fish["state"], "included")
        statuses = {key: value["state"] for key, value in fish["situations"].items()}
        self.assertEqual(statuses, {"food_exchange": "included", "ordinary_discussion": "included",
                                    "river_practice": "excluded"})
        self.assertEqual(fish["situations"]["ordinary_discussion"]["group_reasons"][0]["origin"],
                         "everyday_default")
        self.assertFalse(fish["situations"]["river_practice"]["group_reasons"][0]["active"])
        self.assertEqual(after["19"]["situations"]["river_practice"]["basis"], "group_reason_withdrawn")

    def test_exact_exceptions_and_addition(self):
        decisions = self.result["scenarios"]["baseline"]["decisions"]
        poison = decisions["348"]["situations"]["river_practice"]
        self.assertTrue(poison["group_reasons"][0]["active"])
        self.assertEqual(poison["state"], "excluded")
        self.assertEqual(poison["basis"], "explicit_claim")
        self.assertEqual(decisions["3203"]["state"], "excluded")
        horse = decisions["615"]
        self.assertEqual(horse["state"], "included")
        self.assertEqual(horse["situations"]["reported_knowledge"]["state"], "included")
        self.assertEqual(horse["situations"]["local_presence"]["state"], "excluded")
        self.assertEqual(decisions["1474"]["state"], "included")
        self.assertEqual(decisions["645"]["state"], "excluded")
        self.assertEqual(decisions["1647"]["state"], "excluded")
        self.assertEqual(decisions["1074"]["state"], "excluded")
        self.assertEqual(decisions["local:bone-fishhook"]["state"], "included")
        self.assertEqual(self.result["author_additions"]["local:bone-fishhook"]["comparisons"],
                         {"1071": "narrower", "1074": "related"})

    def test_unknown_and_conflicting_claims_block_without_order_dependence(self):
        scenes = self.result["scenarios"]
        unknown = scenes["uncertain-anatomy"]
        self.assertEqual(unknown["pending_ids"], ["1247"])
        self.assertEqual(unknown["decisions"]["1247"]["situations"]["ordinary_discussion"]["basis"],
                         "explicit_uncertainty")
        conflict = scenes["conflicting-stories"]
        self.assertEqual(conflict["pending_ids"], ["615"])
        detail = conflict["decisions"]["615"]["situations"]["reported_knowledge"]
        self.assertEqual(detail["basis"], "conflicting_claims")
        self.assertEqual({(row["state"], row["protected"]) for row in detail["claims"]},
                         {("included", True), ("excluded", False)})
        fixture = copy.deepcopy(self.fixture)
        fixture["scenarios"]["conflicting-stories"]["claims"].reverse()
        fixture["base_claims"].reverse()
        fixture["groups"] = dict(reversed(list(fixture["groups"].items())))
        for group in fixture["groups"].values():
            group["members"].reverse()
        self.assertEqual(check.report(fixture, self.catalogue), self.result)

    def test_scope_and_identity_mutations(self):
        def changed(mutator, error):
            fixture = copy.deepcopy(self.fixture)
            mutator(fixture)
            with self.assertRaisesRegex(ValueError, error):
                check.report(fixture, self.catalogue)

        changed(lambda f: f["comparisons"]["1277"]["source_prompt_ids"]["ids"].__setitem__(0, "4-310"),
                "changed source prompt IDs")
        changed(lambda f: f["comparisons"].__setitem__("9999999", f["comparisons"]["1247"]),
                "outside the verified C01 set")
        changed(lambda f: f["groups"]["river_fishing"]["members"].append("227"), "distinct members")
        changed(lambda f: f["groups"]["stories"]["members"].append("9999999"), "distinct members")
        changed(lambda f: f["additions"]["local:bone-fishhook"]["comparisons"].__setitem__("9999999", "related"),
                "invalid rationale or scoped comparison link")
        changed(lambda f: f["base_claims"].append(f["base_claims"][0]), "repeated claim ID")
        changed(lambda f: f["scenarios"]["remove-fishing"]["omit_groups"].append("missing"), "group omission")
        changed(lambda f: f["scenarios"]["baseline"].__setitem__("expected_counts",
                    {"included": 18, "excluded": 6, "pending": 0}), "differs from expected")

    def test_cli_no_success_on_missing_or_changed_input(self):
        def failed(*args, expected):
            mode = ["-O"] if sys.flags.optimize else []
            proc = subprocess.run([sys.executable, "-B", *mode, str(check.HERE / "check.py"), *args],
                                  stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False)
            self.assertEqual(proc.returncode, 1)
            self.assertEqual(proc.stdout, b"")
            self.assertIn(expected, proc.stderr)

        failed("--scenario", "missing", expected=b"unknown scenario")
        with tempfile.TemporaryDirectory(dir=check.ROOT / ".build") as tmp:
            root = Path(tmp)
            failed("--root", tmp, expected=b"groups-v1.json")
            fixture = root / check.FIXTURE
            fixture.parent.mkdir(parents=True)
            fixture.write_text('{"version":1,"version":1}')
            failed("--root", tmp, expected=b"duplicate JSON key version")
            fixture.write_bytes((check.ROOT / check.FIXTURE).read_bytes())
            source = root / check.APPLICABILITY
            source.mkdir()
            for name in check.PINS:
                (source / name).write_bytes((check.ROOT / check.APPLICABILITY / name).read_bytes())
            with (source / "results-v1.json").open("ab") as stream:
                stream.write(b"\n")
            failed("--root", tmp, expected=b"results-v1.json: SHA-256 mismatch")


if __name__ == "__main__":
    unittest.main()
