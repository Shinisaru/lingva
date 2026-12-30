# Reopen and revise saved usage

[IntegratedSavedUsage.swift](examples/IntegratedSavedUsage.swift) saves and reopens *Could you give it up?* and a second variety on schema 32. The question, request and unspecified intent share the same interrogative form and relinquishment sense of GIVE UP. The bare form of GIVE has whole-form coverage at zero-based spoken position 2. *It* stays the separate object. The event links the listener and possession to their respective arguments, and scope stays unspecified. The segment IDs serve as placeholders for coverage. [Schema 31 control](integrated-usage.md)

## Inspect the saved evidence

Supply the reopened definitions and ordered links to the explicit dictionary view. The example uses entry-wide and exact-form links for GIVE. The view retains both links on the selected form and shows them in the reading and the expression's component evidence. Exact speech lookup distinguishes the single lexical form from the complete spoken reading. Looking up the complete sentence spelling leads to that reading and its expression evidence. [Dictionary usage](dictionary-usage.md)

```swift
let dictionary = try description.dictionaryWithUsageRestrictions(
    clauses.usageRestrictions, links: clauses.usageRestrictionLinks
)
let formLinks = dictionary.inspectDictionaryEntry("give")?.usageLinks(forFormID: "base")
let checks = try description.checkSavedUsage(in: interpretation, language: language)
```

The definition, selection and context are saved inputs. The context check recomputes the outcome after reload. The same definition is evaluated once per selection even when two links apply. [Saved usage](saved-usage.md)

## Rotate context and revise the file

The register labels illustrate an authored policy for this example. The client writes three collections so the ability question, request and unspecified intent each occur once with each context.

| Supplied register | Before revision | After revision |
| --- | --- | --- |
| `conversation` | Fits | Conflicts |
| `ceremony` | Conflicts | Fits |
| Omitted | Insufficient information | Insufficient information |

The revision allows `ceremony` and assigns a request to the interpretation whose intent was open. The contexts stay as supplied. The UP restriction stays unconstrained, and the neighboring variety's own rule and example stay intact despite overlapping entry, form and restriction IDs and a shared descriptive alias.

An invalid edit supplies an addressee from the neighboring variety. Validation identifies `en-us-i01` and `description/clauseReadings/2/usageSelections/0/context/participants/addressee` before the candidate can be saved. The client compares the previous file's bytes and reopens it to repeat the checks. The tests also load an invalid candidate separately and verify the collection index in the error. [Public API tests](../../Tests/LingvaKitTests/IntegratedSavedUsageTests.swift)

## Split and reassemble

The two flat entries retain distinct language IDs, typed relations and family labels. The client supplies family metadata to the in-memory hierarchy, saves and reopens each selection, then reattaches the metadata and reassembles in the original entry order. The reassembled schema 32 file matches the revised collection byte for byte. An equivalent fixture without usage records saves and reopens on schema 31. [Family splits](family-splits.md)

Set `example=IntegratedSavedUsage` in the [public example instructions](README.md#run-the-examples). The client removes its temporary files. Pass a new output path to keep the revised collection from the first rotation.

```sh
.build/guide-examples/IntegratedSavedUsage .build/integrated-saved-usage-v32.json
```
