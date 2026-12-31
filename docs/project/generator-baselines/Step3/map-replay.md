# Seeded map replay fixture

The [replay tests](../../../../Tests/LingvaGeneratorTests/Geography/T02SeededMapReplayTests.swift) use public seeds 0 and 42 to create and accept Step 1 drafts with the Aven family and Sola isolate. They save and reopen the same draft, run the seeded Step 2 and Step 3 previews, and compare the semantic map with a separate accepted project using the same seed. The fixture supplies new provisional IDs and reverses the order of roots, scopes, terminal bindings, population declarations and placements within the ranked block. It compares Ford's automatic route, resolved profiles and draws, mapped ancestry, speaker shares and geographic relations under stable fixture labels.

## What replay uses

| Stored in the draft | Supplied again by the fixture |
| --- | --- |
| Master seed, accepted lineage IDs and kinds, source settings, Step 1 history and its pins | Step 2 selected roots, variant, split rate and provisional branch IDs |
| The accepted Step 1 archive used for every comparison | Step 3 selected terminals, coordinates, variants, profile inputs and exact counts |
| | Dialect terminal IDs and links, population groups and bindings, placement blocks and bindings, geographic inclusion and exclusion |

The fixture uses the reviewed helpers described in the [Step 3 proposal](design.md). Ranked placement uses supplied blocks and numeric coordinates. The exact placement control supplies the block order without placement bindings. The tests check the accepted archive bytes after replay and reject a foreign neighbour endpoint at `placement/inclusions/1/second` before drawing map ranks. These choices describe this fixture. Durable bindings, map persistence and activation remain open.

## Worked example with seed 0

Ford is the selected Aven terminal on route `L`. Ford's population class is fixed at medium and its geography draw resolves to archipelago. Its two authored units each request exactly one terminal, North and South. Sola uses small and compact and the automatic plan reuses its existing isolate ID. Sola's singleton block permits the explicitly supplied North–Sola bridge.

| Locality | Descent parent | Descent root | Population denominator | Share of its denominator |
| --- | --- | --- | --- | ---: |
| North | Ford | Aven | Coast | 3/8 |
| South | Ford | Aven | South | 1 |
| Sola | | Sola | Coast | 1/4 |

North's population draw returns rank 1 and therefore weight 2. Sola has a fixed quarter of Coast. North and an off-map group of weight 2 divide the remaining three quarters equally, so each receives three eighths. The off-map group is in the denominator even though it has no map position. South and North share descent while using different speaker denominators. North and Sola share Coast while retaining distinct ancestry.

The placement ranks order South before North in the first block and leave Sola alone in the second. The pair scan yields consecutive South–North and explicitly included North–Sola. Excluding South–North removes that edge and preserves the bridge, profiles, placement, ancestry and shares. The geographic edge records adjacency or an authored inclusion. It carries no direction, contact history or evidence of descent.

Run the fixture from the package root with `swift test --filter T02SeededMapReplayTests`. The independent scan orders the supplied ranks, forms adjacent pairs and applies the explicit link and exclusion. It computes the population fraction directly from the fixed share and the two free weights. The test compares those expectations with the map and its per-locality neighbour index.
