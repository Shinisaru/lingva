import unittest

import check


class SeededTraceTests(unittest.TestCase):
    def trace(self, seed_count=2):
        return [check.HEADER + "\n"] + [
            "\t".join(check.expected_fields(seed, case)) + "\n"
            for seed in range(seed_count)
            for case in check.CASES
        ]

    def replace_field(self, lines, line, field, value):
        fields = lines[line].rstrip("\n").split("\t")
        fields[check.FIELDS.index(field)] = value
        lines[line] = "\t".join(fields) + "\n"

    def test_seed_zero_vectors_include_both_profile_draws_and_second_extra(self):
        rows = [
            ("0", "automatic", "small", "archipelago", "2", "2", "initial=1,extra0=1",
             "population:3:0,geography:5:3,opportunity0:8:2,opportunity1:8:6,split-initial:8:3,split-extra0:8:2"),
            ("0", "overlap-small", "small", "mountainous", "2", "2", "initial=1,extra1=1",
             "opportunity0:8:4,opportunity1:8:1,split-initial:8:1,split-extra1:8:4"),
            ("0", "overlap-large", "large", "compact", "1", "2", "initial=2",
             "opportunity0:8:5,opportunity1:8:5,split-initial:8:0"),
        ]
        for case, expected in zip(check.CASES[-3:], rows):
            self.assertEqual(check.expected_fields(0, case), expected)
            self.assertEqual(check.record("\t".join(expected), 0, case, 1).terminals, 2)

    def test_aggregate_contains_all_fixed_profiles_and_exact_reference(self):
        result = check.summarize(self.trace(), seed_count=2)
        self.assertEqual(result["rows"], 36)
        self.assertEqual(len(result["fixed_profiles"]), 15)
        self.assertEqual([sum(row["observed_counts"]) for row in result["fixed_profiles"].values()], [2] * 15)
        self.assertEqual(result["fixed_equal_profile_mixture"]["reference_means"], ["41/20", "369/160"])
        self.assertEqual(sum(result["fixed_equal_profile_mixture"]["observed_counts"]), 30)
        self.assertEqual(result["automatic_profiles"]["reference_means"], ["41/20", "369/160"])
        self.assertEqual(sum(result["automatic_profiles"]["observed_profile_counts"].values()), 2)
        self.assertEqual(result["paired_effects"]["reference_mean_terminal_delta"], "9/16")
        self.assertEqual(result["paired_effects"]["reference_terminal_delta_probabilities"],
                         ["9/16", "21/64", "97/1024", "7/512", "1/1024"])
        self.assertEqual(len(result["paired_effects"]["comparisons"]), 13)
        self.assertEqual(result["independent_coordinate_overlap"]["observed_comparison_counts"], [1, 1, 0])
        self.assertEqual(result["independent_coordinate_overlap"]["reference_shared_terminal_mass"], "3/4")

    def test_equal_rate_labels_are_still_checked(self):
        lines = self.trace()
        self.replace_field(lines, 1, "geography", "continuous")
        with self.assertRaisesRegex(ValueError, "line 2 seed 0 fixed geography"):
            check.summarize(lines, seed_count=2)

    def test_changed_terminal_count_is_rejected(self):
        lines = self.trace()
        self.replace_field(lines, 1, "terminals", "2")
        with self.assertRaisesRegex(ValueError, "fixed terminals"):
            check.summarize(lines, seed_count=2)

    def test_same_outcome_with_a_different_rank_is_rejected(self):
        lines = self.trace()
        self.replace_field(lines, 1, "requests", "opportunity0:8:6,opportunity1:8:3,split-initial:8:6")
        with self.assertRaisesRegex(ValueError, "fixed requests"):
            check.summarize(lines, seed_count=2)

    def test_compacted_slots_and_unused_split_are_rejected(self):
        lines = self.trace()
        self.replace_field(lines, 17, "slots", "initial=1,extra0=1")
        with self.assertRaisesRegex(ValueError, "overlap-small slots"):
            check.summarize(lines, seed_count=2)
        lines = self.trace()
        self.replace_field(lines, 17, "requests",
                           "opportunity0:8:4,opportunity1:8:1,split-initial:8:1,split-extra0:8:4,split-extra1:8:4")
        with self.assertRaisesRegex(ValueError, "overlap-small requests"):
            check.summarize(lines, seed_count=2)

    def test_changed_profile_bound_or_missing_profile_request_is_rejected(self):
        for mutation in ("population:3:0,", "geography:8:3"):
            with self.subTest(mutation=mutation):
                lines = self.trace()
                requests = lines[16].rstrip("\n").split("\t")[-1]
                changed = (requests.replace(mutation, "") if mutation.endswith(",")
                           else requests.replace("geography:5:3", mutation))
                self.replace_field(lines, 16, "requests", changed)
                with self.assertRaisesRegex(ValueError, "automatic requests"):
                    check.summarize(lines, seed_count=2)

    def test_changed_seed_or_reordered_rows_are_rejected(self):
        lines = self.trace()
        self.replace_field(lines, 1, "seed", "1")
        with self.assertRaisesRegex(ValueError, "line 2 seed 0 fixed seed"):
            check.summarize(lines, seed_count=2)
        lines = self.trace()
        lines[1], lines[2] = lines[2], lines[1]
        with self.assertRaisesRegex(ValueError, "line 2 seed 0 fixed geography"):
            check.summarize(lines, seed_count=2)

    def test_header_width_missing_and_extra_rows_are_rejected(self):
        lines = self.trace()
        for candidate, message in (
            (["bad\n"] + lines[1:], "TSV header"),
            ([lines[0], "0\tfixed\n"] + lines[2:], "8 TSV columns"),
            (lines[:-1], "missing row for seed 1 overlap-large"),
            (lines + [lines[-1]], "unexpected extra row"),
        ):
            with self.subTest(message=message):
                with self.assertRaisesRegex(ValueError, message):
                    check.summarize(candidate, seed_count=2)


if __name__ == "__main__":
    unittest.main()
