"""Exact branching and replay controls. All checks also run under Python -O."""

import json
import unittest
from collections import Counter
from fractions import Fraction

import step2_reference as ref


class EnumerationTests(unittest.TestCase):
    def test_isolate_has_one_terminal_and_no_family_draw(self):
        self.assertEqual(ref.leaf_depths(ref.ISOLATE), (0,))
        self.assertEqual(ref.shape_code(ref.ISOLATE), ".")
        for p in ref.PROBABILITIES:
            outcomes = ref.exact_outcomes(p)
            self.assertEqual(outcomes["isolate"], {".": "1"})
            self.assertNotIn(".", outcomes["family"])

    def test_joint_masses_match_closed_forms(self):
        cells = ((2, 1), (3, 2), (4, 2), (4, 3), (5, 3), (6, 3), (7, 3), (8, 3))
        for p in ref.PROBABILITIES:
            with self.subTest(p=p):
                q = 1 - p
                masses = (q**2, 2*p*q**3, p**2*q**4, 4*p**2*q**2, 2*p**3*q + 4*p**3*q**3,
                          6*p**4*q**2, 4*p**5*q, p**6)
                joint = ref.joint_distribution(p)
                self.assertEqual(joint, dict(zip(cells, masses)))
                self.assertEqual(sum(joint.values()), 1)
                self.assertEqual(sum(count * mass for (count, _), mass in joint.items()), 2 + 2*p + 4*p**2)
                self.assertEqual(sum(depth * mass for (_, depth), mass in joint.items()), 3 - q**2 - (q + p*q**2)**2)
                self.assertEqual(sum(mass for (_, depth), mass in joint.items() if depth < 3), (q + p*q**2)**2)

    def test_ordered_shapes_and_depths(self):
        outcomes = ref.family_distribution(Fraction(1, 4))
        self.assertEqual(len(outcomes), 25)
        self.assertEqual(sum(outcomes.values()), 1)
        left = ((None, None), None)
        right = (None, (None, None))
        self.assertEqual(ref.shape_code(left), "((.,.),.)")
        self.assertEqual(ref.shape_code(right), "(.,(.,.))")
        self.assertEqual(ref.leaf_depths(left), (2, 2, 1))
        self.assertEqual(ref.leaf_depths(right), (1, 2, 2))
        self.assertEqual(outcomes[left], Fraction(27, 256))
        self.assertEqual(outcomes[right], Fraction(27, 256))

    def test_probability_endpoints_and_bad_arguments(self):
        self.assertEqual(ref.joint_distribution(Fraction(0)), {(2, 1): Fraction(1)})
        self.assertEqual(ref.joint_distribution(Fraction(1)), {(8, 3): Fraction(1)})
        for bad in (Fraction(-1, 8), Fraction(9, 8), 0.25, True):
            with self.subTest(bad=bad), self.assertRaisesRegex(ValueError, "exact Fraction"):
                ref.family_distribution(bad)

    def test_published_compact_sensitivity_matches_exact_means(self):
        expected = (
            (Fraction(381, 64), Fraction(140589, 10240), "13.73"),
            (Fraction(111, 16), Fraction(40959, 2560), "16.00"),
            (Fraction(39, 4), Fraction(14391, 640), "22.49"),
        )
        for p, (languages, varieties, published) in zip(ref.PROBABILITIES, expected):
            with self.subTest(p=p):
                self.assertEqual(ref.published_means(p, Fraction(3)), (languages, varieties))
                self.assertEqual(varieties / languages, Fraction(369, 160))
                self.assertEqual(round(varieties, 2), Fraction(published))

    def test_published_default_means_at_each_profile_and_source_count(self):
        cases = (
            (3, 1, "6.94", "16.00"), (3, 4, "27.75", "64.00"),
            (4, 1, "9.25", "21.33"), (4, 4, "37.00", "85.33"),
            (5, 1, "11.56", "26.67"), (5, 4, "46.25", "106.66"),
        )
        for roots, sources, languages, varieties in cases:
            with self.subTest(roots=roots, sources=sources):
                actual = ref.published_means(Fraction(1, 4), Fraction(roots * sources))
                self.assertEqual(tuple(round(mean, 2) for mean in actual), (Fraction(languages), Fraction(varieties)))

    def test_preassigned_tape_masses_match_tree_enumeration(self):
        for p in (*ref.PROBABILITIES, Fraction(0), Fraction(1)):
            with self.subTest(p=p):
                weighted = Counter()
                for tape in ref.TAPES:
                    ones = tape.count("1")
                    mass = p**ones * (1 - p)**(len(tape) - ones)
                    tree, _ = ref.tape_outcome(tape)
                    if mass:
                        weighted[tree] += mass
                self.assertEqual(dict(weighted), ref.family_distribution(p))
                self.assertEqual(sum(weighted.values()), 1)

    def test_tape_collapses_inactive_decisions(self):
        outcomes = [ref.tape_outcome(tape) for tape in ref.TAPES]
        self.assertEqual(len(outcomes), 64)
        self.assertEqual(Counter(len(active) for _, active in outcomes), {2: 16, 4: 32, 6: 16})
        multiplicities = Counter(tree for tree, _ in outcomes)
        self.assertEqual(Counter(multiplicities.values()), {16: 1, 4: 8, 1: 16})
        self.assertEqual(ref.tape_outcome("000000"), ref.tape_outcome("001111"))
        self.assertEqual(ref.tape_outcome("101000"), ref.tape_outcome("101011"))
        self.assertEqual(ref.tape_outcome("000000"), ((None, None), ("L", "R")))
        self.assertEqual(ref.tape_outcome("111111")[1], ref.TAPE_SLOTS)


class ComparisonTests(unittest.TestCase):
    def replay(self, rows):
        return ref.check_tapes(map(json.dumps, rows))

    def test_tape_checker_accepts_row_and_request_order_variation(self):
        rows = list(ref.tape_rows())
        for row in rows:
            row["active"].reverse()
        self.assertEqual(self.replay(reversed(rows)), 64)

    def test_tape_checker_rejects_mirror_even_when_leaf_and_depth_counts_match(self):
        rows = list(ref.tape_rows())
        selected = next(row for row in rows if row["tape"] == "100000")
        self.assertEqual(selected["shape"], "((.,.),.)")
        selected["shape"] = "(.,(.,.))"
        with self.assertRaisesRegex(ValueError, "tape 100000: expected shape"):
            self.replay(rows)

    def test_tape_checker_rejects_query_on_stopped_path(self):
        rows = list(ref.tape_rows())
        rows[0]["active"].append("LL")
        with self.assertRaisesRegex(ValueError, "line 1: tape 000000: expected active slots"):
            self.replay(rows)

    def test_tape_checker_rejects_missing_or_repeated_cases(self):
        rows = list(ref.tape_rows())
        with self.assertRaisesRegex(ValueError, "missing 1 tapes, first missing 000000"):
            self.replay(rows[1:])
        with self.assertRaisesRegex(ValueError, "line 65: duplicate tape 000000"):
            self.replay(rows + [rows[0]])

    def test_tape_checker_rejects_malformed_tape_or_missing_trace(self):
        rows = list(ref.tape_rows())
        rows[0]["tape"] = "00000x"
        with self.assertRaisesRegex(ValueError, "tape must contain six characters"):
            self.replay(rows)
        rows[0].pop("active")
        with self.assertRaisesRegex(ValueError, "expected tape, shape and active fields"):
            self.replay(rows)

    def test_mass_checker_accepts_equivalent_exact_strings(self):
        p = Fraction(1, 4)
        supplied = ref.exact_outcomes(p)
        supplied["family"]["(.,.)"] = "0.5625"
        supplied["isolate"]["."] = "2/2"
        self.assertEqual(ref.check_outcomes(p, supplied), 26)

    def test_mass_checker_rejects_redistribution_between_mirrors(self):
        p = Fraction(1, 4)
        supplied = ref.exact_outcomes(p)
        supplied["family"]["((.,.),.)"] = "28/256"
        supplied["family"]["(.,(.,.))"] = "26/256"
        self.assertEqual(sum(map(Fraction, supplied["family"].values())), 1)
        with self.assertRaisesRegex(ValueError, "expected mass 27/256"):
            ref.check_outcomes(p, supplied)

    def test_mass_checker_rejects_extra_shape_and_inexact_mass(self):
        p = Fraction(1, 4)
        supplied = ref.exact_outcomes(p)
        # A manually added third child is outside the trial.
        supplied["family"]["(.,.,.)"] = "0"
        with self.assertRaisesRegex(ValueError, "unexpected shapes"):
            ref.check_outcomes(p, supplied)
        supplied["family"].pop("(.,.,.)")
        supplied["isolate"]["."] = 1.0
        with self.assertRaisesRegex(ValueError, "exact rational string"):
            ref.check_outcomes(p, supplied)

    def test_json_decoder_rejects_duplicate_keys(self):
        with self.assertRaisesRegex(ValueError, "duplicate JSON key"):
            ref.read_json('{"family": {"(.,.)": "1", "(.,.)": "0"}}')


if __name__ == "__main__":
    unittest.main()
