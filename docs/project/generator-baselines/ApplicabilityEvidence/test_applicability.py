"""Exact joins, scoped assessment counts and fail-closed replay checks."""

import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import applicability as audit


class ApplicabilityTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.report = audit.build_report(audit.ROOT)

    def test_published_audit_and_denominators(self):
        report = self.report
        summary = report["summary"]
        self.assertEqual(len(report["comparisons"]), 1317)
        self.assertEqual(summary["comparison_id_coverage"], {
            "matched_forms": 1280, "matched_prompt_without_forms": 0, "no_matched_core_prompt": 37,
        })
        self.assertEqual(summary["wold_core_prompt_coverage"], {
            "matched_c01": 1281, "mapped_outside_c01": 178, "missing_comparison_id": 1, "total": 1460,
        })
        self.assertEqual(summary["matched_core_prompts_without_forms"], 0)
        self.assertEqual(summary["matched_form_records"], 57095)
        self.assertEqual(summary["form_records_by_assessment"], {
            "absent": 195, "blank": 42956, "no_information": 2852,
            "not_applicable": 30, "pre_contact": 7314, "since_contact": 3748,
        })
        self.assertEqual(summary["vocabularies_with_forms"], 41)
        self.assertEqual(summary["vocabulary_meaning_pairs"], 47155)
        self.assertEqual(summary["vocabulary_prompt_pairs"], 47176)
        self.assertEqual(summary["vocabulary_word_pairs"], 51862)
        self.assertEqual(summary["vocabulary_meaning_pairs_with_conflicting_presence"], 120)
        self.assertEqual(summary["explicit_absence"], {
            "form_records": 195, "vocabularies": 25, "comparison_ids": 124,
            "vocabulary_meaning_pairs": 187, "vocabulary_word_pairs": 184,
        })
        witnesses = summary["comparison_ids_with_all_three_uncontested_presence_states"]
        self.assertEqual(len(witnesses), 93)
        self.assertIn("615", witnesses)
        self.assertNotIn("811", witnesses)
        self.assertEqual(audit.report_bytes(report), (audit.ROOT / audit.RESULT).read_bytes())

    def test_many_prompts_and_distinct_namespaces(self):
        index = self.report["comparisons"]
        self.assertEqual(index["906"]["source_prompt_ids"]["ids"], ["1-420", "8-600"])
        p = index["1833"]
        self.assertEqual(p["source_prompt_ids"]["ids"], ["5-440", "5-450"])
        self.assertEqual(p["source_prompt_ids"]["key"], ["Key-2016-1310-537", "Key-2016-1310-538"])
        self.assertEqual(p["wold_core_prompt_form_counts"], {"5-44": 27, "5-45": 35})
        self.assertEqual(p["vocabularies_with_forms"], 34)
        self.assertEqual(sum(p["form_records_by_assessment"].values()), 62)
        self.assertEqual(p["vocabulary_word_pairs"], 52)

    def test_identical_prompt_labels_do_not_join_concepts(self):
        tables = {
            "ids": {"a": {"target": "1", "label": "shared"},
                    "b": {"target": "2", "label": "shared"},
                    "c": {"target": "1", "label": "alternate"}},
            "lingva": {"x": {"target": "2", "label": "shared"}},
            "key": {"z": {"target": "1", "label": "shared"}},
        }
        sources = {name: {"comparison_id": "target"} for name in tables}
        self.assertEqual(audit.comparison_ids(tables, sources, ["ids", "lingva"]), {
            "1": {"ids": ["a", "c"], "key": ["z"]},
            "2": {"ids": ["b"], "lingva": ["x"]},
        })

    def test_scoped_assessments_and_examples(self):
        index = self.report["comparisons"]
        blank = index["1130"]
        self.assertEqual(blank["wold_overlap"], "matched_forms")
        self.assertEqual(set(blank["form_records_by_assessment"]), {"blank"})
        self.assertEqual(index["3203"]["wold_overlap"], "no_matched_core_prompt")
        self.assertEqual(index["3203"]["wold_core_prompt_form_counts"], {})
        self.assertEqual(index["615"]["form_records_by_assessment"], {
            "absent": 3, "blank": 18, "no_information": 2, "pre_contact": 9, "since_contact": 15,
        })
        self.assertEqual(index["615"]["uncontested_presence_vocabularies"], {
            "absent": 3, "pre_contact": 6, "since_contact": 15,
        })
        controls = self.report["controls"]
        fishing = controls["fishing_fields"]
        self.assertEqual(fishing["comparison_ids_in_touched_fields"], 217)
        self.assertEqual(fishing["modern_world_comparison_ids"], ["1296"])
        self.assertEqual(fishing["cannon_or_gun_control"], {
            "comparison_id": "3203", "in_touched_field": True, "from_selected_prompt": False,
        })
        hup = controls["hup_explicit_absence"]
        self.assertEqual(hup["vocabulary_id"], "Hup")
        self.assertEqual({row["word_id"] for row in hup["form_ids"].values()}, {"7251454196178731"})
        self.assertEqual({row["comparison_id"] for row in hup["form_ids"].values()},
                         {"615", "936", "938", "1647"})

    def test_missing_and_conflicting_rows(self):
        prompts = {"p": "1", "q": "1", "r": "2"}
        forms = [
            ("p", "v1", "w", "pre_contact", "f1"),
            ("q", "v1", "w", "absent", "f2"),
            ("p", "v2", "w", "since_contact", "f3"),
            ("q", "v2", "w", "no_information", "f4"),
            ("q", "v3", "w", "absent", "f5"),
            ("q", "v3", "w", "blank", "f6"),
            ("q", "v3", "w", "not_applicable", "f7"),
        ]
        index, summary, _ = audit.overlap_index(dict.fromkeys(["1", "2", "3"], {}), prompts, forms)
        self.assertEqual(index["1"]["uncontested_presence_vocabularies"], {"absent": 1, "since_contact": 1})
        self.assertEqual(index["1"]["conflicting_presence_vocabularies"], 1)
        self.assertEqual(index["1"]["vocabulary_word_pairs"], 3)
        self.assertEqual(index["1"]["vocabulary_prompt_pairs"], 5)
        self.assertEqual(index["2"]["wold_overlap"], "matched_prompt_without_forms")
        self.assertEqual(index["2"]["wold_core_prompt_form_counts"], {"r": 0})
        self.assertEqual(index["3"]["wold_overlap"], "no_matched_core_prompt")
        self.assertEqual(summary["comparison_ids_with_all_three_uncontested_presence_states"], [])

    def cli(self, *args):
        mode = ["-O"] if sys.flags.optimize else []
        return subprocess.run([sys.executable, "-B", *mode, str(audit.HERE / "applicability.py"), *args],
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False)

    def check_failure(self, result, detail):
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
        self.assertIn(detail, result.stderr)

    def test_exact_queries_and_invalid_ids(self):
        for id_, state in [("1833", "matched_forms"), ("3203", "no_matched_core_prompt"),
                           ("9999999", None)]:
            with self.subTest(id=id_):
                result = self.cli("--id", id_)
                self.assertEqual(result.returncode, 0, result.stderr)
                parsed = json.loads(result.stdout)
                self.assertEqual(parsed, audit.query(self.report, id_))
                if state is None:
                    self.assertNotIn("evidence", parsed)
                else:
                    self.assertEqual(parsed["evidence"]["wold_overlap"], state)

        for id_ in ["", "0615", "６１５", "+615", "0", "horse"]:
            with self.subTest(invalid=id_):
                self.check_failure(self.cli("--id", id_), b"canonical positive decimal")
        self.check_failure(self.cli("--id", "615", "--id", "936"), b"only be supplied once")

    def test_missing_mutated_and_count_preserving_mutation(self):
        with tempfile.TemporaryDirectory(dir=audit.ROOT / ".build") as scratch:
            root = Path(scratch)
            self.check_failure(self.cli("--root", scratch), b"sources-v1.json")
            for path in [audit.RESULT, audit.WOLD_ARCHIVE, "data/common-concepts/sources.json",
                         ".build/m3-sources/concepticon.tsv", ".build/m3-sources/ids.csv",
                         ".build/m3-sources/key.tsv", ".build/m3-sources/lj.tsv",
                         "data/common-concepts/concepts.tsv",
                         *(audit.BASELINES / "C01" / name for name in audit.C01_PINS)]:
                dest = root / path
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(audit.ROOT / path, dest)

            manifest = root / audit.BASELINES / "C01/sources-v1.json"
            original = manifest.read_bytes()
            manifest.write_bytes(original.replace(b"IDS CLDF v4.4", b"IDS CLDF v3.0"))
            self.check_failure(self.cli("--root", scratch), b"SHA-256 mismatch")
            manifest.write_bytes(original)

            wold = root / audit.WOLD_ARCHIVE
            original = wold.read_bytes()
            wold.unlink()
            self.check_failure(self.cli("--root", scratch), b"wold.zip")
            wold.write_bytes(original + b"\n")
            self.check_failure(self.cli("--root", scratch), b"SHA-256 mismatch")
            wold.write_bytes(original)

            positive = self.cli("--root", scratch)
            self.assertEqual(positive.returncode, 0, positive.stderr)
            self.assertEqual(positive.stdout, (root / audit.RESULT).read_bytes())
            altered = self.report["comparisons"]
            first = altered["1833"]["wold_core_prompt_form_counts"]
            changed = json.loads(positive.stdout)
            target = changed["comparisons"]["1833"]["wold_core_prompt_form_counts"]
            target["5-44"], target["5-45"] = first["5-45"], first["5-44"]
            self.assertEqual(sum(first.values()), sum(target.values()))
            (root / audit.RESULT).write_bytes(audit.report_bytes(changed))
            self.check_failure(self.cli("--root", scratch, "--id", "615"), b"differs from verified source")


if __name__ == "__main__":
    unittest.main()
