"""Independent subset enumeration and entry-point checks for the Step 4 trial."""

from copy import deepcopy
from fractions import Fraction
from itertools import combinations
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import step4_reference as reference


def subsets(edges):
    for size in range(len(edges) + 1):
        for selected in combinations(edges, size):
            yield frozenset(selected)


def subset_oracle(neighbors, distant_pool, distant_rate):
    """Assign mass to every subset directly, including impossible subsets."""
    distribution = {}
    for graph in subsets([*neighbors, *distant_pool]):
        selected = len(graph.intersection(distant_pool))
        if selected > 1:
            continue
        mass = distant_rate / len(distant_pool) if selected else 1 - distant_rate
        for edge, rate in neighbors.items():
            mass *= rate if edge in graph else 1 - rate
        if mass:
            distribution[graph] = mass
    return distribution


class ContactTrialTests(unittest.TestCase):
    def invoke(self, *args):
        command = [sys.executable, "-B"]
        if sys.flags.optimize:
            command.append("-O")
        command.extend([reference.__file__, *args])
        return subprocess.run(command, capture_output=True, text=True, check=False)

    def test_exact_mass_of_each_subset_in_a_small_frame(self):
        communities, pairs = reference.frame_parts({
            "communities": [["A", "X", "large"], ["B", "X", "large"], ["C", "Y", "small"],
                            ["D", "Y", "small"]],
            "pairs": [["A", "B", "ordinary", True], ["B", "A", "ordinary", True],
                      ["C", "D", "separated", True], ["D", "C", "separated", True],
                      ["C", "A", "distant", True], ["D", "A", "distant", True],
                      ["D", "B", "distant", False]],
        })

        controls = [
            ("baseline", Fraction(1, 2), Fraction(1, 4), Fraction(1, 8), 48),
            ("population", Fraction(5, 8), Fraction(1, 8), Fraction(1, 8), 48),
            ("half", Fraction(1, 4), Fraction(1, 8), Fraction(1, 16), 48),
            ("double", Fraction(1), Fraction(1, 2), Fraction(1, 4), 12),
        ]
        for experiment, ordinary, separated, distant, expected_count in controls:
            with self.subTest(experiment=experiment):
                expected = subset_oracle(
                    {("A", "B"): ordinary, ("B", "A"): ordinary,
                     ("C", "D"): separated, ("D", "C"): separated},
                    {("C", "A"), ("D", "A")}, distant,
                )
                actual = reference.exact_distribution(communities, pairs, experiment)
                self.assertEqual(len(actual), expected_count)
                self.assertEqual(actual, expected)
                self.assertEqual(sum(actual.values()), 1)
                self.assertTrue(all(isinstance(mass, Fraction) for mass in actual.values()))

    def test_demo_metrics_and_separate_sensitivities(self):
        communities, pairs = reference.frame_parts(reference.DEMO)
        summaries = {}
        for experiment in reference.EXPERIMENTS:
            distribution = reference.exact_distribution(communities, pairs, experiment)
            self.assertEqual(sum(distribution.values()), 1)
            summaries[experiment] = reference.summarize(communities, pairs, distribution)
            for graph in distribution:
                self.assertFalse({("A", "D"), ("B", "D")}.issubset(graph))
                self.assertTrue(graph.isdisjoint({("C", "A"), ("D", "B")}))
        baseline = summaries["baseline"]
        self.assertEqual(baseline["incoming_counts"]["D"], {"0": "21/32", "1": "5/16", "2": "1/32"})
        self.assertEqual(baseline["incoming_counts"]["E"], {"0": "1"})
        self.assertEqual(baseline["isolation"]["E"], "1")
        self.assertEqual(baseline["isolation"]["A"], "105/512")
        self.assertEqual(baseline["mutual_tie_counts"]["4"], "1/131072")
        self.assertEqual(baseline["cross_family_edge_counts"]["0"], "3969/16384")
        probabilities = {
            name: {(row[0], row[1]): row[2] for row in summary["edge_probabilities"]}
            for name, summary in summaries.items()
        }
        edges = [("A", "B"), ("B", "A"), ("B", "C"), ("C", "D"), ("D", "C"),
                 ("A", "D"), ("B", "D"), ("D", "A"), ("C", "A"), ("D", "B")]
        expected = {
            "baseline": ["1/2", "1/2", "1/4", "1/4", "1/4", "1/16", "1/16", "1/8", "0", "0"],
            "population": ["5/8", "5/8", "1/4", "1/8", "1/8", "1/16", "1/16", "1/8", "0", "0"],
            "half": ["1/4", "1/4", "1/8", "1/8", "1/8", "1/32", "1/32", "1/16", "0", "0"],
            "double": ["1", "1", "1/2", "1/2", "1/2", "1/8", "1/8", "1/4", "0", "0"],
        }
        self.assertEqual({name: [masses[edge] for edge in edges] for name, masses in probabilities.items()},
                         expected)
        self.assertNotIn("0", summaries["double"]["mutual_tie_counts"])

    def test_incoming_zero_differs_from_isolation_and_no_reverse_is_inferred(self):
        communities, pairs = reference.frame_parts({
            "communities": [["A", "X", "medium"], ["B", "Y", "medium"]],
            "pairs": [["B", "A", "ordinary", True]],
        })
        distribution = reference.exact_distribution(communities, pairs, "baseline")
        report = reference.summarize(communities, pairs, distribution)
        self.assertEqual(report["incoming_counts"]["B"], {"0": "1"})
        self.assertEqual(report["isolation"], {"A": "1/2", "B": "1/2"})
        self.assertEqual(report["mutual_tie_counts"], {"0": "1"})
        self.assertEqual(report["cross_family_edge_counts"], {"0": "1/2", "1": "1/2"})

    def test_empty_and_timing_blocked_frames_have_one_certain_empty_graph(self):
        frame = {"communities": [["A", "X", "small"], ["B", "Y", "small"]], "pairs": []}
        for pairs in ([], [["A", "B", "distant", False], ["B", "A", "ordinary", False]]):
            communities, parsed = reference.frame_parts(dict(frame, pairs=pairs))
            for experiment in reference.EXPERIMENTS:
                with self.subTest(pairs=pairs, experiment=experiment):
                    distribution = reference.exact_distribution(communities, parsed, experiment)
                    self.assertEqual(distribution, {frozenset(): Fraction(1)})
                    self.assertEqual(reference.summarize(communities, parsed, distribution)["isolation"],
                                     {"A": "1", "B": "1"})

    def test_rejects_invalid_frames(self):
        for row, diagnostic in (
            (["A", "A", "ordinary", True], "self-pair"),
            (["A", "Z", "ordinary", True], "unknown community"),
            (["A", "B", "distant", True], "duplicate directed pair"),
            (["A", "E", "other", True], "unknown pair kind"),
            (["A", "E", "distant", 1], "timing boolean"),
        ):
            with self.subTest(row=row):
                frame = deepcopy(reference.DEMO)
                frame["pairs"].append(row)
                with self.assertRaisesRegex(ValueError, diagnostic):
                    reference.frame_parts(frame)

        for row, diagnostic in (
            (["A", "F1", "large"], "duplicate community"),
            (["Z", "F1", "other"], "unknown population"),
            (["Z", "", "medium"], "id, family, population"),
        ):
            with self.subTest(row=row):
                frame = deepcopy(reference.DEMO)
                frame["communities"].append(row)
                with self.assertRaisesRegex(ValueError, diagnostic):
                    reference.frame_parts(frame)

    def test_work_bound_counts_nonzero_outcomes(self):
        ids = "ABCDEF"
        communities, pairs = reference.frame_parts({
            "communities": [[identifier, "X", "medium"] for identifier in ids],
            "pairs": [[donor, recipient, "ordinary", True]
                      for donor in ids for recipient in ids if donor != recipient],
        })
        with self.assertRaisesRegex(ValueError, "exceeds 65,536 possible graphs"):
            reference.exact_distribution(communities, pairs, "baseline")
        self.assertEqual(reference.exact_distribution(communities, pairs, "double"),
                         {frozenset(pairs): Fraction(1)})

    def temporary_directory(self):
        scratch = Path(reference.__file__).resolve().parents[4] / ".build/C01ContactTrial"
        scratch.mkdir(parents=True, exist_ok=True)
        return tempfile.TemporaryDirectory(dir=scratch)

    def test_cli_comparison_and_failure_before_success_output(self):
        with self.temporary_directory() as directory:
            frame = Path(directory) / "frame.json"
            sample = Path(directory) / "sample.jsonl"
            sample.write_text('[]\n[["A","D"]]\n[["B","D"]]\n', encoding="utf-8")
            default_report = self.invoke("--observations", str(sample))
            self.assertEqual(default_report.returncode, 0, default_report.stderr)
            frame.write_text(json.dumps({
                "communities": list(reversed(reference.DEMO["communities"])),
                "pairs": list(reversed(reference.DEMO["pairs"])),
            }), encoding="utf-8")
            result = self.invoke("--frame", str(frame), "--experiment", "baseline",
                                 "--observations", str(sample))
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stderr, "")
            self.assertEqual(result.stdout, default_report.stdout)
            experiment = json.loads(result.stdout)["experiments"]["baseline"]
            self.assertEqual(experiment["sample_size"], 3)
            self.assertEqual(experiment["observed"]["incoming_counts"]["D"], {"0": "1/3", "1": "2/3"})
            self.assertEqual(experiment["expected"]["incoming_counts"]["D"],
                             {"0": "21/32", "1": "5/16", "2": "1/32"})

            for data, diagnostic in (
                ('[]\n[["A","D"],["B","D"]]\n', "line 2: graph has zero probability"),
                ('[["C","A"]]\n', "line 1: graph has zero probability"),
                ('[["E","A"]]\n', "line 1: graph has zero probability"),
                ('[["A","D"],["A","D"]]\n', "line 1: duplicate edge"),
                ('[]\n{}\n', "line 2: expected an array"),
                ('[]\n[\n', "line 2:"),
                ("", "observations file is empty"),
            ):
                with self.subTest(data=data):
                    sample.write_text(data, encoding="utf-8")
                    result = self.invoke("--frame", str(frame), "--observations", str(sample))
                    self.assertEqual(result.returncode, 1)
                    self.assertEqual(result.stdout, "")
                    self.assertIn(diagnostic, result.stderr)

            frame.write_text('{"communities":[],"communities":[],"pairs":[]}', encoding="utf-8")
            result = self.invoke("--frame", str(frame))
            self.assertEqual(result.returncode, 1)
            self.assertEqual(result.stdout, "")
            self.assertIn("duplicate JSON member", result.stderr)

            frame.write_bytes(b'{"communities":' + b'[' * 200_000)
            result = self.invoke("--frame", str(frame))
            self.assertEqual(result.returncode, 1)
            self.assertEqual(result.stdout, "")
            self.assertIn("frame: JSON nesting exceeds the decoder limit", result.stderr)
            self.assertNotIn("Traceback", result.stderr)


    def test_cli_uses_lf_record_boundaries_and_indexes_decode_failures(self):
        with self.temporary_directory() as directory:
            sample = Path(directory) / "raw.jsonl"
            for data, total, zero_incoming_to_b in (
                (b'[]\n[["A","B"]]\n', 2, "1/2"),
                (b'[]\r\n[["A","B"]]\r\n', 2, "1/2"),
                (b'[\r["A","B"]]\n', 1, None),
                (b'[["A","B"]]', 1, None),
            ):
                with self.subTest(data=data):
                    sample.write_bytes(data)
                    result = self.invoke("--observations", str(sample))
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(result.stderr, "")
                    report = json.loads(result.stdout)["experiments"]["baseline"]
                    self.assertEqual(report["sample_size"], total)
                    incoming = report["observed"]["incoming_counts"]["B"]
                    self.assertEqual(incoming.get("0"), zero_incoming_to_b)
                    self.assertEqual(incoming["1"], "1/2" if total == 2 else "1")

            for label, data, diagnostic in (
                ("two JSON texts", b'[]\r[["A","B"]]\n', "line 1: Extra data"),
                ("invalid UTF-8", b'[]\r\n[]\n[["\xff","D"]]\n', "line 3: invalid UTF-8"),
                ("over-nested", b'[]\n' + b'[' * 200_000 + b'\n',
                 "line 2: JSON nesting exceeds the decoder limit"),
            ):
                with self.subTest(case=label):
                    sample.write_bytes(data)
                    result = self.invoke("--observations", str(sample))
                    self.assertEqual(result.returncode, 1)
                    self.assertEqual(result.stdout, "")
                    self.assertIn(diagnostic, result.stderr)
                    self.assertNotIn("Traceback", result.stderr)


if __name__ == "__main__":
    unittest.main()
