"""Check the PHOIBLE documentation frames, scopes and fail-closed replay."""

from copy import deepcopy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import pronunciation_evidence as evidence


TABLE = json.loads((evidence.HERE / "pronunciation-v1.json").read_bytes())


class PronunciationEvidenceTests(unittest.TestCase):
    def temporary_directory(self):
        scratch = evidence.ROOT / ".build/C02PronunciationEvidence"
        scratch.mkdir(parents=True, exist_ok=True)
        return tempfile.TemporaryDirectory(dir=scratch)

    def invoke(self, *args):
        command = [sys.executable, "-B"]
        if sys.flags.optimize:
            command.append("-O")
        command.extend([evidence.__file__, *args])
        return subprocess.run(command, capture_output=True, text=True, check=False)

    def test_literal_row_classification_separates_placeholders_and_repetition(self):
        for field, inventory_label, expected in (
            ("   ", "a", ("empty_field", 0, False)),
            ("NA  NA", "a", ("na_only", 0, False)),
            ("a a\tNA", "a", ("inventory_label_only", 1, True)),
            ("ã", "a", ("one_other_label", 1, False)),
            ("ã", "ã", ("one_other_label", 1, False)),
            ("a ɛ a NA", "a", ("multiple", 2, True)),
            ("ɛ a", "a", ("multiple", 2, False)),
        ):
            with self.subTest(field=field, inventory_label=inventory_label):
                self.assertEqual(evidence.row_evidence(field, inventory_label), expected)

    def test_published_source_counts_and_independent_row_inventory_denominators(self):
        sample = TABLE["sample"]
        sources = TABLE["by_source"]
        self.assertEqual(sample["source_rows"], 105467)
        self.assertEqual(sample["eligible_rows"], 101918)
        self.assertEqual(sample["excluded_rows"],
                         {"missing_glottocode": 64, "explicitly_marginal": 1341, "outside_consonants_and_vowels": 2144})
        self.assertEqual(sample["eligible_rows_unknown_marginality"], 20627)
        self.assertEqual(sample["rows_with_repeated_usable_label_tokens"], 726)
        self.assertEqual(sample["allophone_row_kinds"], {
            "empty_field": 0, "na_only": 52954, "inventory_label_only": 40357, "one_other_label": 0, "multiple": 8607,
        })
        self.assertEqual(sample["inventory_coverage_kinds"], {
            "no_usable_label": 1686, "inventory_label_only": 413, "one_other_label_and_no_multiple_row": 0,
            "multi_label_row": 919,
        })
        self.assertEqual({source: (row["inventories"], row["any_label"], row["multi_label_row"])
                          for source, row in sources.items()}, {
            "aa": (203, 203, 58), "ea": (389, 0, 0), "er": (391, 0, 0), "gm": (460, 460, 272),
            "ph": (389, 389, 315), "ra": (100, 0, 0), "saphon": (355, 0, 0), "spa": (197, 197, 193),
            "upsid": (451, 0, 0), "uz": (83, 83, 81),
        })
        for row in sources.values():
            self.assertEqual(sum(row["allophone_row_kinds"].values()), row["eligible_rows"])
            self.assertEqual(sum(row["inventory_coverage_kinds"].values()), row["inventories"])
        self.assertEqual(sum(row["eligible_rows"] for row in sources.values()), sample["eligible_rows"])

    def test_repeated_codes_compare_reporting_without_combining_records(self):
        repeated = TABLE["repeated_code_coverage"]
        self.assertEqual((repeated["distinct_glottocodes"], repeated["repeated_glottocode_denominator"]), (2184, 531))
        self.assertEqual({kind: row["glottocodes"] for kind, row in repeated["groups"].items()},
                         {"all_records_with_labels": 62, "no_records_with_labels": 153, "mixed": 316})
        self.assertEqual(sum(row["inventories_with_labels"] + row["inventories_without_labels"]
                             for row in repeated["groups"].values()), repeated["inventories_in_repeated_codes"])

        # Records that list one label each contribute no multi-label row.
        rows = [
            {"InventoryID": inventory, "Glottocode": code, "Source": source, "SegmentClass": segment,
             "Marginal": marginal, "Phoneme": "a", "Allophones": field}
            for inventory, code, source, segment, marginal, field in (
                ("one", "mixed", "x", "vowel", "NA", "a a NA"),
                ("one", "mixed", "x", "vowel", "FALSE", "ã"),
                ("two", "mixed", "y", "vowel", "FALSE", "NA"),
                ("two", "mixed", "y", "vowel", "TRUE", "a ɛ"),
                ("three", "complete", "x", "vowel", "FALSE", "ã"),
                ("four", "complete", "y", "vowel", "FALSE", "a"),
                ("five", "single", "y", "vowel", "FALSE", "a ɛ"),
                ("excluded", "single", "x", "tone", "FALSE", ""),
                ("uncoded", "NA", "x", "vowel", "FALSE", "a"),
            )
        ]
        sources, codes = evidence.coverage_details(rows)
        self.assertEqual(codes["repeated_glottocode_denominator"], 2)
        self.assertEqual(codes["groups"]["mixed"],
                         {"glottocodes": 1, "inventories_with_labels": 1, "inventories_without_labels": 1})
        self.assertEqual(codes["groups"]["all_records_with_labels"]["inventories_with_labels"], 2)
        self.assertEqual(sources["x"]["multi_label_row"], 0)
        self.assertEqual(sources["x"]["inventory_coverage_kinds"]["one_other_label_and_no_multiple_row"], 2)
        self.assertEqual(sources["x"]["rows_with_repeated_usable_label_tokens"], 1)
        self.assertEqual(sources["x"]["eligible_rows_unknown_marginality"], 1)
        self.assertEqual(sources["y"]["multi_label_row"], 1)
        self.assertEqual(sources["y"]["inventories_no_usable_label"], 1)

    def test_source_query_distinguishes_reported_zero_from_unsupported_code(self):
        supported = evidence.query_source(TABLE, "ea")
        self.assertEqual((supported["status"], supported["inventories"], supported["any_label"]),
                         ("available", 389, 0))
        self.assertEqual(supported["allophone_row_kinds"]["multiple"], 0)
        other = evidence.query_source(TABLE, "aa")
        self.assertEqual(other["inventory_coverage_kinds"]["inventory_label_only"], 145)
        self.assertEqual(other["multi_label_row"], 58)
        self.assertEqual(evidence.query_source(TABLE, "EA"), {
            "source_code": "EA", "status": "unavailable", "reason": "source_not_in_pinned_sample",
        })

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
        for source, delta in (("aa", 1), ("gm", -1)):
            rows = changed["by_source"][source]["allophone_row_kinds"]
            rows["inventory_label_only"] += delta
            rows["multiple"] -= delta
        with patch.object(evidence, "build_report", return_value=changed):
            with self.assertRaisesRegex(ValueError, "pronunciation-v1.json: differs"):
                evidence.verify(evidence.ROOT)

    def test_cli_fails_closed_for_invalid_queries_missing_or_corrupted_inputs(self):
        for args in (("--source",), ("--source", "ea", "--repeated-codes"),
                     ("--source", "ea", "--source", "aa")):
            with self.subTest(args=args):
                result = self.invoke(*args)
                self.assertEqual(result.returncode, 2)
                self.assertEqual(result.stdout, "")
        with self.temporary_directory() as folder:
            for corrupt in (False, True):
                if corrupt:
                    (Path(folder) / "phoible.csv").write_bytes(b"InventoryID,Glottocode\n1,x\n")
                with self.subTest(corrupt=corrupt):
                    result = self.invoke(folder)
                    self.assertEqual(result.returncode, 1)
                    self.assertEqual(result.stdout, "")
                    self.assertIn("phoible.csv", result.stderr)
                    if corrupt:
                        self.assertIn("SHA-256 mismatch", result.stderr)


if __name__ == "__main__":
    unittest.main()
