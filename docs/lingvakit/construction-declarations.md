# Declare phrase and clause patterns

Use `ClauseStructure.validateConstructionDeclarations(phrasePatterns:clausePatterns:)` to check reusable syntax declarations against a variety's local dictionary, relation IDs and existing agreement constructions. Supply the pattern arrays when calling the validator. Syntax pattern IDs are separate from agreement construction IDs. [Runnable Swift example](examples/ConstructionDeclarations.swift) · [D38](../project/architecture.md#decision-register)

## Define slots and clause form

A phrase pattern declares slots for overt members. A clause pattern can also assign a grammatical relation to a slot and specify a clause form. Use `.interrogative` for the supplied question pattern. Omit the form to leave it unconstrained. A clause pattern can optionally refer to an existing agreement construction by ID.

Give each slot a local ID and list its permitted overt fillers. `.word` allows a word, `.lexicalEntry(id)` restricts the selection to a local dictionary entry, and `.phrase(id)` refers to a supplied phrase pattern. Supply nested phrase patterns in the same validation call. An ID can be reused as a slot in another pattern.

```swift
let noun = ClauseStructure.PhrasePattern(id: "noun", slots: [
    .init(id: "head", allowedFillers: [.lexicalEntry("book")])
])
let expanded = ClauseStructure.PhrasePattern(id: "expanded-noun", slots: [
    .init(id: "head", allowedFillers: [.phrase("noun")]),
    .init(id: "modifier", allowedFillers: [.word],
          cardinality: .init(minimum: 0, maximum: 1))
])
```

A phrase can fill an overt slot when every required member can be filled and the phrase can contain at least one overt word. A word in an optional slot can supply that material. An empty phrase, a phrase with only excluded slots, or a chain of optional nested phrases that never reaches a word supplies no overt filler. Recursive patterns can supply overt material when a permitted alternative reaches a word. Validation reports the filler list of a required overt slot when none of its alternatives can contribute a word.

Cardinality constrains the number of occurrences. The slot default is exactly one. A minimum of zero permits omission, a nil maximum leaves the upper bound open, and a maximum of zero permits no occurrences.

Expression separately constrains each occurrence. `.overt` requires an overt filler. A clause argument can allow either overt or unexpressed expression with `.overtOrUnexpressed`, or require unexpressed expression with `.unexpressed`. An unexpressed-only slot has no overt fillers. A required argument may be unexpressed. An optional overt argument can be absent, and if present it requires an overt filler. Unknown expression is evidence on a reading, which the declaration validator never needs as input.

## Declare alternative orders

Each `OrderAlternative` names a separate set of precedence requirements. A constraint names an earlier and a later slot of the same pattern. The endpoints must permit overt occurrences. An empty list of alternatives leaves order unconstrained.

```swift
let question = ClauseStructure.ClausePattern(
    id: "question", form: .interrogative, slots: [
        .init(id: "subject", allowedFillers: [.phrase("expanded-noun")],
              expression: .overtOrUnexpressed, relationID: "subject"),
        .init(id: "predicate", allowedFillers: [.lexicalEntry("turn")])
    ], orderAlternatives: [
        .init(id: "subject-first", constraints: [
            .init(earlierSlotID: "subject", laterSlotID: "predicate")
        ]),
        .init(id: "predicate-first", constraints: [
            .init(earlierSlotID: "predicate", laterSlotID: "subject")
        ])
    ]
)
try clauses.validateConstructionDeclarations(phrasePatterns: [expanded, noun], clausePatterns: [question])
```

These alternatives each impose a different precedence requirement. Putting both constraints in one alternative creates a cycle. The validator reports a `Grammar.ValidationError` path that identifies the offending alternative and constraint. Unknown references and inconsistent slot declarations also report their authored fields.

Use the existing reading APIs for membership and agreement on a supplied clause. Use [construction checks](construction-checks.md) to test assignments on a detailed reading or [supply coverage](mixed-agreement.md) for whole words. Use [saved sentence patterns](saved-constructions.md) to retain declarations and interpretation-specific assignments. [Syntax roadmap](../project/toolkit-implementation-roadmap.md#4-phrases-and-clauses)
