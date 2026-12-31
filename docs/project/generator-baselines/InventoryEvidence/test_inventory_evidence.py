"""Reproduce the inventory controls and reject unsupported comparisons."""

from copy import deepcopy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import inventory_evidence as evidence


TABLE = json.loads((evidence.HERE / "inventory-v1.json").read_bytes())


class InventoryEvidenceTests(unittest.TestCase):
    def temporary_directory(self):
        scratch = evidence.ROOT / ".build/C02InventoryEvidence"
        scratch.mkdir(parents=True, exist_ok=True)
        return tempfile.TemporaryDirectory(dir=scratch)

    def test_size_tables_keep_both_denominators_and_all_declared_cells(self):
        wals = TABLE["wals"]
        join = wals["joint_size_bands"]
        self.assertEqual(list(wals["size_bands"]["1A"]["code_counts"].values()), [89, 122, 201, 94, 57])
        self.assertEqual(list(wals["size_bands"]["2A"]["code_counts"].values()), [93, 287, 184])
        self.assertEqual([list(row.values()) for row in join["cells"].values()],
                         [[14, 53, 22], [19, 75, 28], [30, 84, 86], [15, 42, 36], [13, 31, 12]])
        self.assertEqual([row["missing_counterpart"] for row in join["consonant_band_denominators"].values()],
                         [0, 0, 1, 1, 1])
        self.assertEqual([row["missing_counterpart"] for row in join["vowel_band_denominators"].values()],
                         [2, 2, 0])
        self.assertEqual(join["coverage"], {
            "matched": 560, "consonants_only": 3, "vowels_only": 4,
            "neither_in_study_cohort": 61, "neither_in_registry": 3006,
        })

    def test_zero_joint_cell_is_distinct_from_an_unmatched_row(self):
        bands = {"1A": {"code_counts": {"1A-1": 2}}, "2A": {"code_counts": {"2A-1": 1, "2A-2": 1}}}
        wals = {
            "pairwise_joins": {"1A/2A": {"matched": 1, "cells": {"1A-1/2A-1": 1}}},
            "study_cohort": {"language_ids": 3},
            "input_rows": {"languages": 4},
        }
        report = evidence.joint_size_bands(wals, bands)
        self.assertEqual(report["cells"]["1A-1"], {"2A-1": 1, "2A-2": 0})
        self.assertEqual(report["consonant_band_denominators"]["1A-1"],
                         {"observed": 2, "matched": 1, "missing_counterpart": 1})
        self.assertEqual(report["vowel_band_denominators"]["2A-2"],
                         {"observed": 1, "matched": 0, "missing_counterpart": 1})

    def test_genus_weights_are_normalized_across_the_whole_feature_sample(self):
        rows = [("A", "both"), ("A", "predictor"), ("A", "outcome"), ("B", "predictor"), ("C", "none")]
        report = evidence.pattern_contrast(rows, ("both", "predictor"), ("both", "outcome"))
        self.assertEqual(report["genera"], 3)
        self.assertEqual(report["predictor_present"], {
            "count": 1, "denominator": 3, "genus_weighted_count": "1/3",
            "genus_weighted_denominator": "5/3", "genus_weighted_proportion": "1/5",
        })
        self.assertEqual(report["predictor_absent"], {
            "count": 1, "denominator": 2, "genus_weighted_count": "1/3",
            "genus_weighted_denominator": "4/3", "genus_weighted_proportion": "1/4",
        })
        empty = evidence.pattern_contrast([("A", "none")], ("both", "predictor"), ("both", "outcome"))
        self.assertIsNone(empty["predictor_present"]["genus_weighted_proportion"])
        self.assertEqual(empty["predictor_present"]["denominator"], 0)

    def test_pattern_negative_conditions_keep_explicit_absences_separate(self):
        patterns = TABLE["wals"]["pattern_contrasts"]
        for feature, observed, absence, estimates in (
            ("4A", 567, 182, [(158, 347, "222451/545266"), (38, 220, "27559/175927")]),
            ("11A", 562, 525, [(23, 31, "3007/4537"), (6, 531, "1062/122183")]),
        ):
            with self.subTest(feature=feature):
                sample = patterns[feature]
                self.assertEqual(sample["observed"], observed)
                self.assertEqual(sample["explicit_absence"], {"code": f"{feature}-1", "count": absence})
                self.assertEqual(
                    [(sample[condition]["count"], sample[condition]["denominator"],
                      sample[condition]["genus_weighted_proportion"])
                     for condition in ("predictor_present", "predictor_absent")],
                    estimates,
                )
                self.assertGreater(sample["predictor_absent"]["denominator"], absence)

    def test_six_stop_comparison_supports_both_directions_and_preserves_examples(self):
        stops = TABLE["wals"]["six_stops"]
        comparison = stops["g_comparison"]
        self.assertEqual([row["count"] for row in stops["codes"].values()], [242, 255, 33, 34, 3])
        self.assertEqual(comparison["outside_resolved_cases"], ["5A-1"])
        self.assertEqual(comparison["excluded_for_p_absence"], ["5A-3", "5A-5"])
        fixed = list(evidence.REQUIRED_STOPS)
        added = evidence.compare_g(comparison, fixed + ["s"], fixed + ["ɡ", "z"])
        removed = evidence.compare_g(comparison, fixed + ["g"], fixed)
        self.assertEqual((added["status"], added["denominator"], added["before"], added["after"]),
                         ("available", 289, "g_absent", "g_present"))
        self.assertEqual((removed["denominator"], removed["before"], removed["after"]),
                         (289, "g_present", "g_absent"))
        self.assertEqual(added["cases"], removed["cases"])
        cases = added["cases"]
        self.assertEqual((cases["g_present"]["count"], cases["g_present"]["example"]["language_id"]),
                         (255, "eng"))
        self.assertEqual((cases["g_absent"]["count"], cases["g_absent"]["example"]["language_id"]),
                         (34, "tha"))

    def test_six_stop_comparison_withdraws_when_any_required_label_is_unestablished(self):
        comparison = TABLE["wals"]["six_stops"]["g_comparison"]
        fixed = list(evidence.REQUIRED_STOPS)
        for label in fixed:
            incomplete = [value for value in fixed if value != label]
            for before, after, missing_before, missing_after in (
                (incomplete, fixed + ["g"], [label], []),
                (fixed + ["g"], incomplete, [], [label]),
                (incomplete, incomplete + ["g"], [label], [label]),
            ):
                with self.subTest(label=label, before=before, after=after):
                    self.assertEqual(evidence.compare_g(comparison, before, after), {
                        "status": "unavailable", "reason": "missing_prerequisites",
                        "missing_before": missing_before, "missing_after": missing_after,
                    })
        self.assertEqual(evidence.compare_g(comparison, fixed + ["g"], fixed + ["ɡ"]),
                         {"status": "unavailable", "reason": "g_unchanged"})
        self.assertEqual(evidence.compare_g(dict(comparison, denominator=0), fixed, fixed + ["g"]),
                         {"status": "unavailable", "reason": "no_observations"})
        with self.assertRaisesRegex(ValueError, "nonempty and unique"):
            evidence.compare_g(comparison, fixed, fixed + ["g", "ɡ"])

    def test_original_four_consonant_control_retains_a_sample_zero(self):
        control = TABLE["phoible"]["all_inventory_consonant_patterns"]
        self.assertEqual(control["inventory_denominator"], 3020)
        self.assertEqual(control["exact_label_counts"], {"ɬɮ": 41, "θð": 67, "θðɬ": 5, "θðɬɮ": 0})

    def test_source_pins_and_canonical_aggregate_detect_changed_bytes(self):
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
                        evidence.load_sources()
                    path.write_bytes(original)
        changed = deepcopy(TABLE)
        row = changed["wals"]["joint_size_bands"]["cells"]["1A-1"]
        row["2A-1"], row["2A-2"] = row["2A-2"], row["2A-1"]
        with patch.object(evidence, "build_report", return_value=changed):
            with self.assertRaisesRegex(ValueError, "inventory-v1.json: differs"):
                evidence.verify(evidence.ROOT)

    def test_cli_fails_closed_for_missing_or_misidentified_raw_data(self):
        with self.temporary_directory() as folder:
            command = [sys.executable, "-B"]
            if sys.flags.optimize:
                command.append("-O")
            command.extend([evidence.__file__, folder])
            for corrupt in (False, True):
                if corrupt:
                    (Path(folder) / "languages.csv").write_bytes(b"ID,Parent_ID,Glottocode\nx,genus-test,\n")
                with self.subTest(corrupt=corrupt):
                    result = subprocess.run(command, capture_output=True, text=True, check=False)
                    self.assertEqual(result.returncode, 1)
                    self.assertEqual(result.stdout, "")
                    self.assertIn("languages.csv", result.stderr)
                    if corrupt:
                        self.assertIn("SHA-256 mismatch", result.stderr)


if __name__ == "__main__":
    unittest.main()
