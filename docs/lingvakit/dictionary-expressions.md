# Look up recorded expressions

Use `inspectDictionaryEntry` to follow an entry to every saved expression declaration that names it as a component. Each element of `expressions` contains the declaration and its recorded uses. The declaration keeps its full sense inventory, components and argument positions. A declaration with no saved example has an empty use list. [Dictionary lookup](dictionary-lookup.md) · [Saved meanings](saved-meanings.md)

```swift
let give = description.inspectDictionaryEntry("give")
let utterance = description.inspectDictionaryReading("giving")
let spellings = description.lookupDictionarySpelling("she gave it up", in: "latin")
let speech = description.lookupDictionarySpeech(["she", "gave", "it", "up"])
```

## Read a saved use

Each `DictionaryExpressionUse` identifies the prepared reading and the zero-based position of the clause interpretation in `description.clauseReadings`. Multiple interpretations can share a prepared reading, clause ID and expression use ID. The position distinguishes the supplied interpretations within this description. A reordered description reports the new positions.

The `resolvedUse` exposes the explicit expression sense, the original use, the selected clause and the component and argument bindings. The parallel `componentUses` list exposes the lexical evidence in component declaration order, including selected or candidate lexical senses, form and cell, and detailed or whole-form coverage. In *she gave it up*, GIVE and UP lead to GIVE UP. *Gave* retains the past cell of GIVE and the selected expression sense stays separate from GIVE's lexical sense. *It* fills the separate object position.

The `eventMeanings` list contains events explicitly bound to that use in the same clause of the same interpretation. An explicit use can have an empty event list. An expression use requires its own recorded selection. A word event binding, adjacent word forms and a shared spoken sequence leave expression selection unspecified.

## Follow spelling and speech

A reading match includes its saved `expressionUses`. A spelling link to that reading shows the same expression evidence, and exact speech lookup shows it on each matching reading separately. The spelling of the whole sentence belongs to its reading. On entry inspection, a linked reading shows expression uses that name the inspected entry as a component. Those uses keep all their component and argument evidence. The linked reading's lexical use list and stored reading alignments still narrow to the inspected entry's word occurrences. A speech-only link has no selected reading. [Spelling evidence](dictionary-spelling.md)

Declaration results follow their stored order. Recorded uses follow clause interpretation order and then saved use order. Resolved component and argument lists follow their declaration order while the original use retains the authored binding arrays. Event meanings follow saved event binding order.

Run [DictionaryExpressions.swift](examples/DictionaryExpressions.swift) with the [public example instructions](README.md#run-the-examples). The example writes and reopens schema 30, then compares the result for GIVE, UP, the sentence spelling and the spoken sequence. Its opaque single-segment forms isolate the coverage checks. [Lookup tests](../../Tests/LingvaKitTests/DictionaryExpressionTests.swift)
