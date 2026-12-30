# M01 · Connecting grammatical uses to word forms

**Approved for implementation, 2026-12-29.** The package baseline is `c481e01`. The same form can serve several grammatical purposes, and one purpose can have several forms. Let the author record those connections in the dictionary and select a particular use in a reading.

[D27 and D33](architecture.md#decision-register) · [R35](requirements.md#approved-scope-from-the-project-owner) · [M01 roadmap](toolkit-implementation-roadmap.md#2-lexemes-and-word-forms) · [Tested baseline](lexeme-form-baseline.md)

## What an author would describe

A *lexeme* is one dictionary entry across its inflected forms. Its *paradigm* lists grammatical possibilities. Each *cell* is one combination of local grammatical values, such as plural or past tense. A cell can point to any number of known forms belonging to that entry.

| Entry | Cells and known forms | What a check should tell us |
| --- | --- | --- |
| MOUSE | Singular → *mouse*. Plural → *mice*. | A claim of singular on *mice* conflicts with the supplied evidence. |
| GO | Past → *went*. | The whole form can fill the past cell without a separate past suffix. |
| SHEEP | Singular and plural both point to the same *sheep* form. | A bare form leaves both possibilities open. Explicitly selecting plural supplies number without writing a new feature on the word. |
| LEARN | Past → *learned*, *learnt*. | Selecting past leaves the form open. Neither variant takes priority. |
| READ | Past and participle can point to the same stored form. | Preserve distinct uses with shared spelling and pronunciation. Continue supporting descriptions with two separate form IDs. |

## Three states for missing forms

An author can explicitly declare that an entry has no possible form for a particular combination in this variety. Only that declaration establishes a gap.

| State | What the author supplied | Behavior |
| --- | --- | --- |
| Unrecorded | No cell for this combination | Leave the question open. Never create a cell from silence. |
| Unknown form | An ordinary cell with no linked forms | The author recognizes the possibility. Allow selection of the cell without selecting a form. |
| Unavailable | A cell explicitly marked unavailable | The author rules the combination out for this entry. Reject form links and attempts to select it. |

Use a synthetic test entry with an explicitly unavailable plural. Verify that the declaration does not prohibit plurals elsewhere. The English examples above make no such claim. Inspection must distinguish all three cases. A linked form with unknown internal structure still counts as a known form.

## Selection and evidence

1. Give each cell a stable ID unique within its entry, a nonempty bundle of declared local category and value IDs, and a list of distinct form IDs local to that entry. Reject broken or contradictory links at construction, even when unused. Multiple variants belong together in one cell. Reject duplicate bundles within one entry. Use separate local feature values when the grammar distinguishes two uses.
2. Allow an occurrence to select a cell with or without a form. When both are explicitly selected, require a declared link between them. An unlisted link is missing support for that particular pairing. It does not declare a grammatical gap.
3. Without an explicit selection, report compatible candidates and the evidence distinguishing them. For *sheep*, known plural evidence supports the plural cell. A single recorded cell alone cannot settle a partial paradigm. Never choose by list order, spelling or pronunciation. Preserve an omitted assertion and an explicit unknown separately.
4. An explicitly selected cell supplies its values to named feature checks and agreement. Preserve the original cell, form and occurrence claims and their source paths. Report an actual contradiction at its authored field. Do not copy a resolved value into another source. A cell supplies no overt expression, zero marker, segment ownership or new morpheme. Keep joint compatibility checks on exact morpheme bundles.

## Example for the Swift client

This sketch shows why cells and forms need separate identities. Both cells use the same local form ID. The grammar for this example declares `number` with local values `sg` and `pl`.

```swift
let sheep = WordEntry.withParadigm(
    id: "sheep", senses: [], forms: [WordForm(id: "base")],
    cells: [
        .init(id: "singular", values: ["number": "sg"], formIDs: ["base"]),
        .init(id: "plural", values: ["number": "pl"], formIDs: ["base"])
    ]
)
let reference = PreparedGrammaticalReading.Word.LexicalReference.selectingCell(
    entryID: sheep.id, cellID: "plural", formID: "base"
)
```

As with other entries, validate the declarations when constructing a word structure with the variety's grammar. A reference selecting a cell without a form is also valid. It leaves the choice of variant open.

## Swift API and developer handoff

Extend [WordEntry](../../LingvaKit/Models/Grammar/WordEntry.swift) with an optional paradigm through a named `withParadigm` factory. Expose `WordEntry.ParadigmCell` and an entry-local collection. Add a named `selectingCell` factory to the [lexical reference](../../LingvaKit/Models/Grammar/PreparedGrammaticalReading.swift). Expose inspection through `WordStructure.inspectParadigm(on:in:)`. Keep the existing initializers, factories, function references and selection-free behavior intact.

Developer 1 owns this change from validation through inspection. [Word validation](../../LingvaKit/Models/Grammar/WordStructure+Validation.swift), [feature checks](../../LingvaKit/Models/Grammar/WordStructure+FeatureChecks.swift) and [clause validation](../../LingvaKit/Models/Grammar/ClauseStructure+Validation.swift) need a consistent account of the same evidence.

- Exercise every row above, all three missing-form states, two entries reusing a cell ID, an unused broken link, a contradictory combination and unresolved alternatives. Confirm the same answers through a Swift client outside the package.
- Keep M01 in memory as scheduled. Until M05 can store the new records, reject any save that would discard a cell or selection, before replacing the destination. Cover bare entries, single and mixed configurations and word structures supplied through clauses. Confirm unaffected v25 files still reopen with their named rules and catalog intact.
- Keep regular patterns, exception policies, derivation and persistence in M02–M05. F01–F03 address whole forms used in readings without detailed segment ownership. The M01 dictionary can describe *went* without claiming a past suffix. Existing projection checks remain in force.
- Run the focused and full suites, Release, guides, frozen compatibility client and independent review. No generation or automatic analysis is included.
