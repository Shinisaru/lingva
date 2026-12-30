# Inspect usage restrictions in the dictionary

Use [ordinary queries](saved-dictionary-usage.md) for saved restrictions. To inspect separate evidence, supply the variety's [shared usage restrictions](shared-usage-restrictions.md) and their links to `dictionaryWithUsageRestrictions`. The resulting view uses the same queries as the [dictionary](dictionary-lookup.md). It validates all supplied declarations and links through the D61 validator before answering queries. Invalid declarations, duplicate links and foreign targets identify their authored fields.

```swift
let dictionary = try description.dictionaryWithUsageRestrictions(restrictions, links: links)
let entry = dictionary.inspectDictionaryEntry("ihr")
let formLinks = entry?.usageLinks(forFormID: "ihr")
let reading = dictionary.inspectDictionaryReading("ihr")
let spelling = dictionary.lookupDictionarySpelling("ihr", in: "writing")
let speech = dictionary.lookupDictionarySpeech(["ihr"])
```

An entry's `usageLinks` includes every supplied link to that entry, including forms without recorded uses. Each item retains the original link and its named definition. `link.formID` is absent for an entry-wide link. `usageLinks(forFormID:)` includes entry-wide and exact links in authored link order. A known form may return an empty array, and an unknown form returns `nil`. Entry lookup makes the same distinction for a known entry without restrictions and an unknown entry.

A reading's word use includes links for its explicit lexical selection. When the occurrence supplies only an entry, its evidence includes the entry-wide links. Shared spelling, shared speech and a paradigm cell with one candidate leave the form selection unspecified. Speech lookup exposes usage links separately on each stored form candidate, scoped to that candidate's entry and form. A spelling link passes through the evidence of its selected reading when present. Speech-only links and unlinked spellings carry no lexical selection.

When both scopes name one definition, the view retains both links. Rebuild the view with an edited definition to see the revision on each of its links. The dictionary reports the authored requirements and their scope. The explicit context check remains available through `checkUsageRestriction`. [Register and politeness](register-politeness.md)

## German and Japanese examples

One familiar-address definition applies to *du* and *ihr*. The constructed example supplies both an exact-form link and an entry-wide link for *ihr* to demonstrate how the scopes coexist. In the Japanese example, *食べます* (*tabemasu*) has a listener-politeness link. *召し上がる* (*meshiagaru*) retains a separate referent-honorific restriction, and *召し上がります* (*meshiagarimasu*) has both. These examples show authored positive markings and use opaque speech tokens to isolate the lookup behavior. [Reviewed linguistic controls](register-politeness.md#japanese-listener-and-referent)

Run [DictionaryUsage.swift](examples/DictionaryUsage.swift) with the [public example instructions](README.md#run-the-examples). The example saves and reopens schema 31 and supplies the same definitions and links to the reopened description. [Lookup tests](../../Tests/LingvaKitTests/DictionaryUsageTests.swift)
