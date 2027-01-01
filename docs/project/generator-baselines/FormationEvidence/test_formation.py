"""Exact prompt identity, denominator, normalization and fail-closed controls."""

import json
import subprocess
import sys
import tempfile
import unittest
from fractions import Fraction
from pathlib import Path

import formation as study


class FormationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.report, cls.profiles, cls.registry = study.build_report(study.ROOT)

    def test_denominators_and_frozen_bytes(self):
        overlap = self.report["c01_overlap"]
        self.assertEqual((overlap["catalogue_comparison_ids"], overlap["matched_comparison_ids"],
                          overlap["matched_source_prompt_ids"], overlap["without_exact_match"]),
                         (1317, 1280, 1281, 37))
        self.assertEqual(self.report["all_wold"]["denominators"]["word_prompt_records"], 64289)
        self.assertEqual(self.report["all_wold"]["denominators"]["vocabulary_word_pairs"], 57926)
        self.assertEqual(self.report["all_wold"]["distinct_vocabulary_word_analysis_counts"]["unknown"], 4)
        expected = {
            "all_recorded": (57095, 51862, 47176, 47155),
            "known_analysis": (57091, 51858, 47174, 47153),
            "no_borrowing_evidence": (42030, 37893, 36530, 36513),
        }
        for cohort, counts in expected.items():
            n = overlap[cohort]["denominators"]
            self.assertEqual(tuple(n[key] for key in ("word_prompt_records", "vocabulary_word_pairs",
                                                    "vocabulary_prompt_pairs", "vocabulary_comparison_pairs")),
                             counts)
        self.assertEqual(study.report_bytes(self.report), (study.ROOT / study.RESULT).read_bytes())

    def test_published_prompt_examples_and_exact_contrasts(self):
        expected = {
            "1-81": ("221", 41, [41, 0, 0, 1, 0], "compound", "1/42", "1/41"),
            "1-88": ("10", 40, [30, 2, 2, 6, 2], "compound", "1/7", "11/80"),
            "20-51": ("1858", 33, [7, 1, 19, 11, 4], "derived", "19/42", "5/11"),
            "17-27": ("1038", 41, [33, 1, 19, 5, 2], "derived", "19/60", "57/164"),
        }
        for prompt, (comparison, cells, counts, label, word_share, cell_share) in expected.items():
            with self.subTest(prompt=prompt):
                row = self.profiles[prompt]
                known = row["known_analysis"]
                self.assertEqual(row["comparison_id"], comparison)
                self.assertEqual(known["denominators"]["vocabulary_prompt_pairs"], cells)
                self.assertEqual([known["analysis_counts"][key] for key in study.KNOWN], counts)
                self.assertEqual(known["word_count_shares"][label], word_share)
                self.assertEqual(known["equal_cell_shares"][label], cell_share)
        strict = self.profiles["17-27"]["no_borrowing_evidence"]
        self.assertEqual((strict["word_count_shares"]["derived"], strict["equal_cell_shares"]["derived"]),
                         ("18/29", "23/36"))
        for profile in self.profiles.values():
            for sample in ("known_analysis", "no_borrowing_evidence"):
                for share in ("word_count_shares", "equal_cell_shares"):
                    weights = profile[sample][share]
                    if weights is not None:
                        self.assertEqual(sum(map(Fraction, weights.values())), 1)

    def test_source_expression_alternatives_and_empty_cells(self):
        cells = {(row["vocabulary_id"], row["source_prompt_id"]): row for row in self.report["cell_examples"]}
        jap = cells["Japanese", "1-88"]["no_borrowing_evidence"]
        self.assertEqual(jap["denominators"]["word_prompt_records"], 2)
        self.assertEqual(jap["denominators"]["vocabulary_prompt_pairs"], 1)
        self.assertEqual(jap["equal_cell_shares"]["compound"], "1/2")
        self.assertEqual(jap["equal_cell_shares"]["unanalyzed"], "1/2")
        self.assertEqual(cells["Malagasy", "20-51"]["no_borrowing_evidence"]["equal_cell_shares"]["derived"], "3/4")
        fisher = cells["Japanese", "20-51"]
        self.assertEqual(fisher["known_analysis"]["equal_cell_shares"]["derived"], "1")
        self.assertEqual(fisher["no_borrowing_evidence"]["support"], "no_eligible_cells")
        self.assertIsNone(fisher["no_borrowing_evidence"]["equal_cell_shares"])
        fire = cells["Indonesian", "1-81"]
        self.assertEqual(fire["known_analysis"]["analysis_counts"]["unanalyzed"], 2)
        self.assertEqual(fire["no_borrowing_evidence"]["analysis_counts"]["unanalyzed"], 1)
        self.assertEqual(fire["known_analysis"]["equal_cell_shares"],
                         fire["no_borrowing_evidence"]["equal_cell_shares"])
        self.assertEqual(cells["Romanian", "1-88"]["no_borrowing_evidence"]["equal_cell_shares"]["phrase"], "1")
        unknown = cells["Mapudungun", "6-41"]
        self.assertEqual(unknown["all_recorded"]["analysis_counts"]["unknown"], 1)
        self.assertEqual(unknown["known_analysis"]["support"], "no_eligible_cells")
        self.assertIsNone(unknown["known_analysis"]["word_count_shares"])

    def test_collision_and_query_identity(self):
        for prompt, records, cells in (("5-44", 27, 25), ("5-45", 35, 30)):
            info = study.query(self.profiles, self.registry, prompt)
            self.assertEqual(info["comparison_id"], "1833")
            self.assertEqual(info["comparison_prompt_ids"], ["5-44", "5-45"])
            n = info["all_recorded"]["denominators"]
            self.assertEqual((n["word_prompt_records"], n["vocabulary_prompt_pairs"]), (records, cells))
        self.assertEqual(self.profiles["1-81"]["known_analysis"]["equal_cell_shares"]["derived"], "0")
        for prompt, state in [("12-01", "matched_prompt"), ("13", "outside_c01_overlap"),
                              ("23-1", "outside_c01_overlap"), ("99-99999", "unknown_source_prompt")]:
            self.assertEqual(study.canonical_prompt(prompt), prompt)
            result = study.query(self.profiles, self.registry, prompt)
            self.assertEqual(result["status"], state)
            self.assertEqual("known_analysis" in result, state == "matched_prompt")

    def test_validation_preserves_word_identity_and_scope(self):
        a = {"ID": "a", "Language_ID": "one", "Parameter_ID": "p", "Word_ID": "w",
             "Form": "demo", "Analyzability": "analyzable phrasal", "Borrowed": study.NO_BORROWING_EVIDENCE}
        same_local = {**a, "ID": "b", "Parameter_ID": "q"}
        other_vocab = {**a, "ID": "c", "Language_ID": "two", "Analyzability": "unanalyzable"}
        probe = list(study.observations([a, same_local, other_vocab], {"p", "q"}, {"one", "two"}))
        n = study.denominators(probe, {"p": "1", "q": "1"})
        self.assertEqual((n["word_prompt_records"], n["vocabulary_word_pairs"],
                          n["vocabulary_prompt_pairs"], n["vocabulary_comparison_pairs"]), (3, 2, 3, 2))
        for changed, error in [
            ({**a, "ID": "a2"}, "duplicate vocabulary-prompt-word"),
            ({**same_local, "Borrowed": "1. clearly borrowed"}, "conflicting vocabulary-word"),
            ({**same_local, "Analyzability": "unverified"}, "unknown analysis label"),
            ({**same_local, "Parameter_ID": "outside"}, "missing vocabulary, prompt, word ID or form"),
        ]:
            with self.subTest(changed=changed):
                with self.assertRaisesRegex(ValueError, error):
                    list(study.observations([a, changed], {"p", "q"}, {"one", "two"}))

    def test_cli_fails_before_output_for_changed_input_and_result(self):
        def run(*params):
            mode = ["-O"] if sys.flags.optimize else []
            return subprocess.run([sys.executable, "-B", *mode, str(study.HERE / "formation.py"), *params],
                                  capture_output=True, check=False)

        def failed(result, diagnostic):
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(result.stdout, b"")
            self.assertIn(diagnostic, result.stderr)

        failed(run("--prompt", "fire"), b"exact numeric WOLD prompt ID")
        failed(run("--prompt", "1-81", "--prompt", "1-88"), b"only be supplied once")
        with tempfile.TemporaryDirectory(dir=study.ROOT / ".build") as tmp:
            root = Path(tmp)
            failed(run("--root", tmp), b"results-v1.json")
            for rel in [
                *(study.APPLICABILITY / name for name in study.APPLICABILITY_PINS),
                *(study.BASELINES / "C01" / name for name in ("sources-v1.json", "verify.py")),
                *(Path("data/common-concepts") / name for name in ("sources.json", "concepts.tsv")),
                *(Path(".build/m3-sources") / name for name in ("concepticon.tsv", "ids.csv", "key.tsv", "lj.tsv")),
            ]:
                path = root / rel
                path.parent.mkdir(parents=True, exist_ok=True)
                path.symlink_to(study.ROOT / rel)
            archive_rel = self.report["sources"]["wold"]["archive_path"]
            archive = root / archive_rel
            archive.parent.mkdir(parents=True)
            failed(run("--root", tmp), b"wold.zip")
            archive.write_bytes(b"corrupt")
            failed(run("--root", tmp), b"wold.zip: SHA-256 mismatch")
            archive.unlink()
            archive.symlink_to(study.ROOT / archive_rel)

            data = json.loads(study.report_bytes(self.report))
            a, b = data["prompt_examples"]["5-44"], data["prompt_examples"]["5-45"]
            data["prompt_examples"]["5-44"], data["prompt_examples"]["5-45"] = b, a
            output = root / study.RESULT
            output.parent.mkdir(parents=True)
            output.write_bytes(study.report_bytes(data))
            failed(run("--root", tmp, "--prompt", "1-81"), b"differs from verified source replay")


if __name__ == "__main__":
    unittest.main()
