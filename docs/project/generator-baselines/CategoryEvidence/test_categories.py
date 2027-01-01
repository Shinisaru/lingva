"""Category profiles retain source identity, registry coverage and eligibility."""

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import categories as study


class CategoryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.report = study.build_report(study.ROOT)
        cls.wals = cls.report["sources"]["wals"]["profiles"]
        cls.gb = cls.report["sources"]["grambank"]["profiles"]

    def test_frozen_bytes_and_source_coverage(self):
        for source, expected in {
            "wals": (3573, 23, 7332, 7332, 2115, 1419, 39, 39),
            "grambank": (2467, 18, 41603, 34622, 7, 344, 2116, 530),
        }.items():
            data = self.report["sources"][source]
            coverage = data["coverage"]
            self.assertEqual(tuple(coverage[k] for k in (
                "registry_ids", "selected_features", "observed_cells", "known_cells",
                "ids_without_any_selected_feature", "ids_with_partial_records",
                "ids_with_all_features_observed", "ids_with_all_features_known",
            )), expected)
            hist = coverage["ids_by_number_of_observed_features"]
            self.assertEqual(sum(hist.values()), expected[0])
            self.assertEqual(sum(int(k) * n for k, n in hist.items()), expected[2])
            self.assertEqual(len(data["features"]), expected[1])
            self.assertEqual(len(data["profiles"]), 10)
            for profile in data["profiles"].values():
                counts = profile["coverage"]
                self.assertEqual(sum(counts["observed_row_masks"].values()), expected[0])
                self.assertEqual(sum(profile["known_code_profiles"].values()), counts["all_codes_known"])
                self.assertEqual(sum(profile["coded_unknown_profiles"].values()),
                                 counts["all_rows_observed_with_unknown"])
        self.assertEqual(study.report_bytes(self.report), (study.ROOT / study.RESULT).read_bytes())

    def test_all_family_comparisons_and_selected_eligibility(self):
        expected = {
            "39A to 40A": (200, 103, "0.738037", "0.614422", 65),
            "39A to 40A with verb marking": (130, 78, "0.636048", "0.314349", 65),
            "98A to 100A": (188, 95, "0.741061", "0.765216", 34),
            "98A to 100A with verb marking": (142, 79, "0.636426", "0.655964", 35),
            "70A to 71A": (476, 115, "0.705369", "0.695849", 63),
            "65A to 68A": (222, 85, "0.455423", "0.45708", 43),
            "66A to 67A": (222, 85, "0.507282", "0.534708", 44),
            "77A to 78A": (237, 70, "0.577119", "0.562823", 33),
            "031 043 predict second": (2256, 296, "0.201922", "0.183564", 220),
            "070 071 predict second": (2187, 293, "0.502618", "0.294488", 236),
            "170 171 predict second": (2065, 268, "0.352538", "0.217515", 230),
            "184 185 predict second": (1811, 245, "0.485651", "0.411318", 172),
            "275 276 predict second": (1263, 173, "0.391566", "0.381699", 84),
            "083 084 predict second": (2214, 292, "0.476221", "0.375262", 218),
            "322 323 predict second": (1365, 205, "0.48147", "0.375432", 156),
        }
        frames = {row["comparison"]: row for p in [*self.wals.values(), *self.gb.values()]
                  for row in p["family_comparisons"]}
        self.assertEqual({name: tuple(row[k] for k in (
            "eligible_rows", "families", "published_overall_loss", "published_conditional_loss",
            "published_families_improved",
        )) for name, row in frames.items()}, expected)
        for label, exclusion in (("39A to 40A with verb marking", 70),
                                 ("98A to 100A with verb marking", 46), ("77A to 78A", 181)):
            self.assertEqual(frames[label]["excluded_known_rows"], exclusion)
        self.assertTrue(all(k.split("/")[1] in ("0", "1")
                            for k in frames["65A to 68A"]["eligible_code_profiles"]))
        self.assertEqual(self.wals["77A/78A"]["known_code_profiles"]["1/1"], 181)
        self.assertEqual(self.wals["39A/40A"]["known_code_profiles"]["5/1"], 27)
        self.assertEqual(self.wals["39A/40A"]["known_code_profiles"]["5/5"], 28)
        self.assertEqual(self.wals["98A/100A"]["known_code_profiles"]["4/2"], 12)
        self.assertEqual(self.wals["98A/100A"]["known_code_profiles"]["4/3"], 3)

    def test_four_way_profiles_and_support(self):
        tam = self.wals["65A/66A/67A/68A"]
        binary = tam["binary_presence_profiles"]
        self.assertEqual(binary["absence_codes"], ["2", "4", "2", "4"])
        self.assertEqual((binary["raw_profile_count"], len(binary["counts"]), tam["coverage"]["all_rows_observed"]),
                         (35, 16, 222))
        self.assertEqual((binary["counts"]["0000"], binary["counts"]["1111"]), (12, 18))
        self.assertEqual(sum(binary["counts"].values()), 222)
        agree = self.gb["GB170/GB171/GB184/GB185"]
        cov = agree["coverage"]
        self.assertEqual((cov["all_rows_observed"], cov["all_codes_known"], cov["all_rows_observed_with_unknown"]),
                         (2200, 1768, 432))
        self.assertEqual((len(agree["known_code_profiles"]), agree["known_code_profiles"]["1/1/1/1"]), (16, 300))
        self.assertEqual(self.gb["GB184/GB185/GB044"]["known_code_profiles"]["1/1/0"], 78)
        self.assertEqual(len(self.gb["GB150/GB151/GB152"]["known_code_profiles"]), 8)

    def test_examples_are_source_scoped(self):
        wals = {x["source_language_id"]: x for x in self.wals["66A/67A"]["examples"]}
        gb = {x["source_language_id"]: x for x in self.gb["GB083/GB084"]["examples"]}
        self.assertEqual(wals["goo"]["codes"], ["1", "1"])
        self.assertEqual(wals["fij"]["codes"], ["1", "2"])
        self.assertEqual(gb["goon1238"]["codes"], ["0", "1"])
        self.assertEqual(gb["fiji1243"]["codes"], ["1", "1"])
        self.assertEqual(gb["ahom1240"]["row_states"], ["coded_unknown", "explicit_absence"])
        self.assertEqual(gb["macu1259"]["row_states"], ["missing_row", "explicit_absence"])
        self.assertEqual(gb["macu1259"]["codes"], [None, "0"])

    def test_query_permutations_preserve_released_axes(self):
        profile = study.query(self.report, "wals", ("40A", "39A"))
        self.assertEqual(profile["requested_features"], ["40A", "39A"])
        self.assertEqual(profile["status"], "supported_profile")
        self.assertEqual(profile["profile"]["features"], ["39A", "40A"])
        found = study.query(self.report, "grambank", ("GB185", "GB170", "GB184", "GB171"))
        self.assertEqual(found["profile"], self.gb["GB170/GB171/GB184/GB185"])
        for source, axes, reason in [
            ("wals", ("39A", "GB083"), "feature_outside_scope"),
            ("wals", ("39A", "39A"), "repeated_feature"),
            ("wals", ("39A", "66A"), "profile_not_reviewed"),
            ("mixed", ("39A", "GB083"), "source_outside_scope"),
        ]:
            result = study.query(self.report, source, axes)
            self.assertEqual((result["status"], result["reason"]), ("unsupported_profile", reason))
            self.assertNotIn("profile", result)

    def test_synthetic_observation_masks_and_unknown(self):
        table = {
            "GB031": {"positive": "1", "unknown": "?", "left": "0"},
            "GB043": {"positive": "1", "unknown": "0", "right": "1"},
        }
        ids = ["positive", "unknown", "left", "right", "absent"]
        profile, known = study.group_profile("grambank", ("GB031", "GB043"), table, ids)
        self.assertEqual(profile["coverage"], {
            "registry_ids": 5, "observed_row_masks": {"00": 1, "01": 1, "10": 1, "11": 2},
            "all_rows_observed": 2, "all_codes_known": 1, "all_rows_observed_with_unknown": 1,
        })
        self.assertEqual(profile["known_code_profiles"], {"1/1": 1})
        self.assertEqual(profile["coded_unknown_profiles"], {"?/0": 1})
        self.assertEqual(known, {"positive": ("1", "1")})

    def test_cli_no_success_on_damaged_inputs(self):
        def run(*params):
            mode = ["-O"] if sys.flags.optimize else []
            return subprocess.run([sys.executable, "-B", *mode, str(study.HERE / "categories.py"), *params],
                                  capture_output=True, check=False)

        def failed(result, diagnostic):
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(result.stdout, b"")
            self.assertIn(diagnostic, result.stderr)

        failed(run("--profile", "wals", "39A"), b"two to four feature codes")
        failed(run("--profile", "wals", "39A", "40A", "--profile", "wals", "66A", "67A"),
               b"feature codes, once")
        with tempfile.TemporaryDirectory(dir=study.ROOT / ".build") as tmp:
            root = Path(tmp)
            failed(run("--root", tmp), b"sources-v1.json")
            source_pins = self.report["provenance"]["input_pins"]
            script_rel = Path("docs/project/category-selection-research.py")
            for rel in [
                *(study.GRAMMAR / name for name in study.GRAMMAR_PINS), script_rel,
                *(Path(pin["path"]) for source in source_pins.values() for pin in source.values()),
            ]:
                path = root / rel
                path.parent.mkdir(parents=True, exist_ok=True)
                path.symlink_to(study.ROOT / rel)
            script = root / script_rel
            script.unlink()
            script.write_bytes(b"changed")
            failed(run("--root", tmp), b"category-selection-research.py: SHA-256 mismatch")
            script.unlink()
            script.symlink_to(study.ROOT / script_rel)
            changed = root / source_pins["grambank"]["values"]["path"]
            changed.unlink()
            failed(run("--root", tmp), b"gb-values.csv")
            changed.write_bytes(b"corrupt")
            failed(run("--root", tmp), b"gb-values.csv: SHA-256 mismatch")
            changed.unlink()
            changed.symlink_to(study.ROOT / source_pins["grambank"]["values"]["path"])

            mutated = json.loads(study.report_bytes(self.report))
            codes = mutated["sources"]["grambank"]["profiles"]["GB083/GB084"]["known_code_profiles"]
            for key, offset in [("0/0", -1), ("0/1", 1), ("1/0", 1), ("1/1", -1)]:
                codes[key] += offset
            result = root / study.RESULT
            result.parent.mkdir(parents=True)
            result.write_bytes(study.report_bytes(mutated))
            failed(run("--root", tmp, "--profile", "wals", "39A", "40A"), b"differs from verified source replay")


if __name__ == "__main__":
    unittest.main()
