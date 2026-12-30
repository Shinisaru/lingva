# Inspect the dictionary of a variety

Use the lookup operations on a `LanguageDescription`. Obtain the description from the variety’s configuration entry after loading, or use one just constructed from authored records. Each lookup stays within that description. A local entry, sense, form, system, or reading ID in another variety has no bearing on the result. [Runnable Swift example](examples/DictionaryLookup.swift) · [D51](../project/architecture.md#decision-register)

```swift
let write = description.inspectDictionaryEntry("write")
let read = description.lookupDictionarySpelling("read", in: "latin")
let pastSpeech = description.lookupDictionarySpeech(["rɛd"])
let pastUse = description.inspectDictionaryReading("past")
```

Entry inspection returns the original dictionary entry, including its senses, forms and optional paradigm. A cell’s form IDs identify the supplied variants on that entry. The inspection also returns direct derivations, uses from the prepared reading registry, and their linked spellings. WRITE can report *wrote* through its selected form and WRITER through a direct derivation. An unknown entry ID returns `nil`. A known entry can have an empty use list. [Paradigms](grammar.md) · [Derivations](derivations.md)

## Read the evidence

Spelling lookup compares exact text using canonical Unicode equality in the named system. Every matching spelling record is returned, including alternatives with the same text and records with no links. A spelling link retains its authored speech and reading targets. A reading-only link uses the prepared reading’s whole spoken sequence in the result. A speech-only link exposes its speech without assigning a lexical use.

Speech lookup compares an exact ordered sequence of phonological form IDs, with repetitions significant. The result separates declared lexical forms, registered readings, and spellings reached through links. It can therefore show a known form or reading even when no writing is supplied. An empty sequence has no spoken matches. Independent matches for a shared sound retain their own lexical entries and senses.

A word use includes its prepared reading and occurrence IDs, selected form and cell when supplied, and its detailed morpheme spans or whole-form claim. If the lexical reference selects a sense, the result reports `.selected`. Otherwise it reports `.candidates` with only that entry’s recorded senses, even if the list has one member. A form found by its own declared speech reports candidate senses and cells. It does not select among them.

| Link scope | Evidence |
| --- | --- |
| `.form` | The link selects a reading with one grammatical word that explicitly selects a lexical form, and there is no authored clause for that reading. |
| `.reading` | The link selects a reading in a wider context or without an explicit form spelling. *I wrote* is usage evidence for WRITE. The whole written sentence stays attached to the reading. |
| `.speechOnly` | The link supplies speech without a selected reading. |

These distinctions use the authored structure. If a one-word reading also has an authored clause, the link is reported as reading evidence. The classification does not depend on spaces or punctuation. In entry inspection, each linked reading retains its original words, and its resolved use list is filtered to the inspected entry.

Follow a [spelling link to its saved evidence](dictionary-spelling.md) to inspect ordered alternatives, link-specific exceptions and alignment groups. Choose the direct target or the exact reading and word occurrence. A silent group explicitly records silence. An omitted unit leaves that correspondence open.

Use [dictionary expression lookup](dictionary-expressions.md) to follow GIVE to GIVE UP. In *she gave it up*, *it* fills the object position. The expression’s components are *gave* and *up*. Inspect the selected sense of the expression separately from the lexical sense of GIVE.

## Inspect usage links after reopening

Pass [saved restrictions](saved-usage.md) and their links to the [dictionary usage view](dictionary-usage.md). For example, given a reopened `LanguageDescription` named `description`, you can inspect both entry-wide and exact-form links for GIVE.

```swift
if let clauses = description.clauses {
    let dictionary = try description.dictionaryWithUsageRestrictions(
        clauses.usageRestrictions, links: clauses.usageRestrictionLinks
    )
    let links = dictionary.inspectDictionaryEntry("give")?.usageLinks(forFormID: "base")
    if let links { print(links.count) }
}
```

The caller chooses which restrictions to check against a context. Ordinary dictionary calls on the description omit usage links.

## Ordering and examples

Stored form matches follow entry order and then form order. Reading matches follow the registered reading order, and their uses follow the grammatical word array. Spelling results follow writing system order and spelling order, with links within each spelling in their authored order. Candidate senses and cells keep their entry’s declaration order. Direct derivatives follow entry ID order. A word’s spoken coordinates remain available as evidence separately from its position in the grammatical word array.

The example returns base, past and participle through the spelling *read*. Querying the shared pronunciation /rɛd/ returns the past and participle readings separately. The Arabic controls retain the unmarked spelling’s links alongside their vocalized alternatives. Lookup reads the existing description, so rebuilding it after reload yields the same results. [Run the examples](README.md#run-the-examples) · [Reading spelling](reading-spelling.md) · [Lookup tests](../../Tests/LingvaKitTests/DictionaryLookupTests.swift)
