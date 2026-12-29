# Derivations

Record a derivation when an author identifies a base for a separate dictionary entry in the same variety. For example, the author can link WRITER and REWRITE to WRITE. Each entry keeps its own senses, forms and cells. The past form *wrote* stays in the paradigm of WRITE.

A derived entry can have one direct base, and a base can have several direct derivatives. Links can form a chain, such as WRITE → REWRITE → REWRITER. A recorded link expresses the author's analysis. An absent link leaves the relationship unspecified. Shared sound, spelling, meaning or family membership supplies no link.

## Record and look up links

Pass the complete list of authored links to `replacingDerivations(_:)`. The method returns a validated copy and preserves the entries, grammatical checks and exceptions already in the word structure.

```swift
let linked = try words.replacingDerivations([
    .init(baseEntryID: "write", derivedEntryID: "writer"),
    .init(baseEntryID: "rewrite", derivedEntryID: "rewriter"),
    .init(baseEntryID: "write", derivedEntryID: "rewrite")
])

let writerBase = try linked.directBase(of: "writer") // WRITE
let writeDerivatives = try linked.directDerivatives(of: "write") // REWRITE, WRITER
let rewriterBase = try linked.directBase(of: "rewriter") // REWRITE
```

`directDerivatives(of:)` returns direct derivatives in entry-ID order. To explore a chain, call the lookup again with the returned entry's ID. For an existing entry with no recorded links in the requested direction, `directBase(of:)` returns `nil` and `directDerivatives(of:)` returns an empty list. An unknown ID throws at `entryID`. The `derivations` property lists the authored links in derived-entry-ID order.

Creating the copy checks both endpoints in the same word structure. Unknown endpoints, self-links, duplicates, a second direct base and cycles throw at the authored declaration index and field. Replacing with an empty list removes all derivation links from the copy.

## Save behavior

Derivation links are available in memory until M05 adds persistence. Direct encoding and configuration saves reject otherwise savable descriptions carrying links at `description/words/derivations`. This includes word structures supplied through clauses. Existing diagnostics for other unsupported data still apply. A failed save leaves the destination unchanged.

Set `example=Derivations` in the [example build commands](README.md#run-the-examples) to run [Derivations.swift](examples/Derivations.swift).
