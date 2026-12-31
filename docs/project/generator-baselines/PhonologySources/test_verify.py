"""Integrity and evidence boundaries for the frozen phonology studies."""

from copy import deepcopy
import csv
import hashlib
import json
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile
import unittest

import verify


SCRATCH = verify.ROOT / ".build" / "C01PhonologySources"
INVENTORY = verify.ROOT / ".build" / "inventory-research"
PHONOTACTICON = verify.ROOT / ".build" / "phonotactics-research"
MANIFEST = json.loads((verify.HERE / "sources-v1.json").read_text(encoding="utf-8"))
HELPERS = runpy.run_path(str(verify.SOUND / "verify.py"))
DIGEST = HELPERS["record_digest"]


def allophone(key, phoneme, labels, *, code="test1234", marginal="FALSE", kind="consonant"):
    return {
        "InventoryID": key, "Phoneme": phoneme, "Allophones": labels, "Glottocode": code,
        "Marginal": marginal, "SegmentClass": kind, "Source": "test",
    }


class VerificationTests(unittest.TestCase):
    def setUp(self):
        SCRATCH.mkdir(parents=True, exist_ok=True)
        temporary = tempfile.TemporaryDirectory(dir=SCRATCH)
        self.addCleanup(temporary.cleanup)
        self.folder = Path(temporary.name)

    def invoke(self, phonotacticon):
        mode = ["-O"] if sys.flags.optimize else []
        return subprocess.run(
            [sys.executable, "-B", *mode, verify.HERE / "verify.py", INVENTORY, phonotacticon],
            cwd=self.folder, capture_output=True, text=True, check=False,
        )

    def mini_wals(self, values):
        tables = {
            "languages.csv": ["ID,Parent_ID,Glottocode", "l1,genus-x,one", "l2,genus-x,two", "l3,genus-y,"],
            "codes.csv": ["ID,Parameter_ID,Number", "13A-1,13A,1", "14A-1,14A,1", "12A-1,12A,1"],
            "values.csv": ["ID,Language_ID,Parameter_ID,Value,Code_ID", *values],
        }
        pins = {}
        for file, rows in tables.items():
            raw = ("\n".join(rows) + "\n").encode("ascii")
            (self.folder / file).write_bytes(raw)
            pins[file] = hashlib.sha256(raw).hexdigest()
        return verify.summary_wals(self.folder, pins, HELPERS)

    def test_allophone_reports_preserve_filters_and_reporting_units(self):
        rows = [
            allophone("1", "k", "k k NA", marginal="NA"),
            allophone("1", "p", "p pʰ p"),
            allophone("2", "k", "NA"),
            allophone("2", "p", ""),
            allophone("2", "t", "d"),
            allophone("3", "m", "NA"),
            allophone("4", "k", "k", code="NA", marginal="TRUE", kind="tone"),
            allophone("5", "t", "t", marginal="TRUE", kind="tone"),
            allophone("6", "t", "t", kind="tone"),
        ]
        report = verify.summary_pronunciation(rows, DIGEST)
        self.assertEqual(report["excluded_rows"], {
            "missing_glottocode": 1, "explicitly_marginal": 1, "outside_consonants_and_vowels": 1,
        })
        self.assertEqual(report["eligible_rows_unknown_marginality"], 1)
        self.assertEqual(report["allophone_row_kinds"], {
            "empty_field": 1, "na_only": 2, "inventory_label_only": 1, "one_other_label": 1, "multiple": 1,
        })
        self.assertEqual(report["rows_with_repeated_usable_label_tokens"], 2)
        self.assertEqual(report["inventories_any_label"], 2)
        self.assertEqual(report["inventories_multi_label_row"], 1)
        self.assertEqual(report["inventories_no_usable_label"], 1)
        self.assertEqual(report["mixed_reporting_glottocodes"], 1)
        missing_column = rows[0].copy()
        del missing_column["Allophones"]
        with self.assertRaisesRegex(ValueError, "missing Allophones column"):
            verify.summary_pronunciation([missing_column], DIGEST)
        with self.assertRaisesRegex(ValueError, "inconsistent inventory code"):
            verify.summary_pronunciation([rows[0], allophone("1", "t", "t", code="other123")], DIGEST)

    def test_allophone_swap_preserves_counts_but_changes_provenance(self):
        original = [allophone("1", "k", "q x"), allophone("1", "p", "b f")]
        swapped = deepcopy(original)
        swapped[0]["Allophones"], swapped[1]["Allophones"] = "b f", "q x"
        prior = verify.summary_pronunciation(original, DIGEST)
        actual = verify.summary_pronunciation(swapped, DIGEST)
        field = "reporting_provenance_sha256"
        self.assertNotEqual(prior[field], actual[field])
        self.assertEqual({k: v for k, v in prior.items() if k != field}, {k: v for k, v in actual.items() if k != field})
        with self.assertRaisesRegex(ValueError, r"expected\.reporting_provenance_sha256"):
            HELPERS["require_expected"](actual, prior)

    def test_missing_and_corrupt_phonotacticon_fail_without_a_report(self):
        missing = self.invoke(self.folder)
        self.assertEqual(missing.returncode, 1, missing)
        self.assertEqual(missing.stdout, "")
        self.assertIn(verify.PHONOTACTICON, missing.stderr)
        path = self.folder / verify.PHONOTACTICON
        path.write_text("invalid\n", encoding="utf-8")
        corrupt = self.invoke(self.folder)
        self.assertEqual(corrupt.returncode, 1, corrupt)
        self.assertEqual(corrupt.stdout, "")
        self.assertIn("SHA-256 mismatch", corrupt.stderr)

    def test_phonotacticon_missing_markers_are_not_empty_margins(self):
        sample = [
            {"Glottocode": "first", "Lect": "A", "Onset": "# [pl]", "Nucleus": "a", "Coda": "#", "Phoneme": "p l a"},
            {"Glottocode": "second", "Lect": "B", "Onset": "?", "Nucleus": "a", "Coda": "#", "Phoneme": "p l a"},
            {"Glottocode": "third", "Lect": "C", "Onset": "p", "Nucleus": "", "Coda": "pl", "Phoneme": "p l a"},
        ]
        result = verify.summary_phonotacticon(sample, DIGEST)
        self.assertEqual(result["all_parts_listed"], 1)
        self.assertEqual(result["missing_by_part"]["Onset"], {"blank": 0, "question_mark": 1})
        self.assertEqual(result["missing_by_part"]["Nucleus"], {"blank": 1, "question_mark": 0})
        self.assertEqual(result["margin_table"]["includes_empty"]["empty_only"], 1)
        self.assertEqual(result["literal_clusters"]["pl"], {"Onset": 0, "Coda": 0})
        with self.assertRaisesRegex(ValueError, "must be the whole missing field"):
            verify.summary_phonotacticon([{**sample[0], "Onset": "# ?"}], DIGEST)
        with self.assertRaisesRegex(ValueError, "duplicate Glottocode"):
            verify.summary_phonotacticon([sample[0], {**sample[0], "Lect": "Another"}], DIGEST)

    def test_phonotacticon_real_equal_count_swap_with_updated_raw_pin(self):
        pin = MANIFEST["phonotacticon"]["sha256"]
        rows = list(verify.phonotacticon_rows(PHONOTACTICON, pin))
        indexed = {row["Glottocode"]: row for row in rows}
        first, second = indexed["akaj1239"], indexed["amdo1237"]
        first["Coda"], second["Coda"] = second["Coda"], first["Coda"]
        path = self.folder / verify.PHONOTACTICON
        with path.open("w", encoding="utf-8", newline="") as stream:
            writer = csv.DictWriter(stream, fieldnames=rows[0], lineterminator="\n")
            writer.writeheader()
            writer.writerows(rows)
        repinned = hashlib.sha256(path.read_bytes()).hexdigest()
        result = verify.summary_phonotacticon(verify.phonotacticon_rows(self.folder, repinned), DIGEST)
        expected = MANIFEST["expected"]["phonotacticon"]
        field = "row_provenance_sha256"
        self.assertEqual({k: v for k, v in expected.items() if k != field}, {k: v for k, v in result.items() if k != field})
        with self.assertRaisesRegex(ValueError, r"expected\.row_provenance_sha256"):
            HELPERS["require_expected"](result, expected)

    def test_pinned_reports_and_scope_denominators(self):
        result = self.invoke(PHONOTACTICON)
        self.assertEqual(result.returncode, 0, result)
        self.assertEqual(result.stderr, "")
        report = json.loads(result.stdout)
        wals, p, a = (report[key] for key in ("wals", "phonotacticon", "pronunciation_reporting"))
        self.assertEqual(wals["study_cohort"], {"language_ids": 862, "observations": 3401})
        self.assertEqual([wals["pairwise_joins"][key]["matched"] for key in ("1A/12A", "12A/13A", "13A/14A")],
                         [482, 472, 201])
        self.assertEqual(wals["features"]["13A"]["code_counts"]["13A-1"], 307)
        self.assertEqual((p["records"], p["all_parts_listed"], p["p_and_l_sample"]), (516, 432, 402))
        self.assertEqual(p["literal_clusters"], {"lp": {"Coda": 26, "Onset": 8}, "pl": {"Coda": 4, "Onset": 92}})
        self.assertEqual((a["eligible_rows"], a["inventories"], a["inventories_any_label"], a["inventories_multi_label_row"]),
                         (101918, 3018, 1332, 919))
        self.assertEqual((a["repeated_glottocodes"], a["mixed_reporting_glottocodes"]), (531, 316))
        self.assertEqual(a["allophone_row_kinds"]["inventory_label_only"], 40357)

    def test_sound_sources_dependency_byte_pin(self):
        changed = deepcopy(MANIFEST)
        changed["sound_sources"]["sources-v1.json"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "SoundSources/sources-v1.json: SHA-256 mismatch"):
            verify.source_pins(changed)

    def test_wals_missing_and_no_tone_are_distinct_and_joins_are_pairwise(self):
        values = ["v1,l1,13A,1,13A-1", "v2,l2,14A,1,14A-1", "v3,l1,12A,1,12A-1"]
        result = self.mini_wals(values)
        self.assertEqual(result["features"]["13A"]["code_counts"], {"13A-1": 1})
        self.assertEqual(result["features"]["13A"]["missing_in_language_registry"], 2)
        self.assertEqual(result["pairwise_joins"]["12A/13A"]["matched"], 1)
        self.assertEqual(result["pairwise_joins"]["13A/14A"]["matched"], 0)
        self.assertEqual(result["pairwise_joins"]["13A/14A"]["left_only"], 1)
        self.assertEqual(result["pairwise_joins"]["13A/14A"]["right_only"], 1)
        with self.assertRaisesRegex(ValueError, "duplicate observation for l1/13A"):
            self.mini_wals([*values, "another-id,l1,13A,1,13A-1"])
        with self.assertRaisesRegex(ValueError, "code 14A-1 disagrees"):
            self.mini_wals(["v1,l1,13A,1,14A-1", *values[1:]])


if __name__ == "__main__":
    unittest.main()
