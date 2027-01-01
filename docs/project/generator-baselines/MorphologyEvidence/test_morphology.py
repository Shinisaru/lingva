"""Registry coverage, feature scope, exact shares and damaged-input controls."""

import json
import subprocess
import sys
import tempfile
import unittest
from fractions import Fraction
from pathlib import Path

import morphology as study


class MorphologyTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.report = study.build_report(study.ROOT)

    def test_feature_cohorts_and_frozen_bytes(self):
        for source, width, expected in [
            ("wals", 10, (3573, 5488, 30242, 5488, 2083, 1433, 57, 57)),
            ("grambank", 7, (2467, 16418, 851, 14485, 8, 377, 2082, 1063)),
        ]:
            with self.subTest(source=source):
                data = self.report["sources"][source]
                self.assertEqual(len(data["features"]), width)
                coverage = data["coverage"]
                self.assertEqual(tuple(coverage[k] for k in (
                    "registry_ids", "observed_cells", "missing_cells", "known_cells",
                    "ids_without_any_selected_feature", "ids_with_partial_records",
                    "ids_with_all_features_observed", "ids_with_all_features_known",
                )), expected)
                histogram = coverage["ids_by_number_of_observed_features"]
                self.assertEqual(sum(histogram.values()), expected[0])
                self.assertEqual(sum(int(k) * n for k, n in histogram.items()), expected[1])
                for profile in data["features"].values():
                    self.assertEqual(profile["observed"] + profile["missing_from_registry"], expected[0])
                    self.assertEqual(sum(profile["literal_code_counts"].values()), profile["observed"])
                    self.assertEqual(profile["known"] + profile["coded_unknown"], profile["observed"])
        agent = self.report["sources"]["grambank"]["features"]["GB048"]
        self.assertEqual((agent["present"], agent["explicit_absence"], agent["coded_unknown"],
                          agent["missing_from_registry"]), (1090, 566, 761, 50))
        self.assertEqual(study.report_bytes(self.report), (study.ROOT / study.RESULT).read_bytes())

    def test_all_pair_partitions_and_grambank_coexistence(self):
        expected = {
            "wals": {"20A/22A": (137, 137, 28, 8, 3400), "26A/27A": (261, 261, 708, 107, 2497),
                     "33A/34A": (220, 220, 846, 71, 2436), "33A/69A": (892, 892, 174, 239, 2268)},
            "grambank": {"GB044/GB318": (2135, 1967, 263, 46, 23), "GB081/GB158": (2351, 1767, 8, 34, 74),
                         "GB079/GB080": (2306, 2128, 7, 59, 95)},
        }
        for source, profiles in expected.items():
            computed = self.report["sources"][source]["pair_profiles"]
            self.assertEqual(computed.keys(), profiles.keys())
            for key, counts in profiles.items():
                with self.subTest(source=source, pair=key):
                    profile = computed[key]
                    coverage = profile["coverage"]
                    self.assertEqual(tuple(coverage[k] for k in (
                        "both_rows_observed", "both_known", "only_first_row_observed",
                        "only_second_row_observed", "neither_row_observed",
                    )), counts)
                    unknown = sum(profile["unknown_code_pairs"].values())
                    self.assertEqual(unknown, counts[0] - counts[1])
                    self.assertEqual(sum(profile["known_code_pairs"].values()), counts[1])
        gb = self.report["sources"]["grambank"]["pair_profiles"]
        for pair, known, unknown in [
            ("GB044/GB318", (598, 281, 1008, 80), (35, 77, 56)),
            ("GB081/GB158", (446, 1044, 52, 225), (101, 372, 111)),
            ("GB079/GB080", (175, 527, 186, 1240), (79, 39, 60)),
        ]:
            profile = gb[pair]
            self.assertEqual(tuple(profile["known_code_pairs"][p] for p in ("0/0", "0/1", "1/0", "1/1")), known)
            counts = profile["unknown_code_pairs"]
            self.assertEqual((sum(n for k, n in counts.items() if k.startswith("?/") and k != "?/?"),
                              sum(n for k, n in counts.items() if k.endswith("/?") and k != "?/?"), counts["?/?"]),
                             unknown)

    def test_wals_distinctions_and_equal_family_sensitivity(self):
        wals = self.report["sources"]["wals"]["pair_profiles"]
        spectrum = wals["20A/22A"]["known_code_pairs"]
        self.assertEqual([spectrum[f"1/{n}"] for n in range(1, 8)], [3, 16, 40, 18, 20, 6, 2])
        copying = wals["26A/27A"]["known_code_pairs"]
        self.assertEqual([copying[f"1/{n}"] for n in range(1, 4)], [32, 7, 0])
        plural = wals["33A/34A"]["absence_contrast"]
        self.assertEqual(plural, {
            "absence_codes": {"33A": "9", "34A": "1"}, "discordant": 10,
            "counts": {"both": 16, "strategy_only": 7, "occurrence_only": 3, "neither": 194},
        })
        sides = wals["33A/69A"]["primary_side_contrast"]
        self.assertEqual(sides["counts"], {"prefix/prefix": 46, "prefix/suffix": 22,
                                           "suffix/prefix": 30, "suffix/suffix": 359})
        self.assertEqual((sides["eligible_descriptions"], sides["eligible_families"],
                          sides["families_with_a_mismatch"]), (457, 105, 20))
        self.assertEqual(sides["description_weighted_agreement"], "405/457")
        self.assertEqual(sides["equal_family_agreement"], "685799/779688")
        weights = sides["equal_family_shares"]
        self.assertEqual(sum(map(Fraction, weights.values())), 1)
        self.assertEqual(Fraction(weights["prefix/prefix"]) + Fraction(weights["suffix/suffix"]),
                         Fraction(sides["equal_family_agreement"]))

    def test_examples_and_scope(self):
        def read(source, pair):
            return {row["source_language_id"]: row for row in
                    self.report["sources"][source]["pair_profiles"][pair]["examples"]}

        plural = read("wals", "33A/34A")
        self.assertEqual(plural["nia"]["codes"], ["1", "1"])
        self.assertEqual(plural["aly"]["codes"], ["9", "4"])
        self.assertEqual(read("wals", "33A/69A")["alw"]["codes"], ["1", "2"])
        gb = read("grambank", "GB044/GB318")
        self.assertEqual(gb["lugb1240"]["row_states"], ["present", "present"])
        self.assertEqual(gb["ainu1240"]["row_states"], ["coded_unknown", "explicit_absence"])
        self.assertEqual(gb["abau1245"]["row_states"], ["explicit_absence", "missing_row"])
        self.assertIsNone(gb["abau1245"]["codes"][1])
        self.assertEqual(read("grambank", "GB081/GB158")["abkh1244"]["codes"], ["1", "1"])
        self.assertEqual(read("grambank", "GB079/GB080")["abad1241"]["codes"], ["1", "1"])

    def test_unsupported_pairs_and_order(self):
        forward = study.query(self.report, "wals", "26A", "27A")
        reverse = study.query(self.report, "wals", "27A", "26A")
        self.assertEqual(reverse["status"], "supported_pair")
        self.assertEqual(reverse["requested_features"], ["27A", "26A"])
        self.assertEqual(reverse["profile"]["features"], ["26A", "27A"])
        self.assertEqual(reverse["profile"], forward["profile"])
        self.assertEqual(reverse["profile"]["known_code_pairs"]["1/3"], 0)
        for args, reason in [
            (("wals", "33A", "51A"), "pair_not_reviewed"),
            (("wals", "33A", "GB044"), "feature_outside_scope"),
            (("wals", "33A", "33A"), "same_feature"),
            (("mixed", "33A", "GB044"), "source_outside_scope"),
        ]:
            with self.subTest(args=args):
                reply = study.query(self.report, *args)
                self.assertEqual(reply["reason"], reason)
                self.assertEqual(reply["status"], "unsupported_pair")
                self.assertNotIn("profile", reply)

    def test_synthetic_known_unknown_and_missing(self):
        registry = dict.fromkeys(["positive", "unknown", "left", "right", "neither"])
        first = {"positive": "1", "unknown": "?", "left": "0"}
        second = {"positive": "1", "unknown": "0", "right": "1"}
        profile = study.pair_profile(first, second, registry)
        self.assertEqual(profile["coverage"], {
            "registry_ids": 5, "both_rows_observed": 2, "only_first_row_observed": 1,
            "only_second_row_observed": 1, "neither_row_observed": 1, "both_known": 1,
            "at_least_one_coded_unknown": 1,
        })
        self.assertEqual(profile["known_code_pairs"], {"0/0": 0, "0/1": 0, "1/0": 0, "1/1": 1})
        self.assertEqual(profile["unknown_code_pairs"], {"?/0": 1})

    def test_cli_fails_before_output_for_changed_input_and_result(self):
        def run(*params):
            mode = ["-O"] if sys.flags.optimize else []
            return subprocess.run([sys.executable, "-B", *mode, str(study.HERE / "morphology.py"), *params],
                                  capture_output=True, check=False)

        def failed(result, diagnostic):
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(result.stdout, b"")
            self.assertIn(diagnostic, result.stderr)

        failed(run("--pair", "wals", "33A"), b"expected 3 arguments")
        failed(run("--pair", "wals", "33A", "69A", "--pair", "wals", "33A", "34A"),
               b"only be supplied once")
        with tempfile.TemporaryDirectory(dir=study.ROOT / ".build") as tmp:
            root = Path(tmp)
            failed(run("--root", tmp), b"sources-v1.json")
            source_pins = self.report["provenance"]["input_pins"]
            for rel in [
                *(study.GRAMMAR / name for name in study.GRAMMAR_PINS),
                Path("docs/project/morphology-research.py"),
                *(Path(pin["path"]) for source in source_pins.values() for pin in source.values()),
            ]:
                path = root / rel
                path.parent.mkdir(parents=True, exist_ok=True)
                path.symlink_to(study.ROOT / rel)
            script = root / "docs/project/morphology-research.py"
            script.unlink()
            script.write_bytes(b"changed")
            failed(run("--root", tmp), b"released research script SHA-256 mismatch")
            script.unlink()
            script.symlink_to(study.ROOT / "docs/project/morphology-research.py")

            changed = root / source_pins["wals"]["values"]["path"]
            changed.unlink()
            failed(run("--root", tmp), b"pinned-values.csv")
            changed.write_bytes(b"corrupt")
            failed(run("--root", tmp), b"pinned-values.csv: SHA-256 mismatch")
            changed.unlink()
            changed.symlink_to(study.ROOT / source_pins["wals"]["values"]["path"])

            data = json.loads(study.report_bytes(self.report))
            codes = data["sources"]["wals"]["pair_profiles"]["33A/69A"]["known_code_pairs"]
            for key, offset in [("1/1", -1), ("1/2", 1), ("2/1", 1), ("2/2", -1)]:
                codes[key] += offset
            output = root / study.RESULT
            output.parent.mkdir(parents=True)
            output.write_bytes(study.report_bytes(data))
            failed(run("--root", tmp, "--pair", "grambank", "GB044", "GB318"),
                   b"differs from verified source replay")


if __name__ == "__main__":
    unittest.main()
