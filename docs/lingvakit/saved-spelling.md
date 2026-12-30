# Saved spelling conventions and alignments

Use `WritingDescription.withSpellingEvidence` to attach conventions and alignments to a variety. A convention keeps its writing system, entry restrictions, feature conditions, ordered alternatives, and exceptions. Each exception names an entry and a link. An alignment keeps the written positions, segment ranges, and explicit silence supplied for its target. [Spelling conventions](spelling-conventions.md) · [Spelling alignment](spelling-alignment.md)

## Save the writing evidence

A stored alignment can target direct speech or a word occurrence in a registered prepared reading. Use `.direct` for direct speech and `.reading(readingID:grammaticalWordID:)` for a selected word. A spelling link can support both targets, with separate alignments. Two words on one link can each carry their own alignment. A span in either reading alignment uses the spoken position within the full reading. [Spelling through a selected reading](reading-spelling.md)

```swift
let writing = try WritingDescription.withSpellingEvidence(
    language: language, words: words, systems: [system], readings: [reading],
    links: links, wholeFormsByReadingID: coverage, conventions: [convention],
    alignments: [
        .init(
            alignment: alignment,
            target: .reading(readingID: reading.id, grammaticalWordID: "verb")
        )
    ]
)
let description = try LanguageDescription.withWholeFormCoverage(
    language: language, words: words, readings: [reading], writing: writing,
    wholeFormsByReadingID: coverage
)
let entry = try LanguageConfiguration.Entry(language: language, description: description)
try LanguageConfiguration(entries: [entry]).save(to: destination)
```

Writing descriptions based on direct speech alone can omit word structure and readings. For reading alignments, register the reading and any whole-form claims in the language description. The writing record and alignment target refer to that reading by ID. The loader uses its registered word occurrences and coverage to validate the saved alignment. A reading-only link keeps its direct `spokenFormIDs` absent.

## Recheck after reopening

For direct speech, call `WritingDescription.checkStoredSpellingConvention(_:on:unitPositions:context:in:)` on the reopened writing description and supply the grammatical context for the check. For a reading, call `LanguageDescription.checkStoredReadingSpellingConvention(_:on:grammaticalWordID:unitPositions:in:)` and select the word occurrence. The reading supplies the grammatical evidence and effective spoken sequence.

```swift
let reopened = try LanguageConfiguration.load(from: destination)
if let saved = reopened.entries.first, let description = saved.description {
    let result = try description.checkStoredReadingSpellingConvention(
        convention.id, on: linkID, grammaticalWordID: "verb",
        unitPositions: [1], in: saved.language
    )
}
```

Construction and loading validate the authored references and alignment coordinates. A structurally valid correspondence can still conflict with a convention. Checks recompute the outcome from saved evidence and the selected context. Ad hoc checks and their results are transient.

| Example | After reopening |
| --- | --- |
| Direct plural evidence | *Cats* and *buses* fit, *buss* conflicts as a candidate for the plural of BUS, and the invented local *catx* spelling fits its scoped exception. |
| Three readings of *read* | ⟨ea⟩ in the base aligns with /iː/. Past and participle both align ⟨ea⟩ with /ɛ/ and keep their distinct paradigm cells. The past exception applies to its own link. |
| Two words on the *read read* test link | Each word keeps its selected positions even though the same spoken form occurs twice. |
| Two links to the reading of *knee* | An explicit silent group for ⟨k⟩ fits. A link with the group omitted reports missing alignment at that position. |

## Configuration versions

The writing description stores new authored data in `conventions` and `alignments`. Files with either kind of record require schema 29. Entries without them use the earliest version that supports their other data. A version 28 reader rejects a version 29 file. The loader rejects the new fields under an earlier header, even when supplied as JSON null.

## Run the example

Set `example=SavedSpelling` in the [example build commands](README.md#run-the-examples). The example uses a temporary file by default. Pass an output path inside the workspace to keep the saved JSON. [SavedSpelling.swift](examples/SavedSpelling.swift)

```sh
.build/guide-examples/SavedSpelling .build/saved-spelling.json
```
