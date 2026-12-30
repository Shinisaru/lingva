# Link a multiword expression to a reading

Use a `MultiwordExpression` to give an expression its own senses, required lexical components, and separate argument positions. A use selects one sense and points to the specific word and argument occurrences in a supplied clause interpretation. In *she gave it up*, *gave* keeps its lexical form as the past of GIVE. *Gave* and *up* are the components, *it* is the intervening argument, and GIVE UP supplies the expression sense ‘abandon an effort’. [Runnable Swift example](examples/MultiwordExpressions.swift) · [D46](../project/architecture.md#decision-register)

```swift
let expression = MultiwordExpression(
    id: "give-up",
    senses: [.init(id: "abandon", gloss: "abandon an effort")],
    components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
    argumentPositions: [.init(id: "object", relationID: "object")]
)
let selection = MultiwordExpression.Use(
    id: "use", clauseID: "main", expressionID: "give-up", senseID: "abandon",
    components: [.init(componentID: "verb", wordID: "gave"),
                 .init(componentID: "particle", wordID: "up")],
    arguments: [.init(positionID: "object", argumentID: "theme")]
)

try clauses.validateExpressionDeclarations([expression])
let resolved = try clauses.resolveExpressionUses([selection], declarations: [expression], in: reading)
```

Declare at least two components. Each component names a lexical entry and each declared position names an argument to supply in a use. A position can require a local grammatical relation. Give senses, components and positions their own IDs within the expression.

Each component binding names a distinct overt word occurrence that selects the declared lexical entry. The containing clause phrase establishes which words belong to the clause, including words in nested phrases. For a clause with no containing phrase, the predicate and overt arguments supply the membership evidence. A bound argument ID resolves only among the selected clause’s arguments. Its expression state stays visible in the result. Component bindings and argument bindings address different kinds of occurrences even when those occurrences share spoken material.

`resolveExpressionUses` validates the detailed clause reading and declarations, then checks only the supplied uses. Use IDs are local to a clause in that interpretation. The result presents each selected sense and its bound word and argument records in declaration order. Two clause interpretations of the same prepared reading can reuse IDs while keeping their selections distinct. Pass an empty use list to leave expression meaning unselected, even when the words match a declaration.

Invalid use references throw `Grammar.ValidationError` at the authored field. Missing bindings point to the component or argument list and name the required ID. Component requirements concern identity and clause membership. They allow intervening material and do not infer a use from word order or adjacency.

Use the [mixed expression resolver](mixed-expressions.md) when a component has whole-form coverage. You can bind an expression sense to an event on a [detailed reading](event-meaning.md) or a [mixed reading](mixed-events.md). To keep the selections after reopening, [save the declarations, uses and event bindings](saved-meanings.md). [Expression roadmap](../project/toolkit-implementation-roadmap.md#5-expressions-and-meaning)
