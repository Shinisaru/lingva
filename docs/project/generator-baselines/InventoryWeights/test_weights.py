"""Test the offline band-weight trials, eligibility and independent None branch."""

from copy import deepcopy
from decimal import localcontext
from fractions import Fraction
from itertools import combinations
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import weights


TABLE = json.loads((weights.HERE / "results-v1.json").read_bytes())


class InventoryWeightsTests(unittest.TestCase):
    def temporary_directory(self):
        scratch = weights.HERE.parents[3] / ".build/C02InventoryWeights"
        scratch.mkdir(parents=True, exist_ok=True)
        return tempfile.TemporaryDirectory(dir=scratch)

    def test_pinned_panels_and_all_structural_subsets(self):
        panels = {
            "consonant_size": {"1A-1": 89, "1A-2": 122, "1A-3": 201, "1A-4": 94, "1A-5": 57},
            "vowel_size": {"2A-1": 93, "2A-2": 287, "2A-3": 184},
            "positive_diphthong_size": {"small": 86, "medium": 133, "large": 102},
        }
        total_trials = total_positive = total_mixtures = total_available_mixtures = 0
        for name, counts in panels.items():
            panel = TABLE[name]
            observed = {key: band["count"] for key, band in panel["bands"].items()}
            self.assertEqual(observed, counts)
            self.assertEqual(sum(observed.values()), panel["observed_denominator"])
            expected_subsets = {frozenset(subset) for size in range(len(counts) + 1)
                                for subset in combinations(observed, size)}
            scenarios = panel["eligible_subsets"]
            self.assertEqual(len(scenarios), len(expected_subsets))
            self.assertEqual({frozenset(scenario["eligible"]) for scenario in scenarios}, expected_subsets)
            for scenario in scenarios:
                eligible = set(scenario["eligible"])
                self.assertEqual(set(scenario["trials"]), set(weights.EXPONENTS))
                for exponent, report in scenario["trials"].items():
                    total_trials += 1
                    computed = weights.positive_trial(observed, eligible, exponent)
                    self.assertEqual(report["status"], computed["status"])
                    self.assertEqual(set(report["transformed_weights"]), eligible)
                    if eligible:
                        total_positive += 1
                        self.assertEqual(sum(computed["shares"].values()), 1)
                        for option in observed:
                            share = computed["shares"][option]
                            self.assertEqual(share > 0, option in eligible)
                            self.assertEqual(report["shares"][option], weights.decimal_text(share))
                            if exponent == "1":
                                expected = Fraction(observed[option], sum(observed[k] for k in eligible))
                                self.assertEqual(share, expected if option in eligible else 0)
                                self.assertEqual(report["exact_shares"][option], str(share))
                    else:
                        self.assertEqual(report["reason"], "no_eligible_choices")
                        self.assertNotIn("shares", report)
                    if name == "positive_diphthong_size":
                        for probability, mixed in zip(weights.NONE_PROBABILITIES, report["none_trials"]):
                            total_mixtures += 1
                            actual = weights.with_none(computed, probability)
                            self.assertEqual(mixed, weights.display_none(actual))
                            if eligible:
                                total_available_mixtures += 1
                                self.assertEqual(actual["none_share"], probability)
                                self.assertEqual(sum(actual["positive_band_shares"].values()), 1 - probability)
                                self.assertEqual(set(actual["positive_band_shares"]), set(observed))
                                for option, share in actual["positive_band_shares"].items():
                                    self.assertEqual(share, (1 - probability) * computed["shares"][option])
                            else:
                                self.assertNotIn("none_share", actual)
                                self.assertNotIn("positive_band_shares", actual)
        self.assertEqual((total_trials, total_positive, total_mixtures, total_available_mixtures), (144, 135, 72, 63))
        diphthong = TABLE["positive_diphthong_size"]
        self.assertEqual((diphthong["observed_denominator"], diphthong["coded_inventory_denominator"],
                          diphthong["zero_proxy_matches_outside_trial"]), (321, 3018, 2697))

    def test_effects_depend_on_subset_and_exponent_preserves_positive_rank(self):
        panel = TABLE["consonant_size"]
        trials = {tuple(case["eligible"]): case["trials"] for case in panel["eligible_subsets"]}
        full = trials[tuple(panel["bands"])]
        two = trials["1A-1", "1A-5"]
        self.assertEqual([full[e]["shares"]["1A-1"] for e in weights.EXPONENTS],
                         ["0.158081705151", "0.163131644227", "0.168047441416"])
        self.assertEqual([full[e]["shares"]["1A-5"] for e in weights.EXPONENTS],
                         ["0.101243339254", "0.109238210644", "0.117657545399"])
        self.assertGreater(Fraction(two["1"]["shares"]["1A-1"]), Fraction(two["0.9"]["shares"]["1A-1"]))
        counts = {"a": 5, "b": 10, "c": 20}
        shares = [weights.positive_trial(counts, counts, e)["shares"] for e in weights.EXPONENTS]
        self.assertTrue(all(p["a"] < p["b"] < p["c"] for p in shares))
        odds = [p["c"] / p["a"] for p in shares]
        self.assertEqual(odds[0], 4)
        self.assertTrue(odds[0] > odds[1] > odds[2] > 1)
        with localcontext() as context:
            context.prec = 5
            self.assertEqual(weights.positive_trial(counts, counts, "0.9")["shares"], shares[1])

    def test_missing_unseen_zero_and_excluded_weights_do_not_fill_mass(self):
        counts = {"excluded": 30, "observed": 9, "zero": 0}
        options = ("observed", "zero", "missing", "unseen")
        trial = weights.positive_trial(counts, options, "0.8", missing=("missing",), unseen=("unseen",))
        self.assertEqual(trial["shares"], {"observed": 1, "excluded": 0, "zero": 0, "missing": 0, "unseen": 0})
        self.assertEqual(trial["choices"]["excluded"],
                         {"eligible": False, "evidence": "positive_observation", "observed_count": 30})
        self.assertEqual(trial["choices"]["zero"], {"eligible": True, "evidence": "observed_zero", "observed_count": 0})
        self.assertEqual(trial["choices"]["missing"], {"eligible": True, "evidence": "missing", "observed_count": None})
        self.assertEqual(trial["choices"]["unseen"], {"eligible": True, "evidence": "unseen", "observed_count": None})
        for eligible in (("zero",), ("missing",), ("unseen",), options[1:]):
            with self.subTest(eligible=eligible):
                unsupported = weights.positive_trial(counts, eligible, "0.9", missing=("missing",), unseen=("unseen",))
                self.assertEqual(unsupported["reason"], "no_positive_observed_weights")
                self.assertEqual(unsupported["transformed_weights"], {})
                self.assertNotIn("shares", unsupported)
        empty = weights.positive_trial(counts, (), "1")
        self.assertEqual(empty["reason"], "no_eligible_choices")
        self.assertNotIn("shares", empty)

    def test_none_branch_failures_withhold_the_distribution_without_redistributing(self):
        supported = weights.positive_trial({"small": 86}, ("small",), "0.9")
        unsupported = weights.positive_trial({"small": 86}, (), "0.9")
        for p in weights.NONE_PROBABILITIES:
            for reason, trial in (
                ("positive_branch_has_no_supported_choice", weights.with_none(unsupported, p)),
                ("none_is_ineligible", weights.with_none(supported, p, none_eligible=False)),
                ("none_conflicts_with_require", weights.with_none(supported, p, require_unseen=True)),
            ):
                self.assertEqual(trial, {"status": "unavailable", "reason": reason, "trial_none_probability": str(p)})
        with self.assertRaisesRegex(ValueError, "unsupported None trial"):
            weights.with_none(supported, Fraction(1))

    def test_bad_evidence_eligibility_and_exponents_are_rejected(self):
        for count in (-1, True, 0.5):
            with self.subTest(count=count), self.assertRaisesRegex(ValueError, "nonnegative integers"):
                weights.positive_trial({"a": count}, ("a",), "1")
        with self.assertRaisesRegex(ValueError, "unsupported trial exponent"):
            weights.positive_trial({"a": 1}, ("a",), "0")
        with self.assertRaisesRegex(ValueError, "unknown option"):
            weights.positive_trial({"a": 1}, ("b",), "1")
        with self.assertRaisesRegex(ValueError, "duplicate evidence classification"):
            weights.positive_trial({"a": 0}, ("a",), "1", unseen=("a",))
        with self.assertRaisesRegex(ValueError, "disagree with the source denominator"):
            weights.band_input({"a": 1}, {"a": (1, 2)}, 2)

    def test_cli_fails_closed_for_changed_sources_and_result_with_same_total(self):
        with self.temporary_directory() as folder:
            baselines = Path(folder)
            trial = baselines / "InventoryWeights"
            trial.mkdir()
            shutil.copyfile(weights.__file__, trial / "weights.py")
            shutil.copyfile(weights.HERE / "results-v1.json", trial / "results-v1.json")
            for name in weights.SOURCE_PINS:
                target = baselines / name
                target.parent.mkdir()
                shutil.copyfile(weights.BASELINES / name, target)

            command = [sys.executable, "-B"]
            if sys.flags.optimize:
                command.append("-O")
            command.append(str(trial / "weights.py"))
            for name in weights.SOURCE_PINS:
                with self.subTest(name=name):
                    target = baselines / name
                    original = target.read_bytes()
                    target.write_bytes(original + b"\n")
                    result = subprocess.run(command, capture_output=True, check=False)
                    self.assertEqual(result.returncode, 1)
                    self.assertEqual(result.stdout, b"")
                    self.assertIn(f"{name}: SHA-256 mismatch".encode(), result.stderr)
                    target.write_bytes(original)
            changed = deepcopy(TABLE)
            shares = changed["consonant_size"]["eligible_subsets"][-1]["trials"]["0.9"]["shares"]
            shares["1A-1"], shares["1A-5"] = shares["1A-5"], shares["1A-1"]
            (trial / "results-v1.json").write_bytes(weights.report_bytes(changed))
            result = subprocess.run(command, capture_output=True, check=False)
            self.assertEqual(result.returncode, 1)
            self.assertEqual(result.stdout, b"")
            self.assertIn(b"results-v1.json: differs", result.stderr)


if __name__ == "__main__":
    unittest.main()
