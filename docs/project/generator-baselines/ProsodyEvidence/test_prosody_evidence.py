"""Test published WALS prosody frames, queries and replay integrity."""

from copy import deepcopy
from fractions import Fraction
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import prosody_evidence as evidence


TABLE = json.loads((evidence.HERE / "prosody-v1.json").read_bytes())


class ProsodyEvidenceTests(unittest.TestCase):
    def temporary_directory(self):
        scratch = evidence.ROOT / ".build/C02ProsodyEvidence"
        scratch.mkdir(parents=True, exist_ok=True)
        return tempfile.TemporaryDirectory(dir=scratch)

    def invoke(self, *args):
        command = [sys.executable, "-B"]
        if sys.flags.optimize:
            command.append("-O")
        command.extend([evidence.__file__, *args])
        return subprocess.run(command, capture_output=True, text=True, check=False)

    def test_published_tone_rows_condition_on_matched_syllable_structure(self):
        join = TABLE["joins"]["12A/13A"]
        self.assertEqual(join["coverage"], {
            "matched": 472, "left_only": 14, "right_only": 55,
            "neither_in_c01_phonology_cohort": 321, "neither_in_registry": 3032,
        })
        controls = [
            ("simple", 61, 60, [28, 21, 11]),
            ("moderate", 274, 268, [135, 75, 58]),
            ("complex", 151, 144, [113, 23, 8]),
        ]
        for structure, observed, matched, counts in controls:
            with self.subTest(structure=structure):
                row = evidence.tone_given_structure(TABLE, structure)
                self.assertEqual(row["status"], "available")
                self.assertEqual((row["observed"], row["matched_denominator"], row["missing_counterpart"]),
                                 (observed, matched, observed - matched))
                self.assertEqual(list(row["tone_counts"].values()), counts)
        columns = list(join["right_denominators"].values())
        self.assertEqual([row["matched_denominator"] for row in columns], [276, 119, 77])
        self.assertEqual([row["missing_counterpart"] for row in columns], [31, 13, 11])

    def test_join_keeps_observed_zero_separate_from_missing_counterparts(self):
        join = TABLE["joins"]["13A/14A"]
        self.assertEqual(join["coverage"], {
            "matched": 201, "left_only": 326, "right_only": 301,
            "neither_in_c01_phonology_cohort": 34, "neither_in_registry": 2745,
        })
        self.assertEqual([list(row["counts"].values()) for row in join["left_rows"].values()],
                         [[65, 35, 3, 0, 7, 32, 23], [17, 4, 0, 0, 0, 3, 4], [5, 1, 0, 0, 0, 0, 2]])
        self.assertEqual(join["left_rows"]["13A-3"]["counts"]["14A-3"], 0)
        self.assertEqual(join["right_denominators"]["14A-4"],
                         {"observed": 1, "matched_denominator": 0, "missing_counterpart": 1})
        self.assertEqual(join["left_rows"]["13A-3"]["missing_counterpart"], 80)
        no_tone = evidence.stress_given_tone(TABLE, "no-tone")
        tone = evidence.stress_given_tone(TABLE, "tone")
        self.assertEqual((no_tone["fixed"], no_tone["nonfixed"], no_tone["matched_denominator"]), (100, 65, 165))
        self.assertEqual((tone["fixed"], tone["nonfixed"], tone["matched_denominator"]), (14, 22, 36))
        self.assertEqual((no_tone["observed"], no_tone["missing_counterpart"]), (307, 142))
        self.assertEqual((tone["observed"], tone["missing_counterpart"]), (220, 184))

    def test_genus_sensitivity_uses_the_full_13a_sample(self):
        sample = TABLE["tone_genus_sensitivity"]
        self.assertEqual((sample["observed_13A_denominator"], sample["equal_genus_denominator"]), (527, 335))
        self.assertEqual(list(sample["equal_genus_masses"].values()), ["133831/720", "17093/180", "4333/80"])
        self.assertEqual(list(sample["equal_genus_proportions"].values()),
                         ["133831/241200", "17093/60300", "4333/26800"])
        self.assertEqual(sum(Fraction(value) for value in sample["equal_genus_masses"].values()), 335)
        synthetic = evidence.tone_genus_sensitivity(
            [("A", "13A-1"), ("A", "13A-1"), ("A", "13A-2"), ("B", "13A-3")],
            ["13A-1", "13A-2", "13A-3"],
        )
        self.assertEqual(list(synthetic["equal_genus_masses"].values()), ["2/3", "1/3", "1"])
        self.assertEqual(list(synthetic["equal_genus_proportions"].values()), ["1/3", "1/6", "1/2"])

    def test_fixed_position_and_other_feature_codes_keep_their_own_denominators(self):
        stress = TABLE["fixed_stress"]
        self.assertEqual((stress["fixed_position_denominator"], stress["observed_placement_denominator"],
                          stress["nonfixed_placement_count"]), (282, 502, 220))
        self.assertEqual([(row["edge"], row["ordinal"], row["count"]) for row in stress["positions"].values()],
                         [("left", 1, 92), ("left", 2, 16), ("left", 3, 1),
                          ("right", 3, 12), ("right", 2, 110), ("right", 1, 51)])
        features = TABLE["features"]
        definitions = TABLE["code_definitions"]
        self.assertEqual((features["15A"]["observed"], features["15A"]["code_counts"]["15A-7"],
                          features["15A"]["code_counts"]["15A-8"]), (500, 26, 281))
        self.assertEqual((features["16A"]["observed"], features["16A"]["code_counts"]["16A-1"]), (500, 261))
        self.assertEqual(definitions["16A-1"]["description"], "No weight, or weight factor unknown")
        self.assertEqual((features["17A"]["observed"], features["17A"]["code_counts"]["17A-4"],
                          features["17A"]["code_counts"]["17A-5"]), (323, 37, 98))
        self.assertEqual(definitions["17A-4"]["label"], "Undetermined")
        self.assertEqual(definitions["17A-5"]["label"], "No rhythmic stress")
        self.assertEqual(features["17A"]["missing_in_c01_phonology_cohort"], 539)

    def test_unknown_or_empty_conditions_never_return_an_absence_result(self):
        with self.assertRaisesRegex(ValueError, "unsupported WALS 12A"):
            evidence.tone_given_structure(TABLE, "unknown")
        with self.assertRaisesRegex(ValueError, "unsupported WALS 13A"):
            evidence.stress_given_tone(TABLE, "missing")
        empty = deepcopy(TABLE)
        empty["joins"]["12A/13A"]["left_rows"]["12A-2"]["matched_denominator"] = 0
        empty["tone_group_and_stress_placement"]["no-tone"]["matched_denominator"] = 0
        self.assertEqual(evidence.tone_given_structure(empty, "moderate"), {
            "status": "unavailable", "syllable_structure": "12A-2", "reason": "no_matched_records",
        })
        self.assertEqual(evidence.stress_given_tone(empty, "no-tone"), {
            "status": "unavailable", "tone_group": "no-tone", "reason": "no_matched_records",
        })

    def test_changed_source_identity_and_count_preserving_aggregate_edits_fail(self):
        with self.temporary_directory() as folder:
            temp = Path(folder)
            pins = {}
            for path, digest in evidence.SOURCE_PINS.items():
                target = temp / path.parent.name / path.name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(path.read_bytes())
                pins[target] = digest
            with patch.object(evidence, "SOURCE_PINS", pins):
                for path in pins:
                    original = path.read_bytes()
                    path.write_bytes(original + b"\n")
                    with self.subTest(path=path), self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                        evidence.load_sources()
                    path.write_bytes(original)
        changed = deepcopy(TABLE)
        rows = changed["joins"]["12A/13A"]["left_rows"]
        for code, delta in (("12A-1", 1), ("12A-2", -1)):
            rows[code]["counts"]["13A-1"] += delta
            rows[code]["counts"]["13A-2"] -= delta
        with patch.object(evidence, "build_report", return_value=changed):
            with self.assertRaisesRegex(ValueError, "prosody-v1.json: differs"):
                evidence.verify(evidence.ROOT)

    def test_cli_fails_closed_for_invalid_queries_missing_or_corrupted_inputs(self):
        for args in (("--tone-group", "unknown"), ("--syllable-structure", "unknown"),
                     ("--fixed-stress", "--tone-group", "tone"),
                     ("--syllable-structure", "complex", "--syllable-structure", "simple"),
                     ("--tone-group", "tone", "--tone-group", "no-tone")):
            with self.subTest(args=args):
                result = self.invoke(*args)
                self.assertEqual(result.returncode, 2)
                self.assertEqual(result.stdout, "")
        with self.temporary_directory() as folder:
            for corrupt in (False, True):
                if corrupt:
                    (Path(folder) / "languages.csv").write_bytes(b"ID,Parent_ID\nx,genus-test\n")
                with self.subTest(corrupt=corrupt):
                    result = self.invoke(folder)
                    self.assertEqual(result.returncode, 1)
                    self.assertEqual(result.stdout, "")
                    self.assertIn("languages.csv", result.stderr)
                    if corrupt:
                        self.assertIn("SHA-256 mismatch", result.stderr)


if __name__ == "__main__":
    unittest.main()
