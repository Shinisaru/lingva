"""Integrity controls for the frozen reference source baseline."""

from copy import deepcopy
import csv
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

import verify


MANIFEST = json.loads((verify.HERE / "sources-v1.json").read_text(encoding="utf-8"))
SCRATCH = verify.ROOT / ".build" / "C01Reference"
IDS_HASH = "15abe06ffcf1bdb422f74ce65115a53aa03aa53428ea2f08c8b0e88ef383f164"
PROVENANCE_HASH = "d7c373b220279ea95f79f8492d66388eb922b8854119b05a8fd4a952f5f5bcf1"


def read_rows(root, manifest, name):
    pin = manifest["sources"][name]
    with (root / pin["path"]).open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream, delimiter=pin["delimiter"]))


def write_test_rows(root, manifest, name, rows):
    """Update a test-only byte pin to independently exercise the semantic checks."""
    pin = manifest["sources"][name]
    path = root / pin["path"]
    with path.open("w", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=rows[0], delimiter=pin["delimiter"], lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    pin["sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()


class ReferenceTests(unittest.TestCase):
    def setUp(self):
        SCRATCH.mkdir(parents=True, exist_ok=True)
        temporary = tempfile.TemporaryDirectory(dir=SCRATCH)
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.manifest = deepcopy(MANIFEST)
        for pin in [*MANIFEST["sources"].values(), MANIFEST["attribution_index"]]:
            destination = self.root / pin["path"]
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(verify.ROOT / pin["path"], destination)

    def invoke(self, root):
        mode = ["-O"] if sys.flags.optimize else []
        return subprocess.run(
            [sys.executable, "-B", *mode, verify.HERE / "verify.py", "--root", root],
            cwd=self.root, capture_output=True, text=True, check=False,
        )

    def test_corrected_byte_pin_cannot_hide_equal_count_id_change(self):
        data = {name: read_rows(self.root, self.manifest, name) for name in verify.MEMBERS}
        ids = {row["Concepticon_ID"] for row in data["ids"]}
        ids.update(row["concepticon_id"] for row in data["lingva"])
        only_lj = next(row for row in data["lj"] if row["CONCEPTICON_ID"] not in ids)
        ids.update(row["CONCEPTICON_ID"] for row in data["lj"])
        registry = read_rows(self.root, self.manifest, "concepticon")
        unused = next(row for row in registry if row["ID"] not in ids and not row["REPLACEMENT_ID"])
        only_lj["CONCEPTICON_ID"] = unused["ID"]
        only_lj["CONCEPTICON_GLOSS"] = unused["GLOSS"]
        write_test_rows(self.root, self.manifest, "lj", data["lj"])
        actual = verify.inspect(self.root, self.manifest)["comparison_ids"]
        expected = self.manifest["expected"]["comparison_ids"]
        self.assertEqual(actual["count"], expected["count"])
        self.assertEqual(actual["membership_profiles"], expected["membership_profiles"])
        self.assertNotEqual(actual["sha256"], expected["sha256"])
        with self.assertRaisesRegex(ValueError, r"expected\.comparison_ids\.sha256"):
            verify.verify(self.root, self.manifest)

    def test_duplicate_key_row_and_duplicate_join_are_detected(self):
        key_rows = read_rows(self.root, self.manifest, "key")
        duplicate = [*key_rows, key_rows[0]]
        write_test_rows(self.root, self.manifest, "key", duplicate)
        with self.assertRaisesRegex(ValueError, "duplicate row key"):
            verify.verify(self.root, self.manifest)

        key_rows[1]["IDS_ID"] = key_rows[0]["IDS_ID"]
        write_test_rows(self.root, self.manifest, "key", key_rows)
        with self.assertRaisesRegex(ValueError, "duplicate IDS_ID"):
            verify.verify(self.root, self.manifest)

    def test_editorial_content_changes_provenance_without_changing_membership(self):
        starter = read_rows(self.root, self.manifest, "lingva")
        starter[0]["everyday_use"] += " Edited."
        write_test_rows(self.root, self.manifest, "lingva", starter)
        actual = verify.inspect(self.root, self.manifest)
        self.assertEqual(actual["comparison_ids"], self.manifest["expected"]["comparison_ids"])
        with self.assertRaisesRegex(ValueError, r"expected\.provenance\.sha256"):
            verify.verify(self.root, self.manifest)

    def test_missing_mapping_and_absent_crosswalk_are_detected(self):
        key_rows = read_rows(self.root, self.manifest, "key")
        original = key_rows[0]["CONCEPTICON_ID"]
        key_rows[0]["CONCEPTICON_ID"] = ""
        write_test_rows(self.root, self.manifest, "key", key_rows)
        with self.assertRaisesRegex(ValueError, "missing or invalid comparison ID"):
            verify.verify(self.root, self.manifest)

        key_rows[0]["CONCEPTICON_ID"] = original
        write_test_rows(self.root, self.manifest, "key", key_rows[1:])
        with self.assertRaisesRegex(ValueError, "IDS/Key join gaps"):
            verify.verify(self.root, self.manifest)

    def test_missing_or_corrupt_pinned_input_fails_without_a_report(self):
        path = self.root / MANIFEST["sources"]["ids"]["path"]
        original = path.read_bytes()
        path.unlink()
        absent = self.invoke(self.root)
        self.assertEqual(absent.returncode, 1, absent)
        self.assertEqual(absent.stdout, "")
        self.assertIn("ids.csv", absent.stderr)

        path.write_bytes(original + b"\n")
        corrupt = self.invoke(self.root)
        self.assertEqual(corrupt.returncode, 1, corrupt)
        self.assertEqual(corrupt.stdout, "")
        self.assertIn("ids.csv: SHA-256 mismatch", corrupt.stderr)

    def test_reference_preserves_mapping_multiplicity_and_editorial_rows(self):
        result = self.invoke(self.root)
        self.assertEqual(result.returncode, 0, result)
        self.assertEqual(result.stderr, "")
        report = json.loads(result.stdout)
        self.assertEqual(report["comparison_ids"]["count"], 1317)
        self.assertEqual(report["comparison_ids"]["sha256"], IDS_HASH)
        self.assertEqual(report["comparison_ids"]["repeated_exact_label_groups"], 50)
        self.assertEqual(report["comparison_ids"]["repeated_exact_label_groups_with_distinct_ids"], 0)
        self.assertEqual(report["ids_key_crosswalk"], {"matched_rows": 1310, "without_ids": 0, "without_key": 0})
        self.assertEqual(report["lingva_source_rows"], {"ids": 57, "lj": 34})
        self.assertEqual(report["registry"], {"active_ids": 4100, "retired_ids": 66, "omitted_replacement_fields": 56})
        self.assertEqual(report["provenance"], {"rows": 6977, "sha256": PROVENANCE_HASH})
        self.assertEqual(report["sources"]["ids"]["repeated_comparison_ids"], {
            "906": ["1-420", "8-600"], "1833": ["5-440", "5-450"]
        })
        self.assertEqual(report["sources"]["key"]["repeated_comparison_ids"], {
            "906": ["Key-2016-1310-357", "Key-2016-1310-930"],
            "1833": ["Key-2016-1310-537", "Key-2016-1310-538"]
        })

    def test_row_order_keeps_normalized_digests(self):
        key_rows = read_rows(self.root, self.manifest, "key")
        write_test_rows(self.root, self.manifest, "key", list(reversed(key_rows)))
        self.assertEqual(verify.verify(self.root, self.manifest), self.manifest["expected"])

    def test_join_disagreement_checks_target_even_when_both_ids_exist(self):
        key_rows = read_rows(self.root, self.manifest, "key")
        key_rows[0]["CONCEPTICON_ID"] = key_rows[1]["CONCEPTICON_ID"]
        key_rows[0]["CONCEPTICON_GLOSS"] = key_rows[1]["CONCEPTICON_GLOSS"]
        write_test_rows(self.root, self.manifest, "key", key_rows)
        with self.assertRaisesRegex(ValueError, "IDS/Key mapping disagreement"):
            verify.verify(self.root, self.manifest)


if __name__ == "__main__":
    unittest.main()
