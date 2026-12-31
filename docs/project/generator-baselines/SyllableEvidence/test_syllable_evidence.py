"""Check the WALS join, separate Phonotacticon controls and replay integrity."""

from copy import deepcopy
from fractions import Fraction
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import syllable_evidence as evidence


TABLE = json.loads((evidence.HERE / "syllables-v1.json").read_bytes())


class SyllableEvidenceTests(unittest.TestCase):
    def temporary_directory(self):
        scratch = evidence.ROOT / ".build/C02SyllableEvidence"
        scratch.mkdir(parents=True, exist_ok=True)
        return tempfile.TemporaryDirectory(dir=scratch)

    def invoke(self, *args):
        command = [sys.executable, "-B"]
        if sys.flags.optimize:
            command.append("-O")
        command.extend([evidence.__file__, *args])
        return subprocess.run(command, capture_output=True, text=True, check=False)

    def test_matched_bands_and_missing_rows_in_each_denominator(self):
        wals = TABLE["wals"]
        self.assertEqual(wals["coverage"], {
            "matched": 482, "consonant_band_only": 81, "syllable_complexity_only": 4,
            "neither_in_phonology_study_cohort": 295, "neither_in_registry": 3006,
        })
        self.assertEqual(wals["matched_genera"], 315)
        self.assertEqual(wals["features"]["1A"]["observed"], 563)
        self.assertEqual(wals["features"]["12A"]["observed"], 486)
        self.assertEqual(wals["complexity_denominators"], {
            "simple": {"code": "12A-1", "observed": 61, "matched": 60, "missing_consonant_band": 1},
            "moderate": {"code": "12A-2", "observed": 274, "matched": 273, "missing_consonant_band": 1},
            "complex": {"code": "12A-3", "observed": 151, "matched": 149, "missing_consonant_band": 2},
        })
        bands = [wals["by_consonant_band"][band] for band in evidence.BANDS]
        self.assertEqual([row["observed_consonant_band"] for row in bands], [89, 122, 201, 94, 57])
        self.assertEqual([row["matched_denominator"] for row in bands], [76, 101, 177, 77, 51])
        self.assertEqual([row["missing_complexity"] for row in bands], [13, 21, 24, 17, 6])
        self.assertEqual([[row["complexity_counts"][label] for label in evidence.CLASSES.values()]
                          for row in bands], [[23, 42, 11], [13, 70, 18], [15, 100, 62], [4, 40, 33], [5, 21, 25]])
        self.assertEqual(sum(Fraction(row["equal_genus_denominator"]) for row in bands), 315)

    def test_reports_the_19_to_25_matched_premise_and_inclusive_boundaries(self):
        wals = TABLE["wals"]
        for count in (19, 21, 25):
            with self.subTest(count=count):
                result = evidence.compare_consonants(wals, count)
                self.assertEqual((result["status"], result["wals_band"]), ("available", "1A-3"))
                self.assertEqual(result["consonant_range"], [19, 25])
                self.assertEqual(result["matched_denominator"], 177)
                self.assertEqual(result["complexity_counts"], {"simple": 15, "moderate": 100, "complex": 62})
                self.assertEqual(result["complex_share"], "62/177")
                self.assertEqual(result["equal_genus_denominator"], "7937/70")
                self.assertEqual(result["equal_genus_masses"],
                                 {"simple": "1273/144", "moderate": "336019/5040", "complex": "303/8"})
                self.assertEqual(result["equal_genus_complex_share"], "10605/31748")
        ends = {6: "1A-1", 14: "1A-1", 15: "1A-2", 18: "1A-2", 26: "1A-4", 33: "1A-4", 34: "1A-5", 120: "1A-5"}
        self.assertEqual({count: evidence.compare_consonants(wals, count)["wals_band"] for count in ends}, ends)
        for count in (0, 5):
            self.assertEqual(evidence.compare_consonants(wals, count), {
                "status": "unavailable", "consonant_count": count, "reason": "outside_observed_wals_bands",
            })
        with self.assertRaisesRegex(ValueError, "must be nonnegative"):
            evidence.compare_consonants(wals, -1)

    def test_genus_weights_span_bands_and_an_empty_matched_stratum_has_no_share(self):
        rows = [("g", "1A-1", "12A-1"), ("g", "1A-3", "12A-3"), ("h", "1A-3", "12A-1")]
        bands = evidence.band_evidence(rows, {"1A-1": 1, "1A-3": 3, "1A-4": 1})
        self.assertEqual(bands["1A-1"]["equal_genus_denominator"], "1/2")
        self.assertEqual(bands["1A-3"]["equal_genus_denominator"], "3/2")
        self.assertEqual(bands["1A-3"]["complex_share"], "1/2")
        self.assertEqual(bands["1A-3"]["equal_genus_complex_share"], "1/3")
        empty = bands["1A-4"]
        self.assertEqual((empty["matched_denominator"], empty["missing_complexity"]), (0, 1))
        self.assertIsNone(empty["complex_share"])
        self.assertIsNone(empty["equal_genus_complex_share"])
        self.assertEqual(evidence.compare_consonants({"by_consonant_band": bands}, 30), {
            "status": "unavailable", "consonant_count": 30, "wals_band": "1A-4",
            "reason": "no_matched_records_in_band",
        })

    def test_published_phonotacticon_margins_and_literal_controls_stand_alone(self):
        sample = TABLE["phonotacticon"]
        self.assertEqual((sample["records"], sample["records_with_missing_parts"]), (516, 84))
        self.assertEqual(sample["missing_by_part"], {
            "Onset": {"question_mark": 82, "blank": 0}, "Nucleus": {"question_mark": 59, "blank": 0},
            "Coda": {"question_mark": 84, "blank": 0},
        })
        self.assertEqual(sample["markers"], {"missing_field": "?", "empty_margin_option": "#"})
        self.assertEqual(sample["margins"]["complete_fields_denominator"], 432)
        self.assertEqual(sample["margins"]["onset_by_coda"], {
            "includes_empty": {"empty_only": 15, "filled_option": 324},
            "omits_empty": {"empty_only": 5, "filled_option": 88},
        })
        self.assertEqual(sample["margins"]["exact_coda_control"], {"ordered_tokens": ["#", "n", "ŋ"], "count": 11})
        for token, counts in (("pl", {"Onset": 92, "Coda": 4}), ("lp", {"Onset": 8, "Coda": 26})):
            self.assertEqual(evidence.compare_cluster(sample, token), {
                "token": token, "complete_fields_with_literal_p_and_l_denominator": 402,
                "records_listing_token": counts,
            })
        with self.assertRaisesRegex(ValueError, "unsupported literal cluster"):
            evidence.compare_cluster(sample, "tpl")

    def test_missing_empty_and_literal_sequences_remain_different(self):
        _, _, sound, phonology = evidence.load_sources()
        rows = [
            {"Glottocode": f"test{index}", "Lect": "synthetic", "Onset": onset, "Nucleus": nucleus,
             "Coda": coda, "Phoneme": phonemes}
            for index, (onset, nucleus, coda, phonemes) in enumerate((
                ("# pl", "a", "# n ŋ", "p l a n ŋ"),
                ("?", "a", "#", "p l a"),
                ("# pl", " ", "lp #", "p l a"),
                ("[pl] tpl", "a", "lpʰ #", "p l t a"),
                ("lp", "a", "# ŋ n", "p l a n ŋ"),
                ("pl", "a", "#", "p a"),
            ))
        ]
        baseline = phonology["summary_phonotacticon"](rows, sound["record_digest"])
        sample = evidence.phonotacticon_evidence(baseline)
        self.assertEqual(sample["missing_by_part"]["Onset"], {"question_mark": 1, "blank": 0})
        self.assertEqual(sample["missing_by_part"]["Nucleus"], {"question_mark": 0, "blank": 1})
        self.assertEqual(sample["margins"]["complete_fields_denominator"], 4)
        self.assertEqual(sample["margins"]["onset_by_coda"], {
            "includes_empty": {"empty_only": 0, "filled_option": 1},
            "omits_empty": {"empty_only": 1, "filled_option": 2},
        })
        self.assertEqual(sample["margins"]["exact_coda_control"]["count"], 1)
        self.assertEqual(sample["literal_clusters"]["complete_fields_with_literal_p_and_l_denominator"], 3)
        self.assertEqual(sample["literal_clusters"]["records_listing_token"], {
            "pl": {"Onset": 1, "Coda": 0}, "lp": {"Onset": 1, "Coda": 0},
        })
        with self.assertRaisesRegex(ValueError, "whole missing field"):
            phonology["summary_phonotacticon"]([dict(rows[0], Onset="? #")], sound["record_digest"])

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
        bands = changed["wals"]["by_consonant_band"]
        for key, delta in (("1A-1", 1), ("1A-2", -1)):
            bands[key]["complexity_counts"]["simple"] += delta
            bands[key]["complexity_counts"]["moderate"] -= delta
        with patch.object(evidence, "build_report", return_value=changed):
            with self.assertRaisesRegex(ValueError, "syllables-v1.json: differs"):
                evidence.verify(evidence.ROOT, evidence.ROOT)

    def test_cli_fails_closed_for_invalid_queries_missing_or_corrupted_inputs(self):
        for args in (("--cluster", "tpl"), ("--margins", "--cluster", "pl"), ("--consonants", "-1"),
                     ("--consonants", "19", "--consonants", "25"), ("--cluster", "pl", "--cluster", "lp")):
            with self.subTest(args=args):
                result = self.invoke(*args)
                self.assertEqual(result.returncode, 2)
                self.assertEqual(result.stdout, "")
        with self.temporary_directory() as folder:
            for corrupt in (False, True):
                if corrupt:
                    (Path(folder) / "languages.csv").write_bytes(b"ID,Parent_ID\nx,genus-test\n")
                with self.subTest(corrupt=corrupt):
                    result = self.invoke(folder, folder)
                    self.assertEqual(result.returncode, 1)
                    self.assertEqual(result.stdout, "")
                    self.assertIn("languages.csv", result.stderr)
                    if corrupt:
                        self.assertIn("SHA-256 mismatch", result.stderr)


if __name__ == "__main__":
    unittest.main()
