"""Exercise family scoring, leakage controls and deterministic input replay."""

from collections import Counter
from copy import deepcopy
from fractions import Fraction
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import compare


TABLE = json.loads((compare.HERE / "results-v1.json").read_bytes())
OUTCOMES = ("yes", "no")


class FamilyComparisonTests(unittest.TestCase):
    def temporary_directory(self):
        scratch = compare.ROOT / ".build/C02FamilyComparison"
        scratch.mkdir(parents=True, exist_ok=True)
        return tempfile.TemporaryDirectory(dir=scratch)

    def test_removing_whole_family_cancels_its_unique_outcomes_and_predictors(self):
        training = Counter({("x", "yes"): Fraction(1, 2), ("y", "no"): Fraction(1, 2), ("x", "no"): 1})
        original = Counter({("x", "yes"): Fraction(1, 3), ("z", "withheld"): Fraction(2, 3)})
        changed = Counter({("x", "no"): Fraction(2, 3), ("w", "another"): Fraction(1, 3)})
        first = compare.fold_training(training + original, original)
        second = compare.fold_training(training + changed, changed)
        self.assertEqual(first, second)
        pooled, conditional = first
        self.assertEqual(pooled, {"yes": Fraction(1, 2), "no": Fraction(3, 2)})
        self.assertEqual(dict(conditional), {"x": {"yes": Fraction(1, 2), "no": 1}, "y": {"no": Fraction(1, 2)}})
        self.assertEqual(Fraction(conditional["x"]["yes"], sum(conditional["x"].values())), Fraction(1, 3))
        self.assertEqual(compare.loss(conditional["x"], "withheld", ("yes", "no", "withheld")), Fraction(14, 9))

    def test_family_average_and_training_weights_are_both_equal_by_family(self):
        records = [("A", "one", "x", "no"), ("A", "one", "x", "no"),
                   ("B", "one", "x", "yes"), ("B", "two", "y", "yes"),
                   ("C", "two", "y", "no")]
        result = compare.evaluate(records, OUTCOMES)
        self.assertEqual(result["unconditional_loss"], "1.000000000000")
        self.assertEqual(result["conditional_loss_with_fallback"], "2.000000000000")
        self.assertEqual((result["families_helped"], result["families_hurt"], result["families_tied"]), (0, 2, 1))
        self.assertEqual(result["records_using_fallback"], 0)

    def test_unseen_predictor_backs_off_but_supported_empirical_zero_does_not(self):
        unsupported = [("A", "one", "x", "yes"), ("B", "two", "y", "no")]
        result = compare.evaluate(unsupported, OUTCOMES)
        self.assertEqual(result["conditional_minus_unconditional"], "0.000000000000")
        self.assertEqual(result["fallback_records_by_predictor"], {"x": 1, "y": 1})
        self.assertEqual(result["families_with_fallback"], 2)
        self.assertEqual(result["records_with_predictor_support"], 0)
        self.assertEqual(result["families_tied"], 2)

        supported = [("A", "one", "x", "yes"), ("B", "two", "x", "no"), ("C", "two", "x", "no")]
        result = compare.evaluate(supported, OUTCOMES)
        self.assertEqual(result["records_using_fallback"], 0)
        self.assertEqual(result["unconditional_loss"], "1.000000000000")
        self.assertEqual(result["conditional_loss_with_fallback"], "1.000000000000")
        self.assertEqual(result["families_tied"], 3)
        self.assertEqual(compare.evaluate(supported[:1], OUTCOMES)["reason"], "fewer_than_two_families")
        with self.assertRaisesRegex(ValueError, "no Family"):
            compare.evaluate([("", "one", "x", "yes"), *supported[1:]], OUTCOMES)

    def test_partial_fallback_preserves_supported_family_comparisons(self):
        records = [("A", "one", "rare", "yes")] * 3 + [
            ("B", "two", "common", "no"),
            ("C", "two", "common", "yes"),
            ("C", "two", "common", "no"),
        ]
        report = compare.evaluate(records, OUTCOMES)
        self.assertEqual(report["unconditional_loss"], "0.916666666667")
        self.assertEqual(report["conditional_loss_with_fallback"], "0.875000000000")
        self.assertEqual(report["fallback_records_by_predictor"], {"rare": 3})
        self.assertEqual(report["records_with_predictor_support"], 3)
        self.assertEqual(report["families_with_fallback"], 1)
        self.assertEqual((report["families_helped"], report["families_hurt"], report["families_tied"]), (1, 1, 1))

    def test_area_deletion_reweights_retained_parts_of_cross_area_families(self):
        languages = {key: {"Family": family, "Macroarea": area} for key, family, area in (
            ("a", "A", "one"), ("b", "A", "two"), ("c", "B", "two"),
            ("d", "C", "one"), ("e", "C", "one"), ("f", "A", "two"),
        )}
        observations = {"1A": {"a": "1A-1", "b": "1A-1", "c": "1A-1", "d": "1A-2", "e": "1A-1"},
                        "2A": {"a": "2A-1", "b": "2A-1", "c": "2A-2", "d": "2A-2", "f": "2A-3"}}
        result = compare.comparison(languages, observations, "1A", "2A")
        self.assertEqual((result["coverage"]["matched"], result["coverage"]["predictor_only"],
                          result["coverage"]["outcome_only"]), (4, 1, 1))
        without_one = result["exclude_one_macroarea"]["one"]
        self.assertEqual((without_one["records_removed"], without_one["families_removed_entirely"]), (2, 1))
        manual = compare.evaluate([("A", "two", "1A-1", "2A-1"), ("B", "two", "1A-1", "2A-2")],
                                  compare.CLASSES["2A"])
        self.assertEqual({key: without_one[key] for key in manual}, manual)

    def test_published_sample_scores_and_sensitivity_directions(self):
        expectations = {
            "consonant_band_to_vowel_band": (560, 156, "0.588626571795", "0.599765308483", 79, 77,
                                            {"Africa", "Australia", "Eurasia", "North America", "Papunesia", "South America"}),
            "consonant_band_to_syllable_complexity": (482, 142, "0.601840725820", "0.597473201146", 74, 68,
                                                     {"Eurasia", "North America", "Papunesia"}),
            "syllable_complexity_to_tone": (472, 141, "0.486468934462", "0.475046225945", 76, 65, {"Africa"}),
            "tone_presence_to_stress_placement": (201, 86, "0.488926787324", "0.462361133324", 56, 30, set()),
        }
        for name, (matched, families, pooled, conditional, helped, hurt, adverse) in expectations.items():
            with self.subTest(name=name):
                result = TABLE["comparisons"][name]
                scores = result["all_matched"]
                self.assertEqual(scores["records_with_predictor_support"], matched)
                self.assertEqual(scores["records_using_fallback"], 0)
                self.assertEqual(scores["families"], families)
                self.assertEqual(scores["unconditional_loss"], pooled)
                self.assertEqual(scores["conditional_loss_with_fallback"], conditional)
                self.assertEqual((scores["families_helped"], scores["families_hurt"], scores["families_tied"]),
                                 (helped, hurt, 0))
                self.assertEqual({area for area, value in result["exclude_one_macroarea"].items()
                                  if Fraction(value["conditional_minus_unconditional"]) > 0}, adverse)

    def test_changed_source_identity_and_aggregate_edits_fail(self):
        with self.temporary_directory() as folder:
            temp = Path(folder)
            pins = {}
            for path, digest in compare.SOURCE_PINS.items():
                target = temp / path.parent.name / path.name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(path.read_bytes())
                pins[target] = digest
            with patch.object(compare, "SOURCE_PINS", pins), patch.object(compare, "BASELINES", temp):
                for path in pins:
                    original = path.read_bytes()
                    path.write_bytes(original + b"\n")
                    with self.subTest(path=path), self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                        compare.load_sources()
                    path.write_bytes(original)
        changed = deepcopy(TABLE)
        row = changed["comparisons"]["consonant_band_to_vowel_band"]["all_matched"]
        row["families_helped"], row["families_hurt"] = row["families_hurt"], row["families_helped"]
        with patch.object(compare, "build_report", return_value=changed):
            with self.assertRaisesRegex(ValueError, "results-v1.json: differs"):
                compare.verify(compare.ROOT)

    def test_cli_fails_closed_for_missing_or_corrupted_inputs(self):
        with self.temporary_directory() as folder:
            command = [sys.executable, "-B"]
            if sys.flags.optimize:
                command.append("-O")
            command.extend([compare.__file__, folder])
            for corrupt in (False, True):
                if corrupt:
                    (Path(folder) / "languages.csv").write_bytes(b"ID,Family,Macroarea\nx,F,area\n")
                with self.subTest(corrupt=corrupt):
                    result = subprocess.run(command, capture_output=True, text=True, check=False)
                    self.assertEqual(result.returncode, 1)
                    self.assertEqual(result.stdout, "")
                    self.assertIn("languages.csv", result.stderr)
                    if corrupt:
                        self.assertIn("SHA-256 mismatch", result.stderr)


if __name__ == "__main__":
    unittest.main()
