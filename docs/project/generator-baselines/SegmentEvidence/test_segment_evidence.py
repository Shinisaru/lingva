"""Test exact PHOIBLE counts, denominators and evidence withdrawal."""

from collections import Counter, defaultdict
from copy import deepcopy
from itertools import combinations
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import segment_evidence as evidence


TABLE = json.loads((evidence.HERE / "segments-v1.json").read_bytes())
LENGTH = TABLE["five_quality_length"]


class SegmentEvidenceTests(unittest.TestCase):
    def temporary_directory(self):
        scratch = evidence.ROOT / ".build/C02SegmentEvidence"
        scratch.mkdir(parents=True, exist_ok=True)
        return tempfile.TemporaryDirectory(dir=scratch)

    def test_published_pair_cells_and_all_conditional_denominators(self):
        controls = {
            "b/ɡ": ([1596, 283, 73, 1066], [1879, 1139, 1669, 1349],
                    ["10562479/12385916", "132055/1948561", "10562479/11090699", "1823437/9089461"]),
            "e/o": ([1668, 163, 146, 1041], [1831, 1187, 1814, 1204],
                    ["11714146/12850127", "855096/7330033", "5857073/6284621", "162283/1087274"]),
            "iː/uː": ([859, 96, 22, 2041], [955, 2063, 881, 2137],
                      ["1622484/1780663", "32956/3723017", "405621/413860", "158179/3848240"]),
        }
        for pair, (cells, denominators, weighted_proportions) in controls.items():
            with self.subTest(pair=pair):
                report = TABLE["pairs"][pair]
                self.assertEqual([report["joint_cells"][key]["count"]
                                  for key in ("both", "first_only", "second_only", "neither")], cells)
                conditions = [report["conditionals"][direction][state]
                              for direction in ("second_given_first", "first_given_second")
                              for state in ("listed", "unlisted")]
                self.assertEqual([row["count"] for row in conditions], [cells[0], cells[2], cells[0], cells[1]])
                self.assertEqual([row["denominator"] for row in conditions], denominators)
                self.assertEqual([row["equal_glottocode_proportion"] for row in conditions], weighted_proportions)

    def test_equal_code_mass_weights_descriptions_without_unioning_labels(self):
        coded = {"one": "x", "two": "x", "three": "y", "four": "z"}
        sounds = {"one": {"b"}, "two": {"ɡ"}, "three": {"b", "ɡ"}, "four": set()}
        report = evidence.pair_evidence(coded, sounds, "b", "ɡ")
        self.assertEqual(report["joint_cells"], {
            "both": {"count": 1, "equal_glottocode_mass": "1"},
            "first_only": {"count": 1, "equal_glottocode_mass": "1/2"},
            "second_only": {"count": 1, "equal_glottocode_mass": "1/2"},
            "neither": {"count": 1, "equal_glottocode_mass": "1"},
        })
        conditions = report["conditionals"]["second_given_first"]
        self.assertEqual(conditions["listed"], {
            "count": 1, "denominator": 2, "proportion": "1/2", "equal_glottocode_count": "1",
            "equal_glottocode_denominator": "3/2", "equal_glottocode_proportion": "2/3",
        })
        self.assertEqual(conditions["unlisted"]["equal_glottocode_proportion"], "1/3")
        empty = evidence.pair_evidence({"one": "x"}, {"one": set()}, "b", "ɡ")
        self.assertEqual(empty["conditionals"]["first_given_second"]["listed"]["denominator"], 0)
        self.assertIsNone(empty["conditionals"]["first_given_second"]["listed"]["proportion"])
        self.assertIsNone(empty["conditionals"]["first_given_second"]["listed"]["equal_glottocode_proportion"])

    def test_missingness_and_marginality_partitions(self):
        sample = TABLE["sample"]
        self.assertEqual((sample["inventory_count"], sample["uncoded_inventories"],
                          sample["coded_inventory_denominator"], sample["weighting_group_denominator"]),
                         (3020, 2, 3018, 2184))
        self.assertEqual(sample["row_outcomes"], {
            "excluded_uncoded_inventory": 64,
            "excluded_tone_in_coded_inventory": 2147,
            "excluded_marginal_consonant_or_vowel_in_coded_inventory": 1338,
            "retained_nonmarginal_consonant_or_vowel": 81291,
            "retained_unknown_marginality_consonant_or_vowel": 20627,
        })
        self.assertEqual(sum(sample["row_outcomes"].values()), sample["source_rows"])
        self.assertEqual(sample["duplicate_identical_label_rows"], 5)
        status = sample["target_label_inventory_counts_by_marginality"]
        self.assertEqual(status["b"], {"nonmarginal": 1524, "unknown": 355})
        self.assertEqual(status["ɡ"], {"nonmarginal": 1379, "unknown": 290})

        rows = [
            {"InventoryID": inventory, "Glottocode": code, "SegmentClass": kind,
             "Marginal": marginal, "Phoneme": label}
            for inventory, code, kind, marginal, label in (
                ("1", "NA", "consonant", "NA", "b"),
                ("2", "x", "tone", "TRUE", "b"),
                ("2", "x", "consonant", "TRUE", "ɡ"),
                ("3", "y", "consonant", "NA", "b"),
                ("3", "y", "consonant", "NA", "b"),
                ("4", "z", "consonant", "FALSE", "b"),
            )
        ]
        counts, target_status = Counter(), defaultdict(set)
        self.assertEqual(list(evidence.audit_rows(rows, counts, target_status)), rows)
        self.assertEqual([counts[outcome] for outcome in evidence.ROW_OUTCOMES], [1, 1, 1, 1, 2])
        self.assertEqual(dict(target_status), {("b", "NA"): {"3"}, ("b", "FALSE"): {"4"}})

    def test_all_32_exact_counterpart_sets_keep_observed_and_zero_distinct(self):
        expected = {
            (): 157, ("aː",): 4, ("aː", "eː", "oː"): 1, ("aː", "iː", "uː"): 3,
            ("aː", "eː", "iː", "oː"): 1, ("aː", "eː", "iː", "uː"): 1,
            ("aː", "iː", "oː", "uː"): 1, ("aː", "eː", "iː", "oː", "uː"): 108,
        }
        self.assertEqual({tuple(row["labels"]): row["count"] for row in LENGTH["observed_long_sets"]}, expected)
        self.assertEqual(LENGTH["class_counts"], {"none": 157, "partial": 11, "all": 108})
        self.assertEqual((LENGTH["coded_inventory_denominator"], LENGTH["inventory_denominator"],
                          LENGTH["eligible_distinct_glottocodes"]), (3018, 276, 245))
        self.assertEqual(LENGTH["exclusions"], {
            "extra_labels_only": 1158, "missing_base_only": 374, "missing_base_and_extra_labels": 1210,
        })
        for size in range(len(evidence.LONG_VOWELS) + 1):
            for subset in combinations(evidence.LONG_VOWELS, size):
                with self.subTest(subset=subset):
                    supplied = [*reversed(subset), *reversed(evidence.BASIC_VOWELS)]
                    result = evidence.compare_length(LENGTH, supplied)
                    self.assertEqual(result["status"], "available")
                    self.assertEqual(result["count"], expected.get(subset, 0))
                    self.assertEqual(result["inventory_denominator"], 276)
                    self.assertEqual(result["long_labels"], list(subset))

    def test_changed_vowels_withdraw_the_five_quality_sample_without_aliases(self):
        basic = list(evidence.BASIC_VOWELS)
        for supplied, missing, extra in (
            (["aː", *basic[1:]], ["a"], []),
            (["ã", *basic[1:]], ["a"], ["ã"]),
            (["a\u0303", *basic[1:]], ["a"], ["a\u0303"]),
            ([*basic, "ɛ"], [], ["ɛ"]),
            ([*basic, "i:", "oː"], [], ["i:"]),
            (["i", "u"], ["a", "e", "o"], []),
        ):
            with self.subTest(supplied=supplied):
                self.assertEqual(evidence.compare_length(LENGTH, supplied), {
                    "status": "unavailable", "reason": "five_quality_premise",
                    "missing_base_labels": missing, "extra_vowel_labels": extra,
                })
        with self.assertRaisesRegex(ValueError, "nonempty and unique"):
            evidence.compare_length(LENGTH, [*basic, "a"])

    def test_pair_lookup_uses_exact_ipa_strings_and_reports_both_directions(self):
        labels = ["b", "g", "e\u0303", "o", "i:", "uː"]
        result = evidence.compare_pairs(TABLE["pairs"], labels)
        self.assertEqual([result[pair]["joint_cell"] for pair in ("b/ɡ", "e/o", "iː/uː")],
                         ["first_only", "second_only", "second_only"])
        first = result["b/ɡ"]
        self.assertEqual(first["count"], 283)
        self.assertEqual((first["second_given_first"]["count"], first["second_given_first"]["denominator"]),
                         (1596, 1879))
        self.assertEqual((first["first_given_second"]["count"], first["first_given_second"]["denominator"]),
                         (283, 1349))
        actual = evidence.compare_pairs(TABLE["pairs"], ["ɡ", "o", "e", "iː", "uː"])
        self.assertEqual([actual[pair]["joint_cell"] for pair in ("b/ɡ", "e/o", "iː/uː")],
                         ["second_only", "both", "both"])

    def test_changed_source_identity_and_count_preserving_aggregate_edits_fail(self):
        with self.temporary_directory() as folder:
            temp = Path(folder)
            for name in evidence.SOURCE_PINS:
                (temp / name).write_bytes((evidence.SOURCES / name).read_bytes())
            with patch.object(evidence, "SOURCES", temp):
                for name in evidence.SOURCE_PINS:
                    path = temp / name
                    original = path.read_bytes()
                    path.write_bytes(original + b"\n")
                    with self.subTest(name=name), self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                        evidence.load_source()
                    path.write_bytes(original)
        changed = deepcopy(TABLE)
        sets = changed["five_quality_length"]["observed_long_sets"]
        sets[1]["count"], sets[2]["count"] = sets[2]["count"], sets[1]["count"]
        with patch.object(evidence, "build_report", return_value=changed):
            with self.assertRaisesRegex(ValueError, "segments-v1.json: differs"):
                evidence.verify(evidence.ROOT)

    def test_cli_requires_separate_segment_and_vowel_queries(self):
        command = [sys.executable, "-B"]
        if sys.flags.optimize:
            command.append("-O")
        command.extend([evidence.__file__, "--segments", "a", "e", "i", "o", "u", "iː",
                        "--vowels", "a", "e", "i", "o", "u"])
        result = subprocess.run(command, capture_output=True, text=True, check=False)
        self.assertEqual(result.returncode, 2)
        self.assertEqual(result.stdout, "")
        self.assertIn("not allowed with argument", result.stderr)

    def test_cli_fails_closed_for_missing_or_misidentified_phoible(self):
        with self.temporary_directory() as folder:
            command = [sys.executable, "-B"]
            if sys.flags.optimize:
                command.append("-O")
            command.extend([evidence.__file__, folder])
            for corrupt in (False, True):
                if corrupt:
                    (Path(folder) / "phoible.csv").write_bytes(b"InventoryID,Glottocode\n1,x\n")
                with self.subTest(corrupt=corrupt):
                    result = subprocess.run(command, capture_output=True, text=True, check=False)
                    self.assertEqual(result.returncode, 1)
                    self.assertEqual(result.stdout, "")
                    self.assertIn("phoible.csv", result.stderr)
                    if corrupt:
                        self.assertIn("SHA-256 mismatch", result.stderr)


if __name__ == "__main__":
    unittest.main()
