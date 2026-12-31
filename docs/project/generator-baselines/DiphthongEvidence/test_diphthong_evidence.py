"""Check the exact movement proxy, report integrity and author comparisons."""

from copy import deepcopy
from fractions import Fraction
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import diphthong_evidence as evidence


TABLE = json.loads((evidence.HERE / "diphthongs-v1.json").read_bytes())


class DiphthongEvidenceTests(unittest.TestCase):
    def temporary_directory(self):
        scratch = evidence.ROOT / ".build/C02DiphthongEvidence"
        scratch.mkdir(parents=True, exist_ok=True)
        return tempfile.TemporaryDirectory(dir=scratch)

    def invoke(self, *args):
        command = [sys.executable, "-B"]
        if sys.flags.optimize:
            command.append("-O")
        command.extend([evidence.__file__, *args])
        return subprocess.run(command, capture_output=True, text=True, check=False)

    def test_denominators_bands_and_complete_set_counts(self):
        study = TABLE["sample"]
        self.assertEqual((study["inventory_count"], study["excluded_uncoded_inventories"],
                          study["coded_inventory_denominator"], study["positive_inventory_denominator"],
                          study["zero_proxy_matches"]), (3020, 2, 3018, 321, 2697))
        self.assertEqual((study["coded_glottocodes"], study["positive_glottocode_denominator"],
                          study["glottocodes_with_positive_and_zero"]), (2184, 243, 76))
        sizes = TABLE["size_counts"]
        bands = sizes["positive_size_bands"]
        self.assertEqual(sizes["positive_quartiles"], [2, 4, 6])
        self.assertEqual(sizes["maximum_observed_count"], 31)
        self.assertEqual([bands[band]["count"] for band in evidence.BANDS], [86, 133, 102])
        self.assertEqual([bands[band]["equal_positive_glottocode_mass"] for band in evidence.BANDS],
                         ["1979/30", "8039/84", "34159/420"])
        self.assertEqual(sum(Fraction(row["equal_positive_glottocode_mass"]) for row in bands.values()), 243)
        self.assertEqual([TABLE["sensitivity"][mode]["positive_bands"]
                          for mode in ("base pairs", "keep quality marks", "exact", "include marginal")],
                         [[86, 133, 102], [82, 132, 107], [75, 126, 120], [86, 135, 102]])
        complete = TABLE["movement_sets"]["complete_sets"]
        self.assertEqual(len({tuple(row["movements"]) for row in complete}), 239)
        self.assertTrue(all(row["movements"] for row in complete))
        self.assertEqual(sum(row["count"] for row in complete), 321)
        self.assertEqual(sum(row["count"] == 1 for row in complete), 204)
        self.assertEqual(sum(3 <= len(row["movements"]) <= 5 for row in complete), 95)
        for size, count in sizes["histogram"].items():
            if size != "0":
                self.assertEqual(sum(row["count"] for row in complete if len(row["movements"]) == int(size)), count)

    def test_published_edits_distinguish_exact_from_strict_containment(self):
        for requested, matching, containing, strict, band in (
            (["au", "ai"], 11, 86, 75, "small"),
            (["oi", "ai", "au"], 1, 31, 30, "medium"),
            (["au", "eu", "ai"], 0, 25, 25, "medium"),
        ):
            with self.subTest(requested=requested):
                result = evidence.compare_movements(TABLE, requested)
                self.assertEqual(result["movements"], sorted(requested))
                self.assertEqual(result["positive_inventory_denominator"], 321)
                self.assertEqual((result["exact_count"], result["containing_count"],
                                  result["strict_containing_count"], result["size_band"]),
                                 (matching, containing, strict, band))
        by_id = {row["inventory_id"]: row for row in TABLE["examples"]}
        self.assertEqual(by_id["1144"]["movements"], ["ai", "au", "oi"])
        self.assertEqual(by_id["1144"]["url"], "https://phoible.org/inventories/view/1144")

    def test_ordered_pairs_do_not_alias_reverse_or_close_labels(self):
        for requested, exact, containing in (
            (["ia", "ua"], 2, 54),
            (["ai", "au", "io"], 0, 6),
            (["ai"], 2, 112),
            (["ia"], 1, 72),
            (["ai", "ia"], 0, 26),
        ):
            with self.subTest(requested=requested):
                row = evidence.compare_movements(TABLE, requested)
                self.assertEqual((row["exact_count"], row["containing_count"]), (exact, containing))
        unseen = evidence.compare_movements(TABLE, ["ɶy"])
        self.assertEqual((unseen["exact_count"], unseen["containing_count"]), (0, 0))
        self.assertEqual(unseen["individual_movement_counts"], {"ɶy": 0})
        self.assertEqual(unseen["positive_inventory_denominator"], 321)

    def test_unavailable_input_cannot_masquerade_as_observed_zero(self):
        for requested in (["aj"], ["aa"], ["aiː"], ["ãu"], ["AI"], ["?"], ["unknown"], ["a i"]):
            with self.subTest(requested=requested), self.assertRaisesRegex(ValueError, "two different vowel"):
                evidence.compare_movements(TABLE, requested)
        with self.assertRaisesRegex(ValueError, "duplicate movement"):
            evidence.compare_movements(TABLE, ["ai", "au", "ai"])
        with self.assertRaisesRegex(ValueError, "at least one ordered movement"):
            evidence.compare_movements(TABLE, [])

    def test_label_variants_collapse_only_within_the_same_direction_and_no_endpoint_gate(self):
        labels = {
            1: {"aɪ": ("aɪ", False), "aɪː": ("aɪ", False), "ãɪ": ("aɪ", False),
                "ɪa": ("ɪa", False), "au": ("au", True)},
            2: {"oi": ("oi", True)},
        }
        groups = evidence.inventory_sets(labels)
        self.assertEqual(groups, {1: {"aɪ", "ɪa"}, 2: set()})
        self.assertEqual(evidence.unmatched_endpoints(groups[1], {"ɪ"}), {"a"})
        self.assertEqual(evidence.unmatched_endpoints(groups[2], set()), set())
        rp = next(row for row in TABLE["examples"] if row["inventory_id"] == "2252")
        self.assertEqual(rp["unmatched_standalone_base_letters"], ["a"])
        self.assertTrue({"aɪ", "aʊ"} <= set(rp["movements"]))
        self.assertEqual(TABLE["endpoints"]["positive_inventories_with_unmatched_standalone_base_letter"], 116)

    def test_positive_code_weights_exclude_zero_proxy_matches_from_denominators(self):
        movements = {
            "one": {"ai"}, "two": {"ai", "au", "eu"}, "three": set(), "four": {"ai"},
            "five": {"ai", "au", "eu", "oi", "io", "ia"}, "six": set(),
        }
        codes = {"one": "x", "two": "x", "three": "x", "four": "y", "five": "z", "six": "EMPTY"}
        report = evidence.bands_with_positive_code_weights(movements, codes)
        self.assertEqual([report[band]["count"] for band in evidence.BANDS], [2, 1, 1])
        self.assertEqual([report[band]["equal_positive_glottocode_mass"] for band in evidence.BANDS],
                         ["3/2", "1/2", "1"])

    def test_changed_source_identity_and_count_preserving_aggregate_edits_fail(self):
        with self.temporary_directory() as folder:
            temp = Path(folder)
            pins = {}
            for path, digest in evidence.SOURCE_PINS.items():
                target = temp / path.relative_to(evidence.PROJECT)
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(path.read_bytes())
                pins[target] = digest
            with patch.object(evidence, "PROJECT", temp), patch.object(evidence, "SOURCE_PINS", pins):
                for path in pins:
                    original = path.read_bytes()
                    path.write_bytes(original + b"\n")
                    with self.subTest(path=path.name), self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                        evidence.load_sources()
                    path.write_bytes(original)
        changed = deepcopy(TABLE)
        row = next(row for row in changed["movement_sets"]["complete_sets"] if row["movements"] == ["ai", "au", "oi"])
        row["movements"] = ["ai", "au", "eu"]
        with patch.object(evidence, "build_report", return_value=changed):
            with self.assertRaisesRegex(ValueError, "diphthongs-v1.json: differs"):
                evidence.verify(evidence.ROOT)

    def test_cli_fails_closed_for_missing_or_misidentified_phoible_and_empty_query(self):
        with self.temporary_directory() as folder:
            for corrupt in (False, True):
                if corrupt:
                    (Path(folder) / "phoible.csv").write_bytes(b"InventoryID,Glottocode\n1,x\n")
                with self.subTest(corrupt=corrupt):
                    result = self.invoke(folder)
                    self.assertEqual(result.returncode, 1)
                    self.assertEqual(result.stdout, "")
                    self.assertIn("phoible.csv", result.stderr)
                    if corrupt:
                        self.assertIn("SHA-256 mismatch", result.stderr)
        empty = self.invoke("--movements")
        self.assertEqual(empty.returncode, 2)
        self.assertEqual(empty.stdout, "")
        self.assertIn("--movements", empty.stderr)


    def test_cli_rejects_repeated_movement_options(self):
        for second in ("au", "ai"):
            with self.subTest(second=second):
                result = self.invoke("--movements", "ai", "--movements", second)
                self.assertEqual(result.returncode, 2)
                self.assertEqual(result.stdout, "")
                self.assertIn("--movements may be supplied only once", result.stderr)


if __name__ == "__main__":
    unittest.main()
