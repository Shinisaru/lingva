# C03 · Checking required grammatical features

**Approved for implementation, 2026-12-29. Package baseline `011a839`.** Let an author ask whether a particular word in a supplied reading meets a rule. The answer should explain what the rule required and which facts came from the selected form or the word in context. Keep checks explicit. A catalog link alone creates no requirement.

[Roadmap](toolkit-implementation-roadmap.md#1-grammatical-categories) · [D31](architecture.md#decision-register) · [Approved usage examples](catalog-usage-contract.md#paper-checks) · [Catalog API](catalog-swift-proposal.md) · [Grammar guide](../lingvakit/grammar.md)

## A first rule

For the selected Lavukaleve pronoun pattern, first-person forms referring to two or more people must say whether the listener is included. English *we* leaves that question open. Each variety chooses its own rules.

| Evidence in the selected pattern | Answer |
| --- | --- |
| Lavukaleve *mel* without a repeated listener value on the word | Fits. The selected form supplies “included.” |
| First person, two people, no selected form and no listener value | Insufficient information. Explicit uncertainty gives the same answer and remains visible. |
| Same facts, but listener inclusion marked inapplicable | Conflicts. The active rule requires that distinction. |
| Third person | Outside scope. The first-person condition fails. |
| Person unknown with no other condition ruling the word out | Insufficient information to decide whether the rule applies. |

A selected *mel* and an explicit “excluded” on that very word contradict each other even before the rule runs. Keep the existing validation error at the word’s feature. A coherent “excluded” form checked against an inclusive-only requirement produces a rule conflict.

## Swift entry point

A caller selects the pattern and supplies one rule at a time. This sketch uses local keys for the example variety.

```swift
let rule = WordStructure.FeatureRule(
    id: "first-person-group",
    when: ["person": ["first"], "pronoun-number": ["two", "many"]],
    require: "listener-inclusion"
)
let result = try words.checkFeatures(rule, on: "pronoun", in: reading)
```

- Give each rule a local ID. All conditions must hold. Each condition allows one or more local values. Require one known local feature, optionally restricting it to an allowed set. Use separate calls for independent requirements. Reject empty value sets and undeclared keys or values at their authored fields.
- Check [the complete reading](../../LingvaKit/Models/Grammar/WordStructure.swift) first. Preserve existing thrown errors for broken references, inconsistent claims and impossible or incomplete exact morpheme bundles. Never use a rule to repair a reading or infer a missing morpheme link.
- Resolve the grammatical word by ID within this reading. Only an explicit entry and form reference can supply form evidence. Preserve both authored features, their source paths and their original expression links. When one source is absent or unknown, the other can supply a value. A known value remains known with overt, zero or unasserted expression.
- For conditions, a known mismatch or explicit inapplicability settles the result as `.notApplicable` even if another condition is unknown. Otherwise unresolved scope yields `.insufficientInformation`. In scope, an unresolved requirement yields `.insufficientInformation`, a disallowed or inapplicable value yields `.conflicts`, and an allowed value yields `.fits`. Include the rule ID, word ID, checks and evidence behind the outcome.

## When two words describe the same thing

In Hungarian “their dog,” the dog’s singular and the owners’ plural are independent. In “their dog and their cat,” each word has its own possessor. An author may ask whether two uses of a role agree for the same group.

Support an optional comparison in the query. Name the two endpoints by grammatical word ID and local feature key, and supply their relationship for this reading. Only an explicit same-group binding licenses this comparison. Unknown identity leaves a dependent check unresolved. Explicitly different groups put a same-group rule outside scope. A matching name, spelling or catalog link never creates a binding.

For the same local key, equal specified values fit and unequal ones conflict. For different keys, require an explicit exhaustive list of allowed local value pairs. Reject undeclared keys, values and endpoints. Once the comparison applies, either feature marked inapplicable conflicts. Missing or unknown values leave the answer unresolved. Never copy a value or its expression across words. Preserve [existing clause agreement](../../LingvaKit/Models/Grammar/ClauseStructure+Agreement.swift).

## Developer handoff

One developer owns the rule, the query, the evidence report, focused tests and a runnable public example. These share the same validation path. Use the existing independent review process. Keep the query in memory. C04 owns persistence. Leave automatic participant inference, unrestricted rule expressions, whole-form projection and generation outside C03.

1. Exercise every row above and both contrasting Lavukaleve pairs (*el* and *mel*, *e* and *me*). Use valid prepared readings even when no lexical form is selected. Include a known failed condition alongside an unknown condition in both orders.
2. Check the English and Hmong Njua examples without imposing listener inclusion. Reject “two” on selected *peb*. Repeat a check with a documented extension and an unlinked local value.
3. Exercise both Hungarian roles, conflicting owner evidence, independent readings and the three possible group relationships. Show that a rule checking only the dog ignores unresolved owner identity.
4. Preserve [joint bundle validation](../../LingvaKit/Models/Grammar/Grammar+FeatureValidation.swift), source-specific expression links and field diagnostics. Exercise missing and unknown evidence separately. Verify legacy initializer references, order checks, agreement, the C02 save guard, the full suite, Release build and all public examples.
