"""Integrity, grouping and missingness controls for the released grammar studies."""

from copy import deepcopy
import csv
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import verify


MANIFEST = json.loads((verify.HERE / "sources-v1.json").read_text(encoding="utf-8"))
SCRATCH = verify.ROOT / ".build" / "C01GrammarSources"
FIELDS = ["ID", "Language_ID", "Parameter_ID", "Value", "Code_ID"]
REGISTRY = {
    "a": {"ID": "a", "Family": "family", "Family_level_ID": "", "Language_level_ID": "parent"},
    "b": {"ID": "b", "Family": "family", "Family_level_ID": "", "Language_level_ID": "parent"},
    "c": {"ID": "c", "Family": "other", "Family_level_ID": "different", "Language_level_ID": "c"},
}


def record(feature, language, value):
    return [f"{feature}-{language}", language, feature, value, "" if value == "?" else f"{feature}-{value}"]


class VerificationTests(unittest.TestCase):
    def setUp(self):
        SCRATCH.mkdir(parents=True, exist_ok=True)
        temporary = tempfile.TemporaryDirectory(dir=SCRATCH)
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)

    def invoke(self, root):
        flags = ["-O"] if sys.flags.optimize else []
        return subprocess.run(
            [sys.executable, "-B", *flags, verify.HERE / "verify.py", "--root", root],
            cwd=self.root, capture_output=True, text=True, check=False,
        )

    def selected(self, rows, features, source="grambank"):
        path = self.root / "values.csv"
        with path.open("w", encoding="utf-8", newline="") as stream:
            writer = csv.writer(stream, lineterminator="\n")
            writer.writerow(FIELDS)
            writer.writerows(rows)
        pin = {"path": "values.csv", "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
        return verify.selected_records(self.root, pin, source, REGISTRY, features)

    def test_equal_counts_and_family_groups_still_require_observation_identity(self):
        for source, feature, left, right in (("wals", "69A", "1", "2"), ("grambank", "GB044", "0", "1")):
            with self.subTest(source=source):
                original, before = self.selected([record(feature, "a", left), record(feature, "b", right)],
                                                 [feature], source)
                changed, after = self.selected([record(feature, "a", right), record(feature, "b", left)],
                                               [feature], source)
                self.assertEqual(verify.feature_summary(original, REGISTRY), verify.feature_summary(changed, REGISTRY))
                self.assertNotEqual(before, after)
                with self.assertRaisesRegex(ValueError, r"expected\.selection_sha256"):
                    verify.require_expected({"selection_sha256": after}, {"selection_sha256": before})

    def test_duplicate_selected_pair_and_invalid_uncertainty_are_rejected_after_repinning(self):
        row = record("GB044", "a", "0")
        with self.assertRaisesRegex(ValueError, "duplicate selected observation at a/GB044"):
            self.selected([row, ["other-key", *row[1:]]], ["GB044"])
        uncertain = record("GB044", "a", "?")
        uncertain[-1] = "GB044-0"
        with self.assertRaisesRegex(ValueError, "invalid value or code at a/GB044"):
            self.selected([uncertain], ["GB044"])
        with self.assertRaisesRegex(ValueError, "unknown language ID"):
            self.selected([record("GB044", "foreign", "0")], ["GB044"])

    def test_family_fallback_uses_language_level_id_and_source_namespace(self):
        traces = {}
        for source in verify.SOURCES:
            trace = verify.StudyTrace(self.root, {}, {source: REGISTRY}, {})
            trace.source = source
            trace.record_holdout("fixture", {"a": ("1", "2"), "b": ("2", "1")})
            traces[source] = trace.holdouts[0]
        self.assertEqual(traces["grambank"]["families"], 1)
        self.assertEqual(traces["grambank"]["fallback_languages"], 2)
        self.assertEqual(traces["wals"]["families"], 1)
        self.assertEqual(traces["wals"]["fallback_languages"], 0)
        self.assertNotEqual(traces["grambank"]["sample_sha256"], traces["wals"]["sample_sha256"])
        self.assertEqual(verify.family_assignment("grambank", REGISTRY["a"]), ("Language_level_ID", "parent"))

    def test_explicit_absence_uncertainty_and_no_join_row_are_distinct(self):
        table, _ = self.selected([
            record("GB044", "a", "0"), record("GB044", "b", "?"), record("GB044", "c", "1"),
            record("GB318", "a", "1"), record("GB318", "b", "0"),
        ], ["GB044", "GB318"])
        trace = verify.StudyTrace(self.root, {}, {}, {})
        trace.source = "grambank"
        trace.record_join(("GB044", "GB318"), {
            key: (table["GB044"][key], table["GB318"][key])
            for key in table["GB044"].keys() & table["GB318"].keys()
        })
        features = verify.feature_summary(table, REGISTRY)
        self.assertEqual(features["GB044"]["explicit_absence"], 1)
        self.assertEqual(features["GB044"]["uncertain"], 1)
        self.assertEqual(features["GB318"]["missing_from_registry"], 1)
        matched = trace.joins["grambank"]["GB044 GB318"]
        self.assertEqual((matched["observed"], matched["known"], matched["uncertain"]), (2, 1, 1))
        self.assertEqual(matched["known_code_profiles"], {"0/1": 1})

    def test_missing_and_corrupt_pins_fail_without_a_report(self):
        pin = MANIFEST["inputs"]["wals"]["languages"]
        missing = self.invoke(self.root)
        self.assertEqual(missing.returncode, 1, missing)
        self.assertEqual(missing.stdout, "")
        self.assertIn("pinned-languages.csv", missing.stderr)
        path = self.root / pin["path"]
        path.parent.mkdir(parents=True)
        path.write_text("ID,Family\nfixture,example\n", encoding="utf-8")
        corrupt = self.invoke(self.root)
        self.assertEqual(corrupt.returncode, 1, corrupt)
        self.assertEqual(corrupt.stdout, "")
        self.assertIn("pinned-languages.csv: SHA-256 mismatch", corrupt.stderr)

    def test_pinned_study_scope_and_matched_holdout_groups(self):
        result = self.invoke(verify.ROOT)
        self.assertEqual(result.returncode, 0, result)
        self.assertEqual(result.stderr, "")
        report = json.loads(result.stdout)
        wals = report["selected_union"]["wals"]
        gb = report["selected_union"]["grambank"]
        self.assertEqual((wals["selected_features"], wals["observations"], wals["selected_languages"]), (56, 29499, 1972))
        self.assertEqual((gb["selected_features"], gb["observations"], gb["selected_languages"]), (44, 101519, 2465))
        self.assertEqual((gb["explicit_absence"], gb["uncertain"], gb["missing_registry_cells"]), (51781, 16451, 7029))
        self.assertEqual(gb["fallback_languages"], 101)
        morph = report["studies"]["morphology"]["holdouts"][0]
        self.assertEqual((morph["eligible_rows"], morph["families"]), (457, 105))
        contrasts = {row["comparison"]: row for row in report["studies"]["syntax"]["holdouts"]}
        for local, target, total in (("85A", "86A", 797), ("87A", "88A", 865), ("87A", "89A", 882)):
            first = contrasts[f"Matched 83A {target}"]
            second = contrasts[f"Matched {local} {target}"]
            self.assertEqual((first["eligible_rows"], second["eligible_rows"]), (total, total))
            self.assertEqual(first["eligible_groups_sha256"], second["eligible_groups_sha256"])
            self.assertNotEqual(first["sample_sha256"], second["sample_sha256"])

    def test_released_selector_pin_is_checked_before_running(self):
        manifest = deepcopy(MANIFEST)
        manifest["study_scripts"]["syntax"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "syntax-research.py: released research script SHA-256 mismatch"):
            verify.run_study(self.root, {}, {}, "syntax", manifest["study_scripts"]["syntax"])


if __name__ == "__main__":
    unittest.main()
