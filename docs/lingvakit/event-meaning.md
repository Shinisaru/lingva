# Event meaning

Use `ClauseStructure.resolveEventMeanings` to connect an event in a detailed `ClauseReading` to an explicitly selected predicate sense. Supply one `EventMeaning.Binding` for each event you want to inspect. The result gives you the binding, clause, event, resolved predicate, and authored role assignments in their supplied order. An empty binding list gives an empty result, even if the reading has events and supplied expression uses.

## Select a predicate sense

- `.word(wordID:senseID:)` selects the exact predicate word occurrence of the event's clause. The word must reference a lexical entry and the sense must belong to that entry. A sense already selected in the word's lexical reference must agree with the binding. The binding can supply a sense when the lexical reference leaves it open. The result preserves the original word, including its form and lexical reference.
- `.expression(useID:)` selects an explicit multiword expression use in the event's clause. Pass the uses and their declarations to `resolveEventMeanings`. The usual expression checks resolve components, sense and argument positions. In *she gave it up*, for example, the predicate result can select GIVE UP with the sense “abandon an effort”, while *gave* keeps its selected past form of GIVE and *it* fills a separate object position.

A call uses the event and participant IDs of its detailed reading. Word occurrences must match the selected clause predicate. Argument links and expression uses resolve within the event's clause, even when two clauses use the same local ID. Separate interpretations of the same prepared reading can reuse IDs and supply different event meanings.

## Inspect participants and argument evidence

In *the child opened the door* and *the door was opened by the child*, the child can remain the actor and the door the affected participant while their grammatical relations change. The resolver preserves the role assignment from each reading. If a second interpretation swaps the roles, the result records the swap. Subjecthood alone supplies no role.

| Authored evidence | Resolved role |
| --- | --- |
| The actor is unspecified | The result has no actor assignment. |
| A participant is assigned as actor without an argument link | The result contains the actor and participant. Its argument is nil. |
| The actor links to an explicitly unexpressed argument | The result contains the actor and participant, and the argument has `.unexpressed` realization. |
| The actor links to an argument with unknown realization | The result preserves `.unknown` on that argument. |

## Validation and example

Reading and expression validation keep their existing diagnostic paths. Invalid event bindings throw `Grammar.ValidationError` at the supplied index, such as `eventBindings/0/eventID` or `eventBindings/0/predicate/senseID`. An unknown or wrong-clause use reports `eventBindings/0/predicate/useID`. The resolver returns successful bindings in input order.

For a whole word alongside detailed spans, use [mixed event meaning](mixed-events.md). Inspect negation and obligation with [detailed scope](meaning-scope.md) or [mixed scope](mixed-scope.md). To retain bindings across saves, [attach them to the interpretation](saved-meanings.md).

The [runnable example](examples/EventMeaning.swift) covers the active and passive pair, the shorter passive with two actor interpretations, and GIVE UP. See the [multiword expressions guide](multiword-expressions.md) for how to declare a reusable expression and supply its use.
