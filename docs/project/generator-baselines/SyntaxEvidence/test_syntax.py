"""Published syntax scopes, eligibility, examples and damaged-input controls."""

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import syntax as study


class SyntaxTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.report = study.build_report(study.ROOT)
        cls.wals = cls.report["sources"]["wals"]["profiles"]
        cls.gb = cls.report["sources"]["grambank"]["profiles"]

    def test_frozen_bytes_and_source_coverage(self):
        for source, expected in {
            "wals": (3573, 26, 18115, 18115, 0, 0, 27),
            "grambank": (2467, 20, 45896, 38263, 1878, 651, 9),
        }.items():
            data = self.report["sources"][source]
            c = data["coverage"]
            self.assertEqual((*[c[k] for k in (
                "registry_ids", "selected_features", "observed_cells", "known_cells",
                "ids_with_all_features_observed", "ids_with_all_features_known",
            )], len(data["profiles"])), expected)
            for profile in data["profiles"].values():
                counts = profile["coverage"]
                self.assertEqual(sum(counts["observed_row_masks"].values()), expected[0])
                self.assertEqual(sum(profile["known_code_profiles"].values()), counts["all_codes_known"])
                self.assertEqual(sum(profile["coded_unknown_profiles"].values()),
                                 counts["all_rows_observed_with_unknown"])
        self.assertEqual(study.report_bytes(self.report), (study.ROOT / study.RESULT).read_bytes())

    def test_direction_and_matched_local_cues(self):
        direct = self.wals["83A/85A"]
        strongest, = direct["family_comparisons"]
        self.assertEqual(direct["coverage"]["all_codes_known"], 1120)
        self.assertEqual((strongest["eligible_rows"], strongest["excluded_known_rows"], strongest["families"]),
                         (981, 139, 164))
        self.assertEqual(strongest["eligible_code_profiles"], {"1/1": 472, "1/2": 14, "2/1": 41, "2/2": 454})
        self.assertEqual(direct["published_contrasts"], {"ov_prepositions": 14, "vo_postpositions": 41})
        self.assertEqual((strongest["published_overall_loss"], strongest["published_conditional_loss"],
                          strongest["published_families_improved"]), ("0.414659", "0.101057", 151))
        for key, eligible, families, scores in [
            ("83A/85A/86A", 797, 136, ("0.330388", "0.205002", "0.170804")),
            ("83A/87A/88A", 865, 139, ("0.460076", "0.441386", "0.369836")),
            ("83A/87A/89A", 882, 144, ("0.506475", "0.497341", "0.282069")),
        ]:
            left, right = self.wals[key]["family_comparisons"]
            self.assertEqual(left["eligible_groups_sha256"], right["eligible_groups_sha256"])
            self.assertEqual(left["eligible_rows"], right["eligible_rows"])
            self.assertEqual(left["families"], right["families"])
            self.assertEqual((left["eligible_rows"], left["families"]), (eligible, families))
            self.assertEqual(left["published_overall_loss"], right["published_overall_loss"])
            self.assertEqual((left["published_overall_loss"], left["published_conditional_loss"],
                              right["published_conditional_loss"]), scores)
        frames = [frame for p in self.wals.values() for frame in p["family_comparisons"]]
        self.assertEqual(len(frames), 22)
        self.assertEqual({name: sum(frame["frame"] == name for frame in frames) for name in
                          ("all_codes_known", "direction", "matched_direction")},
                         {"all_codes_known": 6, "direction": 10, "matched_direction": 6})

    def test_wals_order_predicates_and_linked_constructions(self):
        orders = "/".join(f"{n}A" for n in range(81, 95))
        self.assertEqual(self.wals["81A"]["known_code_profiles"]["7"], 189)
        self.assertEqual(self.wals["81A/81B"]["coverage"]["all_rows_observed"], 67)
        split = self.wals["81A/83A"]["known_code_profiles"]
        self.assertEqual([split[f"7/{n}"] for n in "123"], [24, 63, 99])
        subject = self.wals["81A/82A"]["known_code_profiles"]
        self.assertEqual([subject[f"2/{n}"] for n in "123"], [457, 13, 17])
        self.assertEqual((self.wals[orders]["coverage"]["all_codes_known"],
                          self.wals[orders]["distinct_known_profiles"]), (105, 97))
        mods = self.wals["87A/88A/89A"]["published_contrasts"]
        self.assertEqual((mods["directional_rows"], len(mods["directional_profiles"])), (805, 8))
        self.assertEqual(self.wals["105A"]["known_code_profiles"], {"1": 189, "2": 84, "3": 65, "4": 40})
        self.assertEqual((self.wals["116A"]["known_code_profiles"]["4"],
                          self.wals["116A"]["known_code_profiles"]["6"]), (13, 173))
        clauses = self.wals["125A/126A/127A/128A"]
        self.assertEqual(clauses["published_contrasts"]["all_four_codes_identical"], 33)
        self.assertEqual(clauses["coverage"]["all_codes_known"], 112)

    def test_grambank_coexistence_and_example_states(self):
        known = {
            "GB131/GB132/GB133": (2433, 2301, {"multiple_positive_answers": 186}),
            "GB131/GB132/GB133/GB136": (2408, 1963, {"one_neutral_position_by_fixed_order_code": {"0": 613, "1": 1172}}),
            "GB089/GB090/GB091/GB092/GB522": (1883, 1484, {"any_surveyed_marking_by_recoverable_omission":
                                                        {"0/0": 189, "0/1": 314, "1/0": 196, "1/1": 785}}),
            "GB260/GB262/GB263/GB264": (2226, 1652, {"special_order_and_any_particle_position": 26}),
            "GB327/GB328/GB329/GB330/GB331": (2171, 1241, {"multiple_positive_answers": 372}),
        }
        for key, observed in known.items():
            row = self.gb[key]
            self.assertEqual((row["coverage"]["all_rows_observed"], row["coverage"]["all_codes_known"],
                              row["published_contrasts"]), observed)
        gb = {x["source_language_id"]: x for x in self.gb["GB131/GB132/GB133/GB136"]["examples"]}
        self.assertEqual(gb["anei1239"]["codes"], ["1", "1", "0", "1"])
        self.assertEqual(gb["afad1236"]["row_states"][-1], "coded_unknown")
        self.assertEqual(gb["bamb1266"]["row_states"][-1], "missing_row")
        wals = {x["source_language_id"]: x for x in self.wals["81A/83A"]["examples"]}
        self.assertEqual(wals["ace"]["row_states"], ["no_dominant_order", "no_dominant_order"])
        self.assertEqual(wals["ats"]["row_states"], ["no_dominant_order", "missing_row"])

    def test_queries_preserve_published_axes(self):
        singleton = study.query(self.report, "wals", ("116A",))
        self.assertEqual(singleton["status"], "supported_profile")
        axes = ("86A", "83A", "85A")
        matched = study.query(self.report, "wals", axes)
        self.assertEqual(matched["requested_features"], list(axes))
        self.assertEqual(matched["profile"]["features"], ["83A", "85A", "86A"])
        self.assertEqual([f["predictor"] for f in matched["profile"]["family_comparisons"]], ["83A", "85A"])
        orders = tuple(f"{n}A" for n in range(94, 80, -1))
        self.assertEqual(study.query(self.report, "wals", orders)["profile"]["features"], list(reversed(orders)))
        for source, keys, reason in [
            ("grambank", ("GB134", "GB139"), "profile_not_reviewed"),
            ("wals", ("83A", "GB134"), "feature_outside_scope"),
            ("wals", ("83A", "83A"), "repeated_feature"),
            ("mixed", ("83A", "GB134"), "source_outside_scope"),
        ]:
            q = study.query(self.report, source, keys)
            self.assertEqual((q["status"], q["reason"]), ("unsupported_profile", reason))
            self.assertNotIn("profile", q)

    def test_synthetic_mask_and_direction_selection(self):
        table = {
            "GB131": {"positive": "1", "unknown": "?", "left": "0"},
            "GB136": {"positive": "1", "unknown": "0", "right": "1"},
        }
        ids = ["positive", "unknown", "left", "right", "absent"]
        raw, known = study.group_profile("grambank", ("GB131", "GB136"), table, ids)
        self.assertEqual(raw["coverage"]["observed_row_masks"], {"00": 1, "01": 1, "10": 1, "11": 2})
        self.assertEqual(raw["coded_unknown_profiles"], {"?/0": 1})
        self.assertEqual(known, {"positive": ("1", "1")})
        triple = {"ok": ("1", "2", "1"), "wrong_local": ("1", "3", "1"), "wrong_global": ("3", "2", "1")}
        axes = ("83A", "85A", "86A")
        self.assertEqual(study.comparison_frame(axes, "Matched 83A 86A", triple)[2], {"ok": ("1", "1")})
        self.assertEqual(study.comparison_frame(axes, "Matched 85A 86A", triple)[2], {"ok": ("2", "1")})

    def test_cli_no_success_on_damaged_inputs(self):
        def run(*params):
            mode = ["-O"] if sys.flags.optimize else []
            return subprocess.run([sys.executable, "-B", *mode, str(study.HERE / "syntax.py"), *params],
                                  capture_output=True, check=False)

        def failed(result, diagnostic):
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(result.stdout, b"")
            self.assertIn(diagnostic, result.stderr)

        failed(run("--profile", "wals"), b"one to fourteen feature codes")
        with tempfile.TemporaryDirectory(dir=study.ROOT / ".build") as tmp:
            root = Path(tmp)
            failed(run("--root", tmp), b"sources-v1.json")
            source_pins = self.report["provenance"]["input_pins"]
            shared = Path("docs/project/category-selection-research.py")
            for rel in [
                *(study.GRAMMAR / name for name in study.GRAMMAR_PINS), shared,
                Path("docs/project/syntax-research.py"),
                *(Path(pin["path"]) for source in source_pins.values() for pin in source.values()),
            ]:
                path = root / rel
                path.parent.mkdir(parents=True, exist_ok=True)
                path.symlink_to(study.ROOT / rel)
            script = root / shared
            script.unlink()
            script.write_bytes(b"changed")
            failed(run("--root", tmp), b"category-selection-research.py: SHA-256 mismatch")
            script.unlink()
            script.symlink_to(study.ROOT / shared)
            changed = root / source_pins["grambank"]["values"]["path"]
            changed.unlink()
            changed.write_bytes(b"corrupt")
            failed(run("--root", tmp), b"gb-values.csv: SHA-256 mismatch")
            changed.unlink()
            changed.symlink_to(study.ROOT / source_pins["grambank"]["values"]["path"])

            mutated = json.loads(study.report_bytes(self.report))
            codes = mutated["sources"]["wals"]["profiles"]["83A/85A"]["known_code_profiles"]
            for key, offset in [("1/1", -1), ("1/2", 1), ("2/1", 1), ("2/2", -1)]:
                codes[key] += offset
            result = root / study.RESULT
            result.parent.mkdir(parents=True)
            result.write_bytes(study.report_bytes(mutated))
            failed(run("--root", tmp, "--profile", "grambank", "GB134"), b"differs from verified source replay")


if __name__ == "__main__":
    unittest.main()
