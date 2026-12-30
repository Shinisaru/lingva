# Find saved usage links in the dictionary

Ordinary dictionary queries expose usage definitions and links saved in schema 32. The description groups these links by entry when it is created or reopened. Ordinary queries reuse those groups. Entry inspection lists every link for the entry, including forms without examples. Reading and spelling results follow explicit lexical selections. Speech results report links separately for stored form candidates and for each reading's selected words. [Dictionary lookup](dictionary-lookup.md) · [Saved usage](saved-usage.md)

```swift
let entry = description.inspectDictionaryEntry("entry")
let forms = entry?.usageLinks(forFormID: "Sie")
let spelling = description.lookupDictionarySpelling("Sie", in: "writing")
let speech = description.lookupDictionarySpeech(["Sie"])
```

Links retain their authored order. Entry-wide and exact-form links can both name one definition and appear as separate records. If a reading selects an entry and leaves the form unspecified, only entry-wide links appear for that word. Shared speech and spelling can yield several candidates. Each candidate keeps the evidence for its own entry and form.

To inspect a separate set of definitions and links, use `dictionaryWithUsageRestrictions`. That view uses the supplied links exclusively, including when both arrays are empty. Ordinary queries on the same description continue to show its saved links. [Caller-supplied dictionary usage](dictionary-usage.md)

## Compare evidence and checks

The German example attaches one polite-address definition to *Sie* at both entry and form scope. Lookup reports the two links. An explicit check with a polite cue fits while leaving the number addressed open. The Japanese example attaches separate listener and referent restrictions to *召し上がります* (*meshiagarimasu*). Lookup shows both links. In the example's saved context, the explicit listener check fits and the referent check remains unresolved. Call `checkSavedUsage` for context judgments. The examples use opaque speech tokens to isolate the lookup behavior. [Reviewed linguistic controls](register-politeness.md)

Run [SavedDictionaryUsage.swift](examples/SavedDictionaryUsage.swift) with the [public example instructions](README.md#run-the-examples). The example saves and reopens schema 32, compares the four ordinary queries with a view supplied with the saved links, then requests the explicit context checks. [Lookup tests](../../Tests/LingvaKitTests/SavedDictionaryUsageTests.swift)
