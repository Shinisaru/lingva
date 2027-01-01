# Supplied world maps for T03–T05

[WorldMapExamples.swift](../../../../Tests/GeneratorFixtures/WorldMapExamples.swift) contains two hand-authored test maps. [The fixture tests](../../../../Tests/LingvaGeneratorTests/Fixtures/T03WorldMapExampleTests.swift) check them through the T01 forest and Step 2 role helpers, and the T02 exact population and locality projection. Contact evidence is test data. These maps prepare inputs for the later [map, contact and target work](../../generator-implementation-roadmap.md#map-and-history).

## Simplified German map

The [roadmap example](../../roadmap.md#world-taxonomy) puts Low German (`low`) under `north-sea`. Central and Upper German (`central` and `upper`) descend from `high`. The authored geographic block `low → central → upper` crosses those branches. Here the arrows indicate block order, and adjacent positions produce symmetric geographic pairs.

All three belong to the separate `german` speaker denominator, with respective shares 3/10, 2/5 and 3/10. Frisian and Low Franconian retain their own denominators and singleton blocks. The fixture explicitly joins `frisian` to `low` and `low-franconian` to `central`. The simplified classification, block positions and proportions are illustrative.

The supplied contact set is empty even though there are four geographic pairs. The contrasting check substitutes unprovided contact information on the same geographic map. A supplied empty set records the author's explicit value. Unprovided information leaves that value unresolved.

## Expanded Aven and Sola map

This map reuses the [expanded tree](../../generator-expanded-tree-fixture.md) and its exact IDs, shares and neighbour pairs, including the optional `aven-ash` branch. The two dialects called Ford retain separate identities and ownership.

| Locality | Descent parent | Descent root | Population root | Share of population root |
| --- | --- | --- | --- | ---: |
| `luma-meadow-ford` | `luma-meadow` | `aven` | `luma` | 11/60 |
| `luma-ridge-ford` | `luma-ridge` | `aven` | `luma` | 9/50 |
| `sola-inlet` | `sola` | `sola` | `sola` | 1/2 |
| `sola-shore` | `sola` | `sola` | `sola` | 1/2 |

`sola-inlet` and `luma-meadow-ford` share a symmetric geographic pair across descent roots. `sola-shore` is a placed singleton with an empty neighbour list. `luma-lake-quay` is an eligible locality with no supplied position. Both Luma and Sola are terminal language placements in the pre-subdivision Step 2 projection. In the expanded map Sola has two dialects and retains its isolate identity. `aven-pending` has unfinished placement and unresolved historical status. `aven-ash` has an authored extinct status and a complete placement beside Tari. Both branches retain ancestry without present-day locality rows or shares.

### Directed opportunities and relative chronology

Each opportunity names a donor and recipient stage. Stage ownership refers to the same variety IDs used in the map. A split anchor names a parent and its immediate children. The anchors give the relations shown here, with no total ordering between the independent Sola and Luma splits.

| Opportunity | Donor stage → recipient stage | Test strength and domains | Relative timing |
| --- | --- | --- | --- |
| `before-luma-and-sola-splits` | `early-sola` (`sola`) → `early-luma` (`luma`) | Weak, vocabulary | Before the Sola and Luma splits |
| `inlet-to-meadow-ford` | `inlet-stage` (`sola-inlet`) → `meadow-ford-stage` (`luma-meadow-ford`) | Strong, sounds and vocabulary | After the Luma, Meadow and Sola splits |
| `meadow-ford-to-inlet` | `meadow-ford-stage` (`luma-meadow-ford`) → `inlet-stage` (`sola-inlet`) | Weak, word formation | After the Luma, Meadow and Sola splits |

The pre-split opportunity belongs to the earlier Sola and Luma stages. The later asymmetric rows join the named Inlet and Meadow Ford stages. The Ridge Ford stage is present as a contrasting ID, and substituting it breaks the supplied Meadow split anchor. Strengths and domains are illustrative contact inputs. Under [the contact and target roadmap](../../roadmap.md#step-4--language-contact), exposure is separate from any realized loan. Target selections are unspecified. These maps can be reused when checking subsequent explicit selections of related dialects, unrelated varieties or an extinct target.

## Run the fixture checks

From the package root, run these Bash commands with Swift 6.4. The focused run includes the separate branch role tests for isolates and unfinished placements.

```bash
set -euo pipefail
options=(--force-resolved-versions)
filter='T03WorldMapExampleTests|G05ExpandedTreeTests|T02LocalityMapTests|T02SubdivisionMapTests|T01BranchRoleTests'
swift test -debug-info-format none "${options[@]}" --filter "$filter"
swift test -debug-info-format none "${options[@]}"

SWIFT_DETERMINISTIC_HASHING=1 swift test -c release -debug-info-format none "${options[@]}" --filter "$filter"
env -u SWIFT_DETERMINISTIC_HASHING swift test -c release --skip-build -debug-info-format none "${options[@]}" --filter "$filter"
```

The focused checks cover exact cross-view IDs, relative speaker shares, neighbours, unplaced versus singleton status, explicit empty versus unprovided contact, asymmetric stages and split order. The negative controls break a population entry, a neighbour endpoint, a stage ID and a split anchor, and substitute the other Ford while preserving its visible name.
