# Check assigned words, phrases and arguments

Use `ClauseStructure.checkConstruction(_:assignment:phrasePatterns:in:)` to check a caller's slot assignment against a [construction declaration](construction-declarations.md) on a detailed clause reading. The call validates the reading and declarations before checking the assignment. Broken references throw `Grammar.ValidationError`. A valid reference that violates a slot or order constraint yields a check result with the affected slots and occurrences. [Runnable example](examples/ConstructionChecks.swift) · [D42](../project/architecture.md#decision-register)

## Supply the assignments

Select a clause by its reading-local ID. Supply its form when known. Each slot assignment lists the occurrences selected for that slot. Use `.argument(id)` for a grammatical relation slot and `.member(.word(id))` or `.member(.phrase(id))` for direct members. Argument IDs resolve in the selected clause even when another clause reuses the same ID.

A nested `PhraseAssignment` selects a pattern for that phrase occurrence and assigns its direct members to the pattern's slots. Pass those assignments as a flat list, alongside the clause assignments. A nested occurrence without a selected phrase pattern leaves its filler compatibility unresolved when the slot permits an overt phrase pattern. Selecting a phrase pattern that cannot contribute an overt word conflicts at that slot occurrence, even if another allowed pattern could fit. When the clause supplies a containing phrase, direct assignments must refer to members inside it. A selected phrase pattern accounts for its direct members.

```swift
let assigned = ClauseStructure.ConstructionAssignment(
    clauseID: "clause", form: .interrogative, slots: [
        .init(slotID: "subject", occurrences: [.argument("agent")]),
        .init(slotID: "predicate", occurrences: [.member(.word("v"))]),
        .init(slotID: "object", occurrences: [.argument("theme")])
    ], phraseAssignments: [
        .init(phraseID: "subject-phrase", patternID: "noun-phrase", slots: [
            .init(slotID: "head", occurrences: [.member(.word("s"))])
        ])
    ]
)
let result = try clauses.checkConstruction(question, assignment: assigned, phrasePatterns: [nounPhrase], in: reading)
```

An argument occurrence and a direct word or phrase occurrence have distinct identities. They can address the same spoken material. Slot IDs do not assign grammatical roles.

A known argument of a declared relation must be assigned to one of the corresponding slots. The checker leaves any additional relations outside the pattern's constraints. When the declaration restricts a word to a lexical entry and the reading supplies no entry, the check leaves that filler unresolved.

## Interpret missing and contradictory evidence

- Too few assigned occurrences conflict on a complete argument list. A partial list can leave the minimum, a finite maximum, or the compatibility of further fillers unresolved. Assigned occurrences above the maximum conflict even on a partial list.
- A known unexpressed argument counts toward the slot cardinality when the slot permits it. Unknown expression stays unresolved. A known prohibited expression conflicts.
- An omitted clause form leaves a constrained form unresolved. An explicitly different form conflicts.
- Each order alternative checks its own precedence constraints using `ClauseReading.wordOrder`. The order of slot assignments and phrase members supplies no surface order. All overt words in an earlier slot must precede all overt words in the later slot. One fitting alternative suffices. If none fit and one lacks evidence, order stays unresolved. An absent or known unexpressed endpoint imposes no precedence. An empty list of alternatives leaves order open.

The result includes the selected clause pattern, any checked phrase patterns, and the original assignment. Findings locate the conflicting or unresolved rule or assignment and retain the relevant IDs. The order results show which alternatives fit and which constraints caused the others to conflict or remain unresolved.

The checker consumes the detailed reading and in-memory assignments as explicit inputs. Agreement remains available through `checkAgreement(in:clauseID:)`. For a mixed reading, use [construction and agreement checks with coverage](mixed-agreement.md). To [save assignments](saved-constructions.md), pair each assignment with a pattern ID on its clause interpretation. [Syntax roadmap](../project/toolkit-implementation-roadmap.md#4-phrases-and-clauses)
