# Saved whole-form readings

Save whole-form coverage with a prepared reading so its clause interpretations and spelling links can use the same positions after reopening. In *she went*, a detailed span covers *she* at spoken position 0. The whole-form claim covers *went* at position 1. Its selected past cell supplies tense evidence, while the claim leaves internal segmentation and grammatical expression unspecified.

## Construct and reopen the description

Register each reading once and key its claims by the reading ID. For each claim, identify the grammatical word and supply the spoken addresses in phrase order. The selected dictionary form supplies the expected sequence of spoken form IDs. Addresses distinguish repeated occurrences even when those IDs match. [Whole-form coverage](whole-form-coverage.md)

```swift
let coverage: [String: [WordStructure.WholeFormCoverage]] = [
    reading.id: [
        .init(grammaticalWordID: "predicate", spokenPositions: [
            .init(readingID: reading.id, wordIndex: 1)
        ])
    ]
]
let writing = try WritingDescription.withWholeFormCoverage(
    language: language, words: words, systems: systems,
    readings: [reading], links: links, wholeFormsByReadingID: coverage
)
let description = try LanguageDescription.withWholeFormCoverage(
    language: language, words: words, clauses: clauses, readings: [reading],
    clauseReadings: [clauseReading], writing: writing, wholeFormsByReadingID: coverage
)
let entry = try LanguageConfiguration.Entry(language: language, description: description)
try LanguageConfiguration(entries: [entry]).save(to: destination)
let reopened = try LanguageConfiguration.load(from: destination)
```

In the file, `wholeForms` appears on the owning prepared reading in `description.readings`. Clause and writing records refer to that reading by ID. An empty claims list is equivalent to an absent list. Loading validates the stored reading, coverage, clause interpretations, and writing links. Coverage remains available on the reopened description’s `wholeFormsByReadingID` for subsequent checks.

Use the reopened reading and its claims with `projectDetailed(_:in:wholeForms:)` when requesting a morpheme overlay. The example reports missing segmentation at `forms/1` for *went* even though the saved clause and spelling link validate. [Whole forms in clauses and writing links](whole-form-readings.md)

## Configuration versions

The writer selects the earliest schema that holds the entry. Descriptions require version 24 or later, named feature rules and grammatical catalog usage require version 25 or later, and saved morphology requires version 26 or later. Stored whole-form claims require version 27. A collection uses the highest minimum among its entries. Saving an entry separately uses that entry’s own minimum again.

A version 26 reader rejects a version 27 file. A `wholeForms` field under an earlier header also produces an error, even when supplied as JSON null. [Sentence patterns and assignments](saved-constructions.md) can be saved in version 28. Version 29 adds [spelling conventions and alignments](saved-spelling.md). Version 30 adds [expression uses and event bindings](saved-meanings.md).

## Run the example

Set `example=SavedWholeForms` when following the [example build commands](README.md#run-the-examples). The example uses a temporary file by default. Pass an output path inside the workspace to keep the saved JSON. [SavedWholeForms.swift](examples/SavedWholeForms.swift)

```sh
.build/guide-examples/SavedWholeForms .build/saved-whole-forms.json
```
