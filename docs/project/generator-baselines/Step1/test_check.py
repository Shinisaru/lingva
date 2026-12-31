"""CLI controls for the Step 1 Compact seed comparator."""

import json
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile
import unittest


HERE = Path(__file__).resolve().parent
SCRATCH = HERE.parents[3] / ".build" / "G05Calibration"
ORACLE = HERE.parents[1] / "generator-calibration.py"
SHA256 = "4ab10bb52d26c62f2715182b68817fc959d0f6a76bbc45dcc053f2ce29ada4e7"
CELLS = (
    (2, 0, 9113, 9216), (2, 1, 6286, 6144), (2, 2, 1006, 1024),
    (3, 0, 13801, 13824), (3, 1, 13849, 13824), (3, 2, 4619, 4608), (3, 3, 495, 512),
    (4, 0, 5262, 5184), (4, 1, 6907, 6912), (4, 2, 3385, 3456), (4, 3, 752, 768), (4, 4, 61, 64),
)


class CheckTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        SCRATCH.mkdir(parents=True, exist_ok=True)
        directory = tempfile.TemporaryDirectory(dir=SCRATCH)
        cls.addClassCleanup(directory.cleanup)
        cls.work = Path(directory.name)
        cls.path = cls.work / "replay.tsv"
        trial = runpy.run_path(str(ORACLE))["trial"]
        cls.rows = [f"{i}\t{trial(i, source=1, variant=0, breadth=0)}\n".encode("ascii") for i in range(65536)]

    def invoke(self, *args):
        mode = ["-O"] if sys.flags.optimize else []
        return subprocess.run(
            [sys.executable, "-B", *mode, HERE / "check.py", *args],
            cwd=self.work,
            capture_output=True,
            text=True,
            check=False,
        )

    def require_rejection(self, rows, message):
        self.path.write_bytes(b"".join(rows))
        result = self.invoke(self.path)
        self.assertEqual(result.returncode, 1, result)
        self.assertEqual(result.stdout, "")
        self.assertEqual(result.stderr, f"check.py: {message}\n")

    def test_count_changes_identify_end_of_row(self):
        self.require_rejection(
            [b"0\tFFIF\n", *self.rows[1:]], "seed 0, slot 4: expected end of row, found F"
        )
        self.require_rejection(
            [b"0\tFF\n", *self.rows[1:]], "seed 0, slot 3: expected I, found end of row"
        )

    def test_duplicate_skipped_and_out_of_order_seed(self):
        cases = [
            ([self.rows[0], *self.rows], "line 2: duplicate seed 0, expected seed 1"),
            (self.rows[1:], "line 1: missing seed 0, found seed 1"),
            ([self.rows[0], self.rows[2], self.rows[1], *self.rows[3:]], "line 2: missing seed 1, found seed 2"),
        ]
        for rows, message in cases:
            with self.subTest(message=message):
                self.require_rejection(rows, message)

    def test_io_and_invocation_errors(self):
        result = self.invoke(self.work / "absent.tsv")
        self.assertEqual(result.returncode, 1, result)
        self.assertEqual(result.stdout, "")
        self.assertIn("absent.tsv", result.stderr)
        for arguments in ([], ["one.tsv", "two.tsv"]):
            with self.subTest(arguments=arguments):
                result = self.invoke(*arguments)
                self.assertEqual(result.returncode, 2, result)
                self.assertEqual(result.stdout, "")
                self.assertIn("usage:", result.stderr)

    def test_malformed_rows_and_final_newline(self):
        for row in (
            b"seed\tkinds\n", b"\n", b"00\tFFI\n", b"+0\tFFI\n", b"0 FFI\n", b"0\t\tFFI\n",
            b"0\tffi\n", b"0\tFFX\n", b"0\tFF\xff\n", b"0\tFFI \n", b"0\tFFI\r\n",
            b"0\tF\n", b"0\tFFFFF\n", b"0\t" + b"F" * 10000 + b"\n",
        ):
            with self.subTest(row=row[:20]):
                self.require_rejection(
                    [row, *self.rows[1:]],
                    "line 1, expected seed 0: malformed row (use canonical decimal seed, TAB, two to four F/I kinds, and LF)",
                )
        self.require_rejection(
            [*self.rows[:-1], self.rows[-1][:-1]],
            "line 65536, expected seed 65535: malformed row (use canonical decimal seed, TAB, two to four F/I kinds, and LF)",
        )

    def test_reference_cells_and_digest(self):
        self.path.write_bytes(b"".join(self.rows))
        result = self.invoke(self.path)
        self.assertEqual(result.returncode, 0, result)
        self.assertEqual(result.stderr, "")
        report = json.loads(result.stdout)
        self.assertEqual(report["samples"], 65536)
        self.assertEqual(report["sha256"], SHA256)
        self.assertEqual(
            tuple((cell["total"], cell["isolates"], cell["observed"], cell["expected"]) for cell in report["cells"]),
            CELLS,
        )
        self.assertEqual(report["max_absolute_standard_errors"], 1.902999749)

    def test_short_and_extra_replay(self):
        self.require_rejection(self.rows[:-1], "line 65536: missing seed 65535")
        self.require_rejection([*self.rows, b"65536\tFFI\n"], "line 65537: extra row after seed 65535")
        self.require_rejection([*self.rows, self.rows[-1]], "line 65537: extra row after seed 65535")

    def test_within_row_permutation_identifies_first_difference(self):
        changed = b"0\tFIF\n"
        self.assertCountEqual(changed.split(b"\t")[1], self.rows[0].split(b"\t")[1])
        self.require_rejection(
            [changed, b"1\tFFII\n", *self.rows[2:]], "seed 0, slot 2: expected F, found I"
        )
        self.require_rejection(
            [self.rows[0], b"1\tIFFI\n", *self.rows[2:]], "seed 1, slot 2: expected I, found F"
        )


if __name__ == "__main__":
    unittest.main()
