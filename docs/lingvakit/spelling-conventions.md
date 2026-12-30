# Check an authored spelling convention

`WritingDescription.checkSpellingConvention(_:on:unitPositions:context:alignment:in:)` checks one group on an existing link with an explicit spoken sequence. Supply the grammatical context, the link ID, and the zero-based written positions to check. The applicable convention belongs to one variety and writing system. It can restrict the dictionary entry IDs and require values such as plural. The entry and feature IDs come from the caller’s description. [Direct spelling alignment](spelling-alignment.md) · [Runnable Swift example](examples/SpellingConventions.swift)

```swift
let rule = WritingDescription.SpellingConvention(
    id: "plural-ending",
    languageID: language.id,
    systemID: "latin",
    entryIDs: ["CAT", "BUS"],
    conditions: ["number": "plural"],
    alternatives: [
        .init(unitTexts: ["s"], target: .segments(["s"])),
        .init(unitTexts: ["e", "s"], target: .segments(["ɪ", "z"]))
    ]
)
let result = try writing.checkSpellingConvention(
    rule, on: "buses", unitPositions: [3, 4],
    context: .init(entryID: "BUS", features: ["number": .specified("plural")]),
    alignment: busesAlignment, in: language
)
```

An alternative pairs one sequence of written unit texts with one sequence of underlying phoneme IDs or with explicit silence. The check compares written units in logical order and underlying segments in their spoken occurrence order. The unit boundaries supplied by the author still matter. A single unit with text `"es"` and two units `"e"`, `"s"` are distinct alternatives. A selected group can include distinct positions that reuse a written unit ID and segment positions on different occurrences of the same spoken form.

For this limited convention, the final ⟨s⟩ in *cats* aligns to /s/. The final ⟨es⟩ in *buses* aligns to /ɪz/. The test candidate *buss* is explicitly linked to the BUS plural pronunciation, with its final ⟨s⟩ assigned to /ɪz/. That correspondence conflicts. The check takes the grammatical use from the supplied context and checks the requested group.

Include several alternatives to authorize variants. An exception replaces the regular alternatives for one explicitly identified entry and link when the convention’s conditions apply. The result reports the matching alternative index and the exception ID, when applicable. The runnable example uses invented local spellings *catz* and *catx* to demonstrate each case. Run it by setting `example=SpellingConventions` in the guide’s build commands. [Run the examples](README.md#run-the-examples)

| Outcome | What the check found |
| --- | --- |
| `.fits` | The supplied group matches an allowed written and spoken correspondence. |
| `.conflicts` | The supplied group differs from every applicable alternative, or its positions are fully aligned across different authored groups. |
| `.insufficientInformation` | A required condition or entry is unresolved, or selected positions lack alignment. In a silent-⟨k⟩ convention for *knee*, an explicit silent group can fit. An omitted group gives insufficient information. |
| `.notApplicable` | The linked system, supplied entry, or a known condition falls outside the convention. |

The result retains the context, selected positions and texts, alternatives considered, observed correspondence, and reason. Malformed declarations, a wrong alignment link, and invalid occurrence coordinates throw `WritingDescription.ValidationError` with a field path. For a link to a grammatical reading, [check the selected word](reading-spelling.md) using its form, cell and occurrence features. You can also [save alignments and conventions](saved-spelling.md) and repeat the check after reopening. [D43](../project/architecture.md#decision-register) · [W03 handoff](../project/m05-parallel-handoff.md#developer-4--w03-spelling-conventions)
