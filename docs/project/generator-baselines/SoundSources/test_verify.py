"""Integrity and evidence-unit controls for the pinned sound studies."""

import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

import verify


SCRATCH = verify.ROOT / ".build" / "C01SoundSources"
INPUTS = verify.ROOT / ".build" / "inventory-research"
VALUE_ROWS = [
    "v1,l1,10A,2,10A-2",
    "v2,l2,10A,1,10A-1",
    "v3,l3,1A,1,1A-1",
]


def phoible_row(key, code, label, marginal="FALSE", kind="consonant"):
    return {
        "InventoryID": key, "Glottocode": code, "Source": "fixture",
        "Phoneme": label, "Marginal": marginal, "SegmentClass": kind,
    }


class VerificationTests(unittest.TestCase):
    def setUp(self):
        SCRATCH.mkdir(parents=True, exist_ok=True)
        temporary = tempfile.TemporaryDirectory(dir=SCRATCH)
        self.addCleanup(temporary.cleanup)
        self.folder = Path(temporary.name)

    def invoke(self, folder):
        mode = ["-O"] if sys.flags.optimize else []
        return subprocess.run(
            [sys.executable, "-B", *mode, verify.HERE / "verify.py", folder],
            cwd=self.folder, capture_output=True, text=True, check=False,
        )

    def mini_wals(self, values):
        tables = {
            "languages.csv": [
                "ID,Parent_ID,Glottocode", "l1,genus-a,lang1234", "l2,genus-a,lang1234",
                "l3,genus-b,", "l4,,",
            ],
            "codes.csv": ["ID,Parameter_ID,Number", "10A-1,10A,1", "10A-2,10A,2", "1A-1,1A,1"],
            "values.csv": ["ID,Language_ID,Parameter_ID,Value,Code_ID", *values],
        }
        pins = {}
        for name, rows in tables.items():
            raw = ("\n".join(rows) + "\n").encode("ascii")
            (self.folder / name).write_bytes(raw)
            pins[name] = hashlib.sha256(raw).hexdigest()
        return verify.summary_wals(self.folder, pins)

    def test_absence_and_missing_use_distinct_wals_language_ids(self):
        result = self.mini_wals(VALUE_ROWS)
        self.assertEqual(result["study_cohort"], {
            "language_ids": 3, "observations": 3, "ids_without_glottocode": 1, "distinct_glottocodes": 1,
        })
        self.assertEqual(result["features"]["10A"], {
            "observed": 2, "missing_in_study_cohort": 1, "missing_in_language_registry": 2,
            "code_counts": {"10A-1": 1, "10A-2": 1}, "explicit_absence": {"code": "10A-2", "count": 1},
        })

    def test_changed_observation_identity_can_preserve_all_counts(self):
        original = self.mini_wals(VALUE_ROWS)
        swapped = self.mini_wals(["v1,l1,10A,1,10A-1", "v2,l2,10A,2,10A-2", VALUE_ROWS[2]])
        self.assertEqual(original["features"], swapped["features"])
        self.assertEqual(original["study_cohort"], swapped["study_cohort"])
        self.assertNotEqual(original["observation_provenance_sha256"], swapped["observation_provenance_sha256"])
        with self.assertRaisesRegex(ValueError, r"expected\.observation_provenance_sha256"):
            verify.require_expected(swapped, original)

    def test_duplicate_observation_and_join_disagreement_after_repinning(self):
        with self.assertRaisesRegex(ValueError, "duplicate observation for l1/10A"):
            self.mini_wals([*VALUE_ROWS, "different-row-key,l1,10A,1,10A-1"])
        with self.assertRaisesRegex(ValueError, "code 1A-1 disagrees"):
            self.mini_wals(["v1,l1,10A,1,1A-1", *VALUE_ROWS[1:]])
        with self.assertRaisesRegex(ValueError, "unknown language foreign"):
            self.mini_wals(["v1,foreign,10A,2,10A-2", *VALUE_ROWS[1:]])

    def test_inventory_identity_and_unknown_marginality(self):
        repeated = phoible_row("1", "lang1234", "b", "NA")
        rows = [
            repeated, dict(repeated), phoible_row("1", "lang1234", "ɡ", "TRUE"),
            phoible_row("2", "lang1234", "ɡ"), phoible_row("3", "NA", "ɡ"),
        ]
        metadata, stats, sounds, vowels, consonants = verify.index_phoible(rows)
        self.assertEqual(stats["rows"], 5)
        self.assertEqual(stats["duplicate_identical_label_rows"], 1)
        self.assertEqual(stats["inventories"], 3)
        self.assertEqual(stats["coded_inventories"], 2)
        self.assertEqual(stats["distinct_glottocodes"], 1)
        self.assertEqual(stats["rows_without_glottocode"], 1)
        self.assertEqual(stats["rows_by_marginal_status_and_class"]["NA/consonant"], 2)
        self.assertEqual(sounds["1"], {"b"})
        self.assertEqual(consonants["1"], {"b", "ɡ"})
        pairs = verify.sound_controls(metadata, sounds, vowels, consonants)["exact_label_pairs"]
        self.assertEqual(pairs["b/ɡ"], {"first_present": [0, 1], "first_unlisted": [1, 1]})

    def test_conflicting_inventory_links_and_repeated_rows_are_rejected(self):
        row = phoible_row("1", "lang1234", "b")
        with self.assertRaisesRegex(ValueError, "inconsistent inventory code or source"):
            verify.index_phoible([row, phoible_row("1", "other123", "b")])
        with self.assertRaisesRegex(ValueError, "conflicting repeated label row"):
            verify.index_phoible([row, phoible_row("1", "lang1234", "b", "NA")])

    def test_missing_and_corrupt_pins_fail_without_a_report(self):
        missing = self.invoke(self.folder)
        self.assertEqual(missing.returncode, 1, missing)
        self.assertEqual(missing.stdout, "")
        self.assertIn("languages.csv", missing.stderr)
        (self.folder / "languages.csv").write_bytes(b"ID,Parent_ID,Glottocode\nbad,,\n")
        corrupt = self.invoke(self.folder)
        self.assertEqual(corrupt.returncode, 1, corrupt)
        self.assertEqual(corrupt.stdout, "")
        self.assertIn("languages.csv: SHA-256 mismatch", corrupt.stderr)

    def test_missing_and_corrupt_phoible_pins_fail_without_a_report(self):
        for name in ("languages.csv", "codes.csv", "values.csv"):
            shutil.copyfile(INPUTS / name, self.folder / name)
        missing = self.invoke(self.folder)
        self.assertEqual(missing.returncode, 1, missing)
        self.assertEqual(missing.stdout, "")
        self.assertIn("phoible.csv", missing.stderr)
        (self.folder / "phoible.csv").write_bytes(b"InventoryID,Phoneme\n1,b\n")
        corrupt = self.invoke(self.folder)
        self.assertEqual(corrupt.returncode, 1, corrupt)
        self.assertEqual(corrupt.stdout, "")
        self.assertIn("phoible.csv: SHA-256 mismatch", corrupt.stderr)

    def test_pinned_study_reports(self):
        result = self.invoke(INPUTS)
        self.assertEqual(result.returncode, 0, result)
        self.assertEqual(result.stderr, "")
        report = json.loads(result.stdout)
        wals = report["wals"]
        self.assertEqual(wals["input_rows"], {"languages": 3573, "codes": 1143, "values": 76475})
        self.assertEqual(wals["study_cohort"], {
            "language_ids": 628, "observations": 4120, "ids_without_glottocode": 7, "distinct_glottocodes": 618,
        })
        self.assertEqual(wals["features"]["10A"]["explicit_absence"], {"code": "10A-2", "count": 180})
        self.assertEqual(wals["features"]["10A"]["missing_in_language_registry"], 3329)
        self.assertEqual(wals["pairwise_joins"]["1A/2A"]["matched"], 560)
        self.assertEqual(wals["observation_provenance_sha256"],
                         "44030448ef6eed1a0da888abaf1152af8f30407b933ba574cc875d02fdd5f490")
        inventory = report["phoible"]["inventory"]
        self.assertEqual(inventory["rows"], 105467)
        self.assertEqual(inventory["duplicate_identical_label_rows"], 5)
        self.assertEqual(inventory["coded_inventories"], 3018)
        self.assertEqual(inventory["distinct_glottocodes"], 2184)
        self.assertEqual(inventory["inventories_without_glottocode"], ["2281", "2729"])
        self.assertEqual(inventory["inventory_provenance_sha256"],
                         "b79ff8d4ff9437d35ddb5544a969d116e3b7dcd8a1d35874dd9f0da93ae28606")
        diphthongs = report["phoible"]["diphthongs"]
        self.assertEqual(diphthongs["modes"]["base pairs"], {
            "positive": 321, "zero_matches": 2697, "positive_bands": [86, 133, 102],
            "positive_median": 4, "max": 31,
        })
        self.assertEqual(diphthongs["modes"]["include marginal"]["positive"], 323)
        self.assertEqual(diphthongs["glottocodes_with_positive_and_zero"], 76)


if __name__ == "__main__":
    unittest.main()
