# Expanded-tree fixture for T01 and T02

[ExpandedTreeExamples.swift](../../Tests/GeneratorFixtures/ExpandedTreeExamples.swift) supplies a hand-authored map for the [G05 fixture handoff](generator-first-handoff.md#g05--lead-integration). The names, IDs, genealogy, neighbour pairs and speaker shares are synthetic test data. The matching [fixture tests](../../Tests/LingvaGeneratorTests/Fixtures/G05ExpandedTreeTests.swift) check the data using independent expected tables and exact fractions. The fixture types carry test values for reuse once the T01 and T02 interfaces are available.

## Ancestry and neighbours

The Aven family has two related branches, Reed and Stone. They contain Luma and Tari respectively. Marsh spur is an unfinished third branch inside Aven. Sola is a separate isolate with two dialects, Inlet and Shore. The two dialects named Ford have IDs `luma-meadow-ford` and `luma-ridge-ford`, with their own parents and neighbours.

Supply `nodes` to T01 and compare the results by ID with `expectedMembership` and `expectedDescendants`. Ancestor paths run from immediate parent to root. Reorder the nodes and compare the same expected memberships. Append `optionalExtinctBranch` only for the extinct control. Ash branch sits beside Tari under Stone, and carries no speaker share or neighbour link. Existing parent and ancestor paths stay unchanged. Ash joins the descendants of Stone and Aven.

T02 can use `neighbours` as geographic pairs for this fixture and compare against `expectedNeighbours`. Meadow Ford neighbours Inlet across the Aven and Sola root boundary. Ridge Pass neighbours Tari across the Reed and Stone branches. Pairs are symmetric in this sample. Unlisted IDs have no supplied neighbours. This exercises the independent geographic and genealogical views in [R38 and R40](requirements.md#approved-scope-from-the-project-owner).

## Exact speaker shares

Use `shares` as fractions of the immediate parent’s speakers. Luma’s Meadow, Ridge and Lake groups have shares of 55%, 30% and 15%. Their patterns are continuous, mountainous and compact. Meadow’s three dialects each have 1/3 of Meadow, or 11/60 of Luma. Ridge Ford has 60% of Ridge’s 30%, or 18% of Luma. Lake’s single dialect gets all of Lake. Sola is a separate population root with a half share for each dialect. Compare nested totals with `expectedSharesOfPopulationRoot` and check each allocation group totals exactly one.

For the mixed override, Meadow Ford has a fixed share of 2/5. Plain and Bend take the remaining 3/5 in the supplied ratio 1:2. The expected shares of Meadow are 2/5, 1/5 and 2/5 for Ford, Plain and Bend. The fixture also records their expected shares of Luma. The ratio is a test input for this example. [Roadmap examples](roadmap.md#world-taxonomy)

Run `swift test --filter G05ExpandedTree` using the assigned workspace’s SwiftPM options. The tests reorder both views, compare the authored expectations and exercise duplicate IDs, cycles, dangling references, incomplete or excessive allocations and conflicting overrides.
