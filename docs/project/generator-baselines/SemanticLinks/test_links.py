"""Public audit observations, exact evidence controls and provenance failures."""

import contextlib
import io
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import links


class SemanticLinksTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.replay = links.build_report(links.ROOT)
        cls.report = cls.replay[0]

    def test_exact_frozen_replay(self):
        overlap = self.report["catalogue_overlap"]
        self.assertEqual(overlap["source_varieties"], 3447)
        self.assertEqual(overlap["contribution_datasets"], 95)
        self.assertEqual(overlap["recorded_glottocodes"], 2163)
        self.assertEqual(overlap["glottocodes_with_repeated_varieties"], 760)
        self.assertEqual(overlap["c01_comparison_ids"], 1317)
        self.assertEqual(overlap["clics_concepticon_ids"], 1730)
        self.assertEqual(overlap["overlap_ids"], 1261)
        self.assertEqual(len(overlap["c01_ids_without_clics_concept"]), 56)
        self.assertEqual(self.report["mechanical_catalogue_screen"], {
            "published_pairs_inside_overlap": 34509,
            "published_linked_form_pairs": 121843,
            "linked_pairs_with_different_form_fields": 8670,
            "pairs_by_directly_matching_recorded_families": {
                "zero": 1674, "one": 26840, "two_or_more": 5995,
            },
        })
        self.assertEqual(links.report_bytes(self.report), (links.ROOT / links.RESULT).read_bytes())

    def test_reviewed_pairs_and_count_scopes(self):
        expected = {
            "15853": (["1673", "1277"], 596, 536, 217, 944, 176, 47, 21, 34, 219, 438, 28, 69),
            "16058": (["1277", "493"], 112, 110, 110, 2060, 71, 6, 10, 71, 112, 224, 28, 67),
            "15854": (["1673", "493"], 13, 13, 13, 1016, 11, 2, 5, 37, 13, 26, 2, 4),
            "2308": (["1803", "906"], 323, 319, 319, 1012, 256, 58, 19, 35, 323, 646, 52, 115),
            "2195": (["420", "1803"], 22, 22, 22, 703, 20, 8, 7, 28, 22, 44, 2, 4),
            "2197": (["420", "906"], 27, 27, 27, 1536, 23, 11, 11, 50, 27, 54, 4, 8),
            "2886": (["1313", "1370"], 433, 430, 430, 688, 319, 60, 18, 24, 433, 866, 72, 183),
            "14520": (["1560", "1634"], 6, 6, 6, 868, 6, 1, 2, 34, 6, 12, 0, 0),
        }
        actual = {}
        for pair in self.report["individually_reviewed_pairs"]:
            covered, direct = pair["covered_varieties"], pair["direct_match_varieties"]
            actual[pair["clics_pair_id"]] = (
                pair["comparison_ids"], pair["published_form_pairs"], pair["published_varieties"]["source_varieties"],
                direct["source_varieties"], covered["source_varieties"], direct["recorded_glottocodes"],
                direct["recorded_families"], direct["contribution_datasets"], covered["contribution_datasets"],
                pair["direct_matching_form_pairs"], pair["direct_matching_source_items"],
                direct["glottocodes_with_repeated_varieties"], direct["varieties_in_repeated_glottocodes"],
            )
            self.assertEqual(pair["covered_varieties_without_direct_match"],
                             covered["source_varieties"] - direct["source_varieties"])
        self.assertEqual(actual, expected)

    def test_individual_controls(self):
        controls = self.report["source_controls"]
        trace = {tuple(form["id"] for form in row["forms"]): row for row in controls["source_form_comparisons"]}
        self.assertEqual(len(trace), 13)
        broad = trace["407-arm-1", "407-hand-1"]
        self.assertTrue(broad["published_link"])
        self.assertFalse(broad["distinct_direct_source_items"])
        self.assertEqual(len({form["local_item_id"] for form in broad["forms"]}), 1)
        separate = trace["407-arm-2", "407-hand-2"]
        self.assertTrue(separate["distinct_direct_source_items"])
        self.assertFalse(separate["equal_ordered_segments"])
        self.assertFalse(separate["published_link"])
        for a, b in [("279-arm-1", "279-hand-1"), ("300-face-1", "300-hundred-1")]:
            self.assertTrue(trace[a, b]["published_link"])
            self.assertTrue(trace[a, b]["distinct_direct_source_items"])

        self.assertTrue(trace["6-arm-1", "6-hand-1"]["equal_original_values"])
        for pair in [("6-arm-1", "6-five-1"), ("6-hand-1", "6-five-1")]:
            self.assertTrue(trace[pair]["published_link"])
            self.assertTrue(trace[pair]["equal_ordered_segments"])
            self.assertFalse(trace[pair]["equal_original_values"])

        moon = [trace[f"{v}-moon-1", f"{v}-month-1"] for v in ("6", "202")]
        self.assertEqual({row["glottocode"] for row in moon}, {"hawa1245"})
        self.assertEqual({row["contribution_id"] for row in moon}, {"wold", "idssegmented"})
        self.assertTrue(all(row["published_link"] and row["distinct_direct_source_items"] for row in moon))

        wood = trace["202-tree-1", "202-wood-1"]
        self.assertTrue(wood["published_link"])
        self.assertTrue(wood["distinct_direct_source_items"])
        self.assertEqual({row["id"]: row["binary_value"]
                          for row in controls["hawaiian_202_wood_tree_values"]["value_rows"]},
                         {"2308-clics4-202": 1, "2308-202": 0})
        forest = controls["hawaiian_202_forest"]
        self.assertEqual(forest["direct_form_ids"], [f"202-forest-{n}" for n in range(1, 5)])
        self.assertFalse(forest["published_forest_tree_or_wood_link"])

    def test_mechanical_form_rejections_and_item_deduplication(self):
        forms = {
            "a": links.Form("v", "1", "item-a", False, "p", "p", "p"),
            "b": links.Form("v", "2", "item-b", False, "p", "ph", "ph"),
            "c": links.Form("v", "2", "item-b", False, "p", "p", "p"),
            "broad": links.Form("v", "2", "item-c", True, "p", "p", "p"),
            "same": links.Form("v", "2", "item-a", False, "p", "p", "p"),
            "no-local-item": links.Form("v", "2", "", False, "p", "p", "p"),
        }
        pair = ("1", "2")
        edge = links.Edge("demo", [("a", key) for key in list(forms)[1:]], (1, 1, 1))
        self.assertEqual(links.check_edge(pair, edge, forms), ({"v"}, {"v"}, 1, 2, 2))
        for changed in [forms["b"]._replace(variety="other"), forms["b"]._replace(segments="b"),
                        forms["b"]._replace(concept="3")]:
            with self.subTest(changed=changed):
                with self.assertRaisesRegex(ValueError, "inconsistent linked forms"):
                    links.check_edge(pair, edge, {**forms, "b": changed})
        with self.assertRaisesRegex(ValueError, "repeated form links"):
            links.linked_pairs({"ID": "demo", "Form_Count": "2",
                                "Forms": "clics4-a/clics4-b clics4-b/clics4-a"})

    def test_queries_preserve_unknown_versus_missing_edge(self):
        for a, b, status in [
            ("906", "1803", "individually_reviewed"),
            ("965", "1862", "screened_only"),
            ("420", "493", "no_published_clics_pair"),
            ("23", "906", "unknown_clics_coverage"),
            ("906", "9" * 5000, "outside_c01"),
        ]:
            with self.subTest(status=status):
                reply = links.query(self.replay, a, b)
                self.assertEqual(reply["status"], status)
                self.assertEqual(reply, links.query(self.replay, b, a))
                if status != "individually_reviewed":
                    self.assertNotIn("evidence", reply)

    def test_cli_errors_and_count_preserving_result_mutation(self):
        def run(*args):
            stdout, stderr = io.StringIO(), io.StringIO()
            with (patch.object(sys, "argv", ["links.py", *args]),
                  contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr)):
                try:
                    code = links.main()
                except SystemExit as error:
                    code = error.code
            self.assertEqual(stdout.getvalue(), "")
            self.assertNotEqual(code, 0)
            return stderr.getvalue()

        for ids in [("0906", "1803"), ("906", "１８０３"), ("906", "906"), ("0", "1803")]:
            with self.subTest(ids=ids):
                self.assertIn("error:", run("--pair", *ids))
        self.assertIn("only be supplied once", run("--pair", "906", "1803", "--pair", "420", "1803"))

        with tempfile.TemporaryDirectory(dir=links.ROOT / ".build") as tmp:
            result = Path(tmp) / links.RESULT
            result.parent.mkdir(parents=True)
            data = json.loads(links.report_bytes(self.report))
            a, b = data["individually_reviewed_pairs"][:2]
            # Exchange only the comparison identity fields. Every total remains identical.
            a["comparison_ids"], b["comparison_ids"] = b["comparison_ids"], a["comparison_ids"]
            result.write_bytes(links.report_bytes(data))
            with patch.object(links, "build_report", return_value=self.replay):
                self.assertIn("differs from verified source replay", run("--root", tmp, "--pair", "906", "1803"))

    def test_missing_and_mutated_pins(self):
        with tempfile.TemporaryDirectory(dir=links.ROOT / ".build") as tmp:
            root = Path(tmp)
            c01 = root / links.BASELINES / "C01"
            c01.mkdir(parents=True)
            with self.assertRaises(FileNotFoundError):
                links.catalogue(root)
            path = c01 / "sources-v1.json"
            original = (links.ROOT / links.BASELINES / "C01/sources-v1.json").read_bytes()
            path.write_bytes(original.replace(b"IDS CLDF v4.4", b"IDS CLDF v3.0"))
            with self.assertRaisesRegex(ValueError, "sources-v1.json: SHA-256 mismatch"):
                links.catalogue(root)

            cache = root / links.CLICS_BASE
            cache.mkdir(parents=True)
            with self.assertRaises(FileNotFoundError):
                next(links.rows(root, "languages"))
            path = cache / "languages.csv"
            raw = (links.ROOT / links.CLICS_BASE / path.name).read_bytes()
            path.write_bytes(raw.replace(b"\r\n", b"\n"))
            self.assertEqual(next(links.rows(root, "languages"))["ID"], "1")
            path.write_bytes(raw.replace(b"\r\n", b"\n").replace(b"hawa1245", b"hawa1246", 1))
            with self.assertRaisesRegex(ValueError, "languages.csv: SHA-256 mismatch"):
                next(links.rows(root, "languages"))
            path = cache / "colexifications.csv.zip"
            shutil.copyfile(links.ROOT / links.CLICS_BASE / path.name, path)
            with path.open("ab") as stream:
                stream.write(b"altered")
            with self.assertRaisesRegex(ValueError, "colexifications.csv.zip: SHA-256 mismatch"):
                next(links.rows(root, "colexifications"))


if __name__ == "__main__":
    unittest.main()
