# Resolve explicit scope on mixed readings

Use `ClauseStructure.resolveMeaningScopesWithCoverage` to supply scope over an explicitly bound event when the reading combines [whole-form coverage](whole-form-coverage.md) with detailed morpheme spans. In these examples, *leave* has a whole-form claim and the other words have detailed spans. The event binding selects the sense ‘depart’. The scope analysis supplies the order of the operators. [Runnable Swift example](examples/MixedScope.swift)

| Supplied example | Root to event | Reading |
| --- | --- | --- |
| *You must not leave* | Obligation → negation → leaving | Leaving is prohibited. |
| *You don’t have to leave* | Negation → obligation → leaving | The stated requirement to leave is absent. |

Whether the event happened remains open in both examples. The operator’s operand links establish nesting, and the operators keep their authored array order.

```swift
let analysis = MeaningScope.Analysis(root: .operation("must"), operators: [
    .init(id: "must", kind: .obligation, operand: .operation("not")),
    .init(id: "not", kind: .negation, operand: .event("leaving"))
])
let result = try clauses.resolveMeaningScopesWithCoverage(
    [.init(eventID: "leaving", scope: .analyses([analysis]))],
    eventBindings: [.init(eventID: "leaving", predicate: .word(wordID: "leave", senseID: "depart"))],
    in: reading, language: language, wholeForms: coverage
)
```

The check validates coverage and resolves the supplied event meanings before validating the scope graphs, even when the selection lists are empty. Pass explicit expression uses and declarations to scope an expression predicate. The result retains its chosen sense, participant roles and separate argument evidence. [Mixed event meaning](mixed-events.md)

A scope binding attaches to one resolved event. Use an analysis whose root is that event to represent a bare event. Omit scope or supply `.unspecified` to leave it open. Supply multiple analyses in `.analyses` to preserve alternatives in order. Operator IDs are local to each analysis. Missing references, cycles and disconnected operators report errors at the authored fields. Results follow event binding order.

For a reopened schema 29 description, take the reading’s claims from `wholeFormsByReadingID[reading.grammarReading.id]` and supply the event bindings and scope analyses again. Separate interpretations keep their own events and participants even when their IDs match. To retain scope across saves, use [schema 31](saved-scope-and-acts.md). The existing [detailed scope resolver](meaning-scope.md) remains available. A fully detailed reading with exact coverage can also use the new entry point with an empty claim array. [Saved spelling and schema 29](saved-spelling.md)
