# Resolve explicit event meanings on mixed readings

Use `ClauseStructure.resolveEventMeaningsWithCoverage` to bind a predicate sense on a reading with both [whole-form coverage](whole-form-coverage.md) and detailed spans. In *she gave it up*, supply whole *gave* at position 1 and bind the event to an explicit GIVE UP use in that clause. The result retains the expression’s ‘abandon an effort’ sense, *gave* as the selected past form of GIVE, and *it* as the separate object. [Runnable Swift example](examples/MixedEvents.swift)

```swift
let meaning = try clauses.resolveEventMeaningsWithCoverage(
    [.init(eventID: "abandoning", predicate: .expression(useID: use.id))],
    expressionUses: [use], expressionDeclarations: [giveUp],
    in: reading, language: language, wholeForms: claims
)
```

The check validates the entire reading’s coverage before resolving predicates, including calls with no expression declarations, uses, or bindings. Use `.word(wordID:senseID:)` on a binding to select an ordinary predicate sense. It must name the exact predicate occurrence of the event’s clause, even if another word has the same spoken and lexical forms. The sense belongs to that word’s lexical entry and agrees with any selection on its lexical reference.

Expressions, roles and arguments resolve within the supplied interpretation. In the active *the child opened the door* and the passive *the door was opened by the child*, the child can still be the actor and the door the affected participant. The roles come from the supplied event. A participant whose role has no argument link is distinct from an unspecified actor, and from a role linked to an explicitly unexpressed argument. [Role and predicate evidence](event-meaning.md)

Use the original `resolveEventMeanings` on detailed readings. On a reopened schema 28 description, pass the desired interpretation and the claims at `wholeFormsByReadingID[reading.grammarReading.id]`. Supply the event binding and any expression selection again. With [saved meanings](saved-meanings.md) in version 30, call `resolveSavedMeanings(in:language:)` on the reopened description. Multiple interpretations can share that prepared reading and reuse IDs while preserving their own roles and supplied meanings. An empty binding list gives no resolved meanings. [Saved constructions](saved-constructions.md) · [Mixed expression uses](mixed-expressions.md)
