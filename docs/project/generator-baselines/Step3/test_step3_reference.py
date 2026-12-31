"""Exact trial laws and controls that remain active under Python -O."""

import json
import unittest
from collections import Counter
from fractions import Fraction
from itertools import product

import step3_reference as ref


# Each row holds the nine joint numerators in (units, terminals) order.
# These integer controls are from a direct count of five rank decisions.
NUMERATORS = {
    1: (21952, 3136, 5488, 1568, 112, 343, 147, 21, 1),
    3: (11200, 1600, 11760, 3360, 240, 3087, 1323, 189, 9),
    5: (4032, 576, 11760, 3360, 240, 8575, 3675, 525, 25),
    7: (448, 64, 5488, 1568, 112, 16807, 7203, 1029, 49),
}
PROFILE_WINS = {
    "small": dict(zip(("compact", "continuous", "mountainous", "archipelago", "dispersed"), (1, 1, 3, 3, 3))),
    "medium": dict(zip(("compact", "continuous", "mountainous", "archipelago", "dispersed"), (3, 3, 5, 5, 5))),
    "large": dict(zip(("compact", "continuous", "mountainous", "archipelago", "dispersed"), (5, 5, 7, 7, 7))),
}
CELLS = ("1/1", "1/2", "2/2", "2/3", "2/4", "3/3", "3/4", "3/5", "3/6")


def frozen_counts():
    return {
        pop: {geo: dict(zip(CELLS, NUMERATORS[wins])) for geo, wins in geographies.items()}
        for pop, geographies in PROFILE_WINS.items()
    }


def pool(counts):
    pooled = Counter()
    for geographies in counts.values():
        for cells in geographies.values():
            pooled.update(cells)
    return pooled


def marginals(cells):
    units, terminals = Counter(), Counter()
    for cell, count in cells.items():
        local, terminal = cell.split("/")
        units[local] += count
        terminals[terminal] += count
    return units, terminals


def supplied_tapes(*, bad_last=False, skip_first=False):
    for index in reversed(range(32768)):
        if skip_first and index == 32767:
            continue
        tape = f"{index:05o}"
        # Independent rank fixture for medium/compact. Build the actual units
        # first and then accumulate one or two terminal varieties per unit.
        actual = ["base"]
        for slot, rank in zip(("first", "second"), tape[:2]):
            if rank in "012":
                actual.append(slot)
        count = sum(2 if rank == "0" else 1 for _, rank in zip(actual, tape[2:]))
        if bad_last and index == 0:
            count -= 1
        yield json.dumps({"tape": tape, "units": len(actual), "terminals": count})


class DistributionTests(unittest.TestCase):
    def test_all_named_strata_have_exact_joint_counts(self):
        actual = ref.exact_counts()
        self.assertEqual(actual, frozen_counts())
        self.assertEqual(sum(len(rows) for rows in actual.values()), 15)
        for pop, geographies in actual.items():
            for geo, cells in geographies.items():
                with self.subTest(pop=pop, geo=geo):
                    self.assertEqual(sum(cells.values()), 32768)
                    self.assertEqual(sum(ref.joint_distribution(pop, geo).values()), 1)
        self.assertEqual(sum(pool(actual).values()), 491520)

    def test_equal_rate_pairs_match_but_keep_their_own_labels(self):
        self.assertEqual(ref.joint_distribution("small", "mountainous"), ref.joint_distribution("medium", "compact"))
        self.assertEqual(ref.joint_distribution("medium", "archipelago"), ref.joint_distribution("large", "continuous"))
        self.assertNotEqual(ref.joint_distribution("small", "compact"), ref.joint_distribution("small", "mountainous"))
        self.assertEqual(Counter(k for row in PROFILE_WINS.values() for k in row.values()), {1: 2, 3: 5, 5: 5, 7: 3})

    def test_mixed_normalization_and_published_mean(self):
        expected = (121408, 17344, 145040, 41440, 2960, 109417, 46893, 6699, 319)
        mixed = ref.mixed_distribution()
        cells = tuple(tuple(map(int, key.split("/"))) for key in CELLS)
        self.assertEqual(mixed, {cell: Fraction(n, 491520) for cell, n in zip(cells, expected)})
        self.assertEqual(sum(mixed.values()), 1)
        units, terminals, no_split = ref.summary(mixed)
        self.assertEqual((units, terminals, no_split), (Fraction(41, 20), Fraction(369, 160), Fraction(75173, 98304)))
        self.assertEqual(terminals, Fraction("2.30625"))
        self.assertEqual(1 - no_split, Fraction(23131, 98304))
        self.assertEqual(mixed[1, 1], Fraction(1897, 7680))

    def test_split_sensitivity_retains_the_local_unit_distribution(self):
        expected = {
            0: (Fraction(41, 20), Fraction(1)),
            1: (Fraction(369, 160), Fraction(75173, 98304)),
            2: (Fraction(41, 16), Fraction(11647, 20480)),
            8: (Fraction(41, 10), Fraction(0)),
        }
        baseline = ref.mixed_distribution()
        for wins, (terminals, no_split) in expected.items():
            with self.subTest(wins=wins):
                joint = ref.mixed_distribution(wins)
                self.assertEqual(ref.summary(joint), (Fraction(41, 20), terminals, no_split))
                for units in (1, 2, 3):
                    self.assertEqual(sum(joint[units, v] for v in range(units, 2 * units + 1)),
                                     sum(baseline[units, v] for v in range(units, 2 * units + 1)))
                if wins in (0, 8):
                    factor = 1 if wins == 0 else 2
                    self.assertEqual({cell for cell, mass in joint.items() if mass},
                                     {(u, factor * u) for u in (1, 2, 3)})

    def test_overlap_between_small_mountainous_and_large_compact(self):
        default = ref.terminal_comparison()
        self.assertEqual(default, (Fraction(105006747, 536870912), Fraction(73282725, 268435456),
                                   Fraction(285298715, 536870912), Fraction(3, 4)))
        self.assertEqual(sum(default[:3]), 1)
        self.assertEqual(ref.terminal_comparison(0)[:3],
                         (Fraction(621, 4096), Fraction(675, 2048), Fraction(2125, 4096)))
        self.assertEqual(ref.terminal_comparison(0), ref.terminal_comparison(8))


class TapeTests(unittest.TestCase):
    def test_inactive_split_slots_have_no_effect(self):
        self.assertEqual(ref.tape_result("small", "compact", "77700"), (1, 1))
        self.assertEqual(ref.tape_result("small", "compact", "77077"), (1, 2))
        self.assertEqual(ref.tape_result("small", "compact", "07700"), (2, 3))
        self.assertEqual(ref.tape_result("small", "compact", "07707"), (2, 3))
        self.assertEqual(ref.tape_result("small", "compact", "00000"), (3, 6))

    def test_cutoffs_and_invalid_tapes(self):
        self.assertEqual(ref.tape_result("large", "dispersed", "67077"), (2, 3))
        self.assertEqual(ref.tape_result("large", "dispersed", "66077", 0), (3, 3))
        self.assertEqual(ref.tape_result("large", "dispersed", "66777", 8), (3, 6))
        for bad in ("7768", "000080", "77778", 77777):
            with self.subTest(bad=bad), self.assertRaisesRegex(ValueError, "five octal digits"):
                ref.tape_result("small", "compact", bad)

    def test_every_stratum_matches_a_distinct_exhaustive_enumeration(self):
        # The independent half of this check evaluates all case counts by
        # rank windows. Since each cutoff appears in several strata, do the
        # 32,768 rank iterations once per cutoff and retain every named row.
        outcomes = {}
        for cutoff in (1, 3, 5, 7):
            counts = Counter()
            for a, b, x, y, z in product(range(8), repeat=5):
                units = 1 + (a >= 8 - cutoff) + (b >= 8 - cutoff)
                terminals = sum(2 if rank == 7 else 1 for rank in (x, y, z)[:units])
                counts[f"{units}/{terminals}"] += 1
            outcomes[cutoff] = dict(counts)
        supplied = {pop: {geo: outcomes[wins] for geo, wins in row.items()} for pop, row in PROFILE_WINS.items()}
        self.assertEqual(ref.check_counts(supplied), 135)

    def test_exhaustive_checker_accepts_reversed_order(self):
        self.assertEqual(ref.check_tapes("medium", "compact", supplied_tapes()), 32768)

    def test_exhaustive_checker_rejects_late_mismatch(self):
        with self.assertRaisesRegex(ValueError, "line 32768: tape 00000: expected units and terminals"):
            ref.check_tapes("medium", "compact", supplied_tapes(bad_last=True))

    def test_exhaustive_checker_rejects_missing_repeat_inactive_and_booleans(self):
        with self.assertRaisesRegex(ValueError, "missing 1 tapes, first missing 77777"):
            ref.check_tapes("medium", "compact", supplied_tapes(skip_first=True))
        first = '{"tape":"77777","units":1,"terminals":1}'
        with self.assertRaisesRegex(ValueError, "duplicate tape 77777"):
            ref.check_tapes("medium", "compact", [first, first])
        with self.assertRaisesRegex(ValueError, "expected units and terminals"):
            ref.check_tapes("medium", "compact", ['{"tape":"77700","units":1,"terminals":3}'])
        with self.assertRaisesRegex(ValueError, "expected units and terminals"):
            ref.check_tapes("medium", "compact", ['{"tape":"77777","units":true,"terminals":1}'])


class ComparisonTests(unittest.TestCase):
    def test_pooled_table_cannot_hide_a_label_swap(self):
        expected = frozen_counts()
        swapped = frozen_counts()
        swapped["small"]["compact"], swapped["large"]["dispersed"] = (
            swapped["large"]["dispersed"], swapped["small"]["compact"]
        )
        self.assertEqual(pool(expected), pool(swapped))
        with self.assertRaisesRegex(ValueError, "counts/small/compact/1/1"):
            ref.check_counts(swapped)

    def test_matching_marginals_cannot_hide_a_joint_cell_transfer(self):
        supplied = frozen_counts()
        case = supplied["medium"]["compact"]
        expected = marginals(case)
        for cell, delta in {"2/3": 1, "2/4": -1, "3/3": -1, "3/4": 1}.items():
            case[cell] += delta
        self.assertEqual(marginals(case), expected)
        with self.assertRaisesRegex(ValueError, "counts/medium/compact/2/3"):
            ref.check_counts(supplied)

    def test_missing_extra_or_inexact_cells_and_duplicate_keys(self):
        supplied = frozen_counts()
        supplied["small"]["compact"]["1/1"] = 21952.0
        with self.assertRaisesRegex(ValueError, "expected count 21952"):
            ref.check_counts(supplied)
        supplied["small"]["compact"]["1/1"] = 21952
        supplied["small"]["compact"]["1/3"] = 0
        with self.assertRaisesRegex(ValueError, "unexpected keys"):
            ref.check_counts(supplied)
        supplied = frozen_counts()
        supplied["small"].pop("continuous")
        with self.assertRaisesRegex(ValueError, "missing keys"):
            ref.check_counts(supplied)
        with self.assertRaisesRegex(ValueError, "duplicate JSON key"):
            ref.read_json('{"small":{},"small":{}}')

    def test_emitted_sensitivity_counts_keep_all_zero_cells(self):
        for wins in (0, 8):
            with self.subTest(wins=wins):
                table = ref.exact_counts(wins)
                self.assertEqual(ref.check_counts(table, wins), 135)
                key = "1/2" if wins == 0 else "1/1"
                self.assertEqual(table["small"]["compact"][key], 0)
                table["small"]["compact"].pop(key)
                with self.assertRaisesRegex(ValueError, "missing keys"):
                    ref.check_counts(table, wins)

    def test_unknown_profile_and_bad_split_probability(self):
        for bad in (True, "1", -1, 9):
            with self.subTest(bad=bad), self.assertRaisesRegex(ValueError, "split wins"):
                ref.joint_distribution("small", "compact", bad)
        with self.assertRaisesRegex(ValueError, "unknown population"):
            ref.joint_distribution("tiny", "compact")
        with self.assertRaisesRegex(ValueError, "unknown geography"):
            ref.joint_distribution("small", "flat")

    def test_boolean_cannot_stand_in_for_count_one(self):
        supplied = frozen_counts()
        supplied["small"]["compact"]["3/6"] = True
        with self.assertRaisesRegex(ValueError, "expected count 1"):
            ref.check_counts(supplied)


if __name__ == "__main__":
    unittest.main()
