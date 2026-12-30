# Meaning scope

Use `ClauseStructure.resolveMeaningScopes` on a detailed clause reading. Pass the same explicit event bindings you would pass to `resolveEventMeanings`, along with any expression uses and declarations they need. Each result contains the resolved `EventMeaning` and the scope supplied for it. Results follow event binding order.

## Supply an analysis

A `MeaningScope.Analysis` starts at a root. The root can be the bound event itself or a local operator. Each negation or obligation operator has one operand, which can refer to another operator in that analysis or to the bound event. Follow the references from the root to read the nesting. The operator array preserves authoring order, which can differ from scope order.

| Supplied example | Root to event | Reading |
| --- | --- | --- |
| *You must not leave* | Obligation → negation → leaving | Leaving is prohibited. |
| *You don’t have to leave* | Negation → obligation → leaving | The stated obligation does not require leaving. |

Neither sentence establishes whether you left. The resolver preserves the analysis the caller supplies. It derives no scope from the words or their order. [British Council, permission and obligation](https://learnenglish.britishcouncil.org/free-resources/grammar/b1-b2/modals-permission-obligation)

```swift
let prohibition = MeaningScope.Analysis(root: .operation("must"), operators: [
    .init(id: "must", kind: .obligation, operand: .operation("not")),
    .init(id: "not", kind: .negation, operand: .event("leaving"))
])
let scope = MeaningScope.Binding(eventID: "leaving", scope: .analyses([prohibition]))
let event = EventMeaning.Binding(eventID: "leaving", predicate: .word(wordID: "leave", senseID: "depart"))
let meanings = try clauses.resolveMeaningScopes([scope], eventBindings: [event], in: reading)
```

A single analysis with an event as its root explicitly represents a bare event. Use `.unspecified` when scope evidence is missing. Omitting a scope binding for a resolved event also yields `.unspecified`. To preserve more than one candidate analysis, supply them together in `.analyses` in the desired order. Each alternative has its own operator IDs.

## Validate references

Each scope binding must address one event with a resolved predicate in the supplied interpretation. Each analysis must terminate in that event and every declared operator must be reachable from the root. The resolver validates references per call and checks for cycles without recursively traversing the operators.

Invalid readings and event bindings retain their existing diagnostics. Scope errors throw `Grammar.ValidationError` at the authored field. For example, a cycle reports the operand that closes it at a path such as `scopeBindings/0/scope/analyses/1/operators/2/operand`. A missing operand in an explicit analysis reports its operand path as well.

The [runnable example](examples/MeaningScope.swift) shows both nesting orders alongside alternatives, an explicit bare event and unspecified scope. See [event meaning](event-meaning.md) for the predicate and participant evidence in the result. Use [mixed scope](mixed-scope.md) when a word has whole-form coverage. The example’s list of alternatives demonstrates how the resolver retains supplied analyses. The caller decides which readings are plausible for a sentence.
