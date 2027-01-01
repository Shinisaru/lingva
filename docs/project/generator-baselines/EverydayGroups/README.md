# Everyday vocabulary groups

This bounded editorial fixture illustrates [R85](../../requirements.md#approved-scope-from-the-project-owner) and [D122–D123](../../architecture.md#decision-register) for one fictional inland starting ancestor. It evaluates 23 verified C01 comparison IDs and one author addition. The other 1,294 C01 IDs are listed as outside the fixture in the checked output. They remain unclassified. Decisions express which meanings have supported uses in the example. Verifying expressions, evaluating the full ancestor and running the mandatory repair and finalization reviews are separate work. [Approved Step 6.5 direction](../../vocabulary-applicability.md#approved-direction).

## Visible assumptions and scoped exceptions

- The editable everyday assumptions cover a short list of familiar anatomy, animals and ordinary activities. For example, hand `1277` and arm `1673` keep their separate IDS and Lingva prompts. Ear `1247` starts with a default reason. Explicit uncertainty about that ID takes precedence over its default and leaves the decision pending.
- The fictional author supplies river fishing, food exchange and stories as separate reasons. Fish `227` occurs in three groups and counts once. Removing the fishing group leaves its ordinary and food-exchange reasons visible. Fishing line `19`, fishnet `388` and fish trap `389` then have no supported use in the fixture, with the withdrawn fishing reason retained. The item exception for fish poison `348` applies to the object in river practice. Its IDS prompt `8-960` remains distinct from an activity such as catching fish with poison. Cannon or gun `3203` has a separate scoped exclusion because the setting supplies no knowledge or use of firearms. Membership came from editorial choices about exact IDs. [Fishing spillover and coverage limits](../ApplicabilityEvidence/README.md).
- Sea `1474` has a reason through stories, with ocean `645` and its separate prompt outside the specified story vocabulary. Horse `615` is discussed through reports even though an explicit claim excludes local presence and ownership. Foal `1647` is considered separately because the stories make no age distinction. The Hup source example illustrates how people can discuss an absent referent. The fixture's circumstances come from its fictional author. [Absent referents in the applicability evidence](../../vocabulary-applicability-research.md#a-thing-can-be-absent-while-the-meaning-is-useful).
- IDS prompt `20-520` links to the explicitly metal fishhook comparison `1074`, which is excluded in the river practice. The author needs bone fishhook as a distinct material-specific meaning and supplies `local:bone-fishhook`. Its relationship is narrower than broad hook `1071` and related to metal fishhook `1074`. A community that only needs a bone example of an ordinary hook could use the existing broad meaning. The new ID leaves both comparison definitions and their prompt IDs intact. [Material distinction in the source review](../../vocabulary-applicability-research.md#why-the-catalogue-needs-local-interpretation).

[groups-v1.json](groups-v1.json) records the source prompt IDs, authored reasons and fixture claims. In the checked output every situation shows its group origins, active or withdrawn reasons, claims and resolution. A claim applies to its exact meaning and situation. It can override a group assumption there. A pending claim or conflicting explicit claims keep the meaning pending, even with other supporting uses. Protection is visible and supplies no automatic conflict resolution. Where no situation is pending, one supported situation is enough for inclusion. A known absence in a different situation is compatible with that support. The outcomes below count each in-scope meaning once.

| Scenario | Included | Excluded | Pending |
| --- | ---: | ---: | ---: |
| Baseline with visible defaults | 19 | 5 | 0 |
| Remove river-fishing reason | 14 | 10 | 0 |
| Leave ear explicitly uncertain | 18 | 5 | 1 |
| Contradict a protected horse story | 18 | 5 | 1 |

A pending outcome represents the R85 obstacle to affected descent. A zero pending count covers this fixture alone and gives no expression coverage or readiness result. The sample introduces no production defaults.

## Offline verification

Run from the checkout root with Python 3.10 or later. Use the existing [C01 caches](../C01/README.md) and [applicability cache](../ApplicabilityEvidence/README.md). The checker verifies the pinned applicability replay using those inputs, checks the exact prompt map for each fixture comparison and verifies the four scenario partitions. It reports no decision if the input evidence or fixture fails validation.

```sh
python3 -B docs/project/generator-baselines/EverydayGroups/check.py
python3 -BO docs/project/generator-baselines/EverydayGroups/check.py --scenario remove-fishing
python3 -B -m unittest discover -s docs/project/generator-baselines/EverydayGroups
python3 -BO -m unittest discover -s docs/project/generator-baselines/EverydayGroups
```

Source attribution and limitations are recorded in the verified [C01 source manifest](../C01/sources-v1.json) and [WOLD applicability baseline](../ApplicabilityEvidence/README.md). The fixture's group names, local meaning and sample author claims are editorial examples.
