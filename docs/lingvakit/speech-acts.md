# Primary speech acts

Use `ClauseStructure.resolveSpeechActs` to supply a primary intention for a clause in one interpretation. Each `SpeechAct.Assignment` addresses a clause by its local ID. You can assign at most one act to each clause. The result includes every clause in reading order. Omitting an assignment leaves that clause's `primary` value nil.

## Keep the clause form

*Could you close the door?* can ask about someone's ability to close the door or request that they close it. Both interpretations retain the supplied interrogative form. A third interpretation can leave intention unspecified. Resolve each interpretation separately, even when they share the same prepared reading and clause IDs.

```swift
let ability = try clauses.resolveSpeechActs([.init(clauseID: "main", primary: .question)], in: reading)
let request = try clauses.resolveSpeechActs([.init(clauseID: "main", primary: .request)], in: reading)
let unspecified = try clauses.resolveSpeechActs([], in: reading)
```

`SpeechAct.Kind` offers `.question` and `.request` and preserves additional nonempty labels supplied by the caller. The resolver draws its primary act solely from the assignment.

The result retains the selected construction and its ordinary syntax and agreement checks. Its `form` comes from the explicit `ConstructionAssignment.form`, when supplied on the interpretation. A pattern constraint by itself leaves form open. An explicitly conflicting form remains visible alongside the syntax findings. See [construction checks](construction-checks.md) for how to supply and validate the construction evidence.

## Validate coverage and usage

The detailed API uses the standard reading checks. Pass `language` and `wholeForms` for readings with explicit whole-form coverage. Both entry points validate the reading and its attached construction selections before inspecting act assignments, even when the assignment list is empty. Duplicate assignments and unknown clause IDs report an indexed field such as `speechActs/1/clauseID`. An empty primary label reports `speechActs/0/primary`.

Call `checkUsage` separately to inspect supplied register and politeness evidence. Its result can change when the context changes, while an authored intent and clause form stay fixed. The example uses illustrative local usage labels. It checks each axis separately. [Register and politeness](register-politeness.md)

The [runnable SpeechActs example](examples/SpeechActs.swift) compares the three interpretations with detailed and whole-word coverage and checks usage independence. To retain a primary act for each clause, [save the interpretation](saved-scope-and-acts.md) in schema 31.
