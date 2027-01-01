# Supplied contact evidence for T04 and T05

This proposal connects the accepted T03 map and the [supplied fixtures](world-map-examples.md) to later consumers. It follows R42, R44, R65 and R68, with D77, D79, D101 and D104 governing selection, contact, historical stages and chronology. [Requirements](../../requirements.md) · [Decision register](../../architecture.md#decision-register) · [Implementation roadmap](../../generator-implementation-roadmap.md#map-and-history)

## Proposed boundary

T03 supplies stable variety IDs and checked ancestry, population and geographic evidence. T04 can use that evidence to propose contacts. A separately supplied contact value retains its presence and authored order. Validation produces checked references and relative constraints, or diagnostics tied to the input. Acceptance of that value is a separate workflow step.

| Input | Meaning |
| --- | --- |
| Unprovided | The contact question is still open. Keep the map and its neighbours available for inspection or a later contact proposal. |
| Supplied empty | The author supplied zero opportunities. Once accepted, this satisfies the contact prerequisite without producing any opportunities. |
| Supplied rows | Each row is an authored opportunity. Preserve its ID, direction, attributes and ordering evidence. A row can have unresolved timing or stage availability. |
| Invalid supplied evidence | A supplied reference or constraint contradicts the supplied world or chronology. Report the offending field and retain the prior accepted value. |

The first three rows describe presence. The last row describes a validation outcome.

The German fixture has four symmetric neighbour pairs with either unprovided contacts or an explicitly empty set. Those pairs are useful T04 inputs in both cases. Filling the contact list requires its own supplied value or accepted proposal.

The minimal interpretation of one row is an opportunity ID, a donor stage ID, a recipient stage ID, supplied strength and domains, and any supplied relative anchors. Resolve a stage by its stable ID and its explicitly bound variety ID. Keep stage identity separate from variety identity, so successive stages on one lineage can remain distinct. Labels, membership of a geographic block, and ownership of a population denominator supply context only. For example, the two varieties labelled Ford resolve independently. The same stage at both ends is an invalid row for this directed exchange. Co-occurrence of two distinct stages needs its own evidence even when they share one variety ID.

Resolve an omitted optional timing fact as unresolved. Resolve an explicit ID against the supplied stage, variety or split namespace. A dangling ID is invalid even if a similarly named, descendant or neighbouring variety exists. A resolved historical stage can lack a present-day locality. An authored distant or cross-root opportunity can likewise be valid without a current neighbour pair. Contact edges contribute neither descent edges nor historical precedence edges between the two participants. Opposite directions may carry distinct domains and strengths, and are compatible with one another.

## Relative chronology and endpoint availability

Treat strict temporal relations as a partial order over supplied events. A checked before or after anchor adds one directed precedence constraint. Attach a split to its supplied occurrence and associated lineage evidence. Apply a split dependency when the supplied chronology says that a stage or dependent split begins after that split. In Aven and Sola the hand-authored sequence gives Luma split before Meadow split. A general lineage edge alone supplies too little information to date every stage or conclude that a parent's speech ended at a split. Compatible optional dates may annotate the order later, including a common date for events whose relative order is already known under D104.

For the supplied examples, check the endpoint-relative interpretation of the named anchors. The early opportunity uses `early-sola` and `early-luma`, which belong to the two varieties before their supplied splits. Each later direction uses Inlet and Meadow Ford after the Sola, Luma and Meadow splits. Require their exact stage references and retain the two directions separately. The resulting constraints admit six linearizations. Sola's split may occur before Luma's split, between Luma and Meadow, or after Meadow. The two later opportunities have no supplied order between them. A linearization can provide a reproducible inspection order. The partial order remains the historical evidence.

Check endpoint availability against any supplied bounds or explicit evidence for the encounter. An endpoint introduced by a split cannot participate before that split. An expressly ended stage cannot participate after its end. Treat co-availability as established when the supplied evidence places both stages at the encounter. If the constraints admit an encounter but leave either stage's availability open, retain unresolved availability. The fixtures establish relative associations and feasibility. Acyclicity alone supplies no independent confirmation that both communities were available at the same time. Keep that distinction for later use of donor material.

Ash's extinct status and Marsh's unfinished placement represent different facts. An authored historical Ash stage with a valid owner may later be selected under R65. Its availability for a particular encounter is a separate question. The current fixture has no Ash stage to resolve. Marsh's ancestry and unresolved completion supply no stage to infer. In either case report an explicitly missing stage at the referencing row. Historical eligibility uses stage evidence, independently of current map membership, placement completeness or extinction.

## Examples and diagnostics

These are proposed diagnostic locations in the author's supplied order, with zero-based indices. Resolve IDs before applying event constraints. For an order conflict, report the introduced conflicting anchor or precedence row and the stable IDs in its conflicting chain.

| Case | Expected result |
| --- | --- |
| German empty versus unprovided | Preserve the two states and all four neighbour pairs. |
| Early Sola → early Luma, supplied fixture | Resolve both earlier stage owners. Preserve both before anchors and both later directions. |
| A separately authored Ridge Ford opportunity after the relevant Luma and Sola splits | Resolves a distinct variety and is feasible even without a current neighbour pair. Preserve the authored anchors. |
| Recipient is the absent `meadow-ford` stage ID | Unknown reference at `contacts/1/recipientStageID`. |
| Later row substitutes `ridge-ford-stage` but retains the fixture's endpoint-relative Meadow anchor | The stage resolves. The required association fails at `contacts/1/anchors/1`. |
| Early donor becomes `inlet-stage` while the row still precedes Sola's split | The before anchor at `contacts/0/anchors/0` conflicts with the supplied introduction of Inlet. |
| The row names a missing split | Unknown reference at the supplied anchor, for example `contacts/1/anchors/0/splitID`. |
| A row says both before and after the same split, or a proposed precedence puts Meadow's split before Luma's split | Reject the conflicting historical constraint, for example at `contacts/0/anchors/2` or `orders/0`. Keep the prior chronology. |

The before and after associations used by these fixtures concern the named endpoints. A relative dating milestone from another lineage could instead serve as an explicit ordering reference. That extension would need to distinguish its role from a stage-introduction or availability constraint.

## Selection and remaining decisions

T05 consumes the checked map and contact evidence together with explicit target selections. Plan one or more related, unrelated or historical targets by stable identity. For example, the author can explicitly select Meadow Ford and Plain, and also Inlet. Reuse the shared history for the related selections, and keep the Inlet lineage independent. Selecting Luma as a language with multiple dialects calls for an explicit subset or an explicit choice of all. Population shares, ancestry, opportunity direction and presence of a neighbour supply no default dialect. The accepted contact prerequisite applies before actual target selection under T06. A supplied opportunity can remain unused, and a donor outside the selected targets needs only material required by a later accepted borrowing or other justified dependency. [Target and contact roadmap](../../roadmap.md#targets-and-ancestral-languages)

Keep aggregate endpoints open for product review. A dialect group or geographic aggregation can describe structure without specifying a dated speech community. The `german` denominator, a geographic block, and an authored historical stage owned by a variety are different inputs. For example, Meadow can be a split owner in this fixture while supplying no contact stage for the group. If aggregate contacts are admitted, define whether they name one attested historical community or quantify over identifiable stages, how direction and strengths apply, and what evidence supports availability and how aggregate scope is specified. Treat group expansion, present-day eligible roles and inference of unspecified historical bounds as separate decisions. The supplied early Luma row stays attached to its named stage.

The proposal is limited to supplied evidence and relative ordering. T04 proposals and later realized influence, the general chronology and eligibility policies, durable storage and milestone acceptance have their own scope.
