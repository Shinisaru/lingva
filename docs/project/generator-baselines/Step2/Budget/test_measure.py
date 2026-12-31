"""Checks for the disposable sizing model. These tests require no live archive."""

from itertools import product
import json
import unittest

import measure as budget


def compact(value):
    # Independent byte check against the actual joined objects.
    return json.dumps(value, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


class ProjectionTests(unittest.TestCase):
    def test_grouped_estimate_matches_serialization(self):
        base = {"format": 1, "label": 'Fjord / "海" 🌊', "reviews": [1, 2]}
        roots = ["project-example:lineage:9", "project-example:lineage:10",
                 "project-example:lineage:11"]
        for depth, edited, replacing, layout in product(
            (1, 3), (1, 3), (False, True), ("subtrees", "changes")
        ):
            report = budget.template_report(len(compact(base)), roots, depth, replacing, edited, layout)

            def review(status, generation):
                return {
                    "id": f"review-{generation:010d}",
                    "status": status,
                    "changes": [
                        budget.change(root, serial, depth, generation, replacing, layout)
                        for serial, root in enumerate(roots[:edited], 1)
                    ],
                }

            for rounds in (0, 1, 8, 32, 128):
                appendix = {
                    "accepted": [
                        budget.family(root, serial, depth, rounds if serial <= edited else 0, replacing)
                        for serial, root in enumerate(roots, 1)
                    ],
                    "pending": review("pending", rounds),
                    "history": [review("applied", index) for index in range(rounds)],
                }
                expected = len(compact({**base, "step2": appendix}))
                with self.subTest(depth=depth, edited=edited, replacing=replacing, layout=layout, rounds=rounds):
                    sample = report["rounds"][str(rounds)]
                    self.assertEqual(expected, sample["payload_bytes"])
                    self.assertEqual(budget.LIMIT - expected, sample["headroom_bytes"])
                    for name, value in appendix.items():
                        self.assertEqual(len(compact(value)), sample[f"{name}_bytes"])

    def test_leaf_edits_keep_or_replace_ids_and_are_reversible(self):
        for depth, replacing in product((1, 3), (False, True)):
            old = budget.family("root", 1, depth, 0, replacing)
            new = budget.family("root", 1, depth, 1, replacing)
            with self.subTest(depth=depth, replacing=replacing):
                self.assertEqual(len(old) - 1, 2 ** (depth + 1) - 2)
                self.assertEqual(len(new) - 1, len(old) - 1)
                self.assertEqual(len(budget.LONG_LABEL.encode("utf-8")), 256)
                previous = next(item for item in old if item.get("route") == "L" * depth)
                updated = next(item for item in new if item.get("route") == "L" * depth)
                self.assertEqual(previous["id"] != updated["id"], replacing)
                self.assertEqual(previous["parent"], updated["parent"])
                minus, plus = budget.sides(old, new, "changes")
                self.assertEqual(len(minus), 2 if replacing else 1)
                self.assertEqual(len(plus), len(minus))

                def apply(records, remove, insert):
                    table = {item["id"]: item for item in records}
                    for item in remove:
                        self.assertEqual(table.pop(item["id"]), item)
                    for item in insert:
                        self.assertNotIn(item["id"], table)
                        table[item["id"]] = item
                    return table

                self.assertEqual(apply(old, minus, plus), {item["id"]: item for item in new})
                self.assertEqual(apply(new, plus, minus), {item["id"]: item for item in old})
                later = budget.family("root", 1, depth, 2, replacing)
                self.assertEqual(previous["id"] not in {item["id"] for item in later}, replacing)
                for parent in new:
                    ids = [node["id"] for node in new if node.get("parent") == parent["id"]]
                    self.assertEqual(parent["children"], ids)

    def test_equal_limit_is_admitted_and_overflow_is_strict(self):
        def simulate(base_bytes):
            return budget.template_report(base_bytes, ["r"], 3, True, 1, "changes")

        initial_growth = simulate(0)["rounds"]["0"]["payload_bytes"]
        for headroom in (-1, 0, 1):
            report = simulate(budget.LIMIT - initial_growth - headroom)
            self.assertEqual(report["rounds"]["0"]["headroom_bytes"], headroom)
            self.assertEqual(report["first_over_limit"], 0 if headroom < 0 else 1)

    def test_bounded_crossing_can_be_absent_and_is_bracketed_when_present(self):
        small = budget.template_report(100, ["r"], 1, False, 1, "changes")
        self.assertIsNone(small["first_over_limit"])
        large = budget.template_report(budget.LIMIT - 60_000, ["r"], 3, True, 1, "subtrees")
        first = large["first_over_limit"]
        self.assertGreater(first, 1)
        self.assertGreaterEqual(large["rounds"][str(first - 1)]["headroom_bytes"], 0)
        self.assertLess(large["rounds"][str(first)]["headroom_bytes"], 0)

    def test_unescaped_ascii_requirement_for_measured_ids(self):
        for invalid in ('r"1', "r\\1", "海"):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                budget.project(1024, [invalid])


if __name__ == "__main__":
    unittest.main()
