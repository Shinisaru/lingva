# Check spelling through a selected reading

Use `WritingDescription.validateReadingAlignment` or `WritingDescription.checkReadingSpellingConvention` when a spelling link selects a grammatical reading. Supply the authored links and systems, the variety and its word structure, and a `ReadingSpellingTarget`. The target selects a link, its prepared reading and one word occurrence. Include any explicit whole-form coverage with that reading. [Runnable Swift example](examples/ReadingSpelling.swift) · [Whole forms in clauses and writing](whole-form-readings.md)

```swift
let target = WritingDescription.ReadingSpellingTarget(
    linkID: "past", reading: pastReading, grammaticalWordID: "verb",
    wholeForms: pastCoverage
)
let alignment = WritingDescription.SpellingAlignment(
    languageID: language.id, linkID: "past",
    groups: [
        .init(unitPositions: [1], target: .segments([
            .init(linkID: "past", formIndex: 0, segments: 1..<2)
        ]))
    ]
)
let result = try WritingDescription.checkReadingSpellingConvention(
    pastConvention, for: target, unitPositions: [1], alignment: alignment,
    in: language, words: words, systems: [system], links: links
)
```

The check validates the link, reading and coverage before using their evidence. A link can use the reading alone. Its authored `spokenFormIDs` stays absent, and the result exposes the effective sequence separately. If the link also specifies speech directly, that sequence must match the reading’s full sequence in order. Relative unit positions address the linked spelling in logical storage order.

Supply only the selected word’s alignment groups, even when the spelling covers several words. A span’s `formIndex` still addresses the full linked reading. A detailed word can claim exactly the segments covered by its own morpheme spans, including a range that crosses adjacent spans of that word. Validated whole-form coverage gives the selected word the underlying segments of each claimed spoken occurrence. Repeated spoken-form IDs stay distinct by position. A span that reaches into another word’s material reports the affected alignment field.

A convention gets its context from the selected occurrence’s authored features, lexical form and explicit paradigm cell. It uses the same alternatives, exceptions and result reasons as a direct convention. An exception stays within the convention’s system and its explicit entry and link. A reading-only exception on another link uses that link’s reading when selected. A spelling or pronunciation never selects a reading or a paradigm cell.

| Supplied example | What the check can establish |
| --- | --- |
| Base *read* | The selected base cell supplies the grammatical use. ⟨ea⟩ can align to the vowel /iː/. |
| Past and past participle *read* | Both can align ⟨ea⟩ to /ɛ/. The result retains the different reading IDs and cell-derived feature values. A past-only convention is outside the scope of the participle. |
| *Read* with a shared lexical form and unresolved use | A convention that needs the past value reports insufficient information until the use is supplied. |
| Reading-only *knee* | ⟨k⟩ can be explicitly silent. With no group for that position, a convention on ⟨k⟩ reports missing alignment. The two ⟨e⟩ occurrences keep separate positions. |

Run the Swift guide example with `example=ReadingSpelling`. For a [saved alignment](saved-spelling.md), reopen the description and check the same word occurrence again. [Run the examples](README.md#run-the-examples) · [Direct alignment](spelling-alignment.md) · [Direct spelling conventions](spelling-conventions.md) · [D47](../project/architecture.md#decision-register)
