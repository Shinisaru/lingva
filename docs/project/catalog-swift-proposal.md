# C02 · Using the grammatical catalog from Swift

**Approved for implementation, 2026-12-29.** Add optional catalog information to [Grammar](../../LingvaKit/Models/Grammar/Grammar.swift). Existing callers can continue declaring local categories exactly as they do today. A caller who opts in can inspect what a local value means, whose feature it describes and which documented definition it uses. Until C04, reject a save that would lose this information.

[Roadmap](toolkit-implementation-roadmap.md#1-grammatical-categories) · [D28–D30](architecture.md#decision-register) · [Definitions](catalog-definitions-contract.md) · [Usage](catalog-usage-contract.md) · [Compatibility](toolkit-compatibility-brief.md)

## What authors could express

In Hungarian *kutyájuk* (“their dog”), one word describes one dog and multiple owners. An author could link two local keys to the same built-in category. The example uses the approved Swift API.

```swift
let number = GrammaticalCatalog.CategoryKey.builtIn("number")
let values: [Grammar.ValueSelection] = [
    .init(localID: "sg", shared: number.builtInValue("singular")),
    .init(localID: "pl", shared: number.builtInValue("plural"))
]
let grammar = try Grammar.withCatalog(
    languageID: "hu-example",
    categories: ["possessed-number": ["sg", "pl"], "possessor-number": ["sg", "pl"]],
    morphemes: [],
    catalog: .builtIn,
    selections: [
        .init(localID: "possessed-number", shared: number, role: "possessed",
              scope: "possession", values: values),
        .init(localID: "possessor-number", shared: number, role: "possessor",
              scope: "possession", values: values)
    ]
)
let ownerNumber = grammar.catalogUsage?.selections["possessor-number"]
```

This declares the choices. A supplied word can carry `possessed-number = sg` and `possessor-number = pl` in its existing feature map. The declaration leaves the identity of the owners open. C03 handles agreement, contradictions between a form and a word, and explicit links across words.

In a pronoun example, two varieties could link local `many` to shared `plural`. The [English and Lavukaleve profiles](catalog-usage-contract.md#independent-pronouns) could refine it to “two or more” and “more than two” respectively. Represent the explanation as optional text in C02. Executable limits require an authored rule. Selecting plural alone never requires a listener-inclusion feature.

## Swift contract

| Surface | Behavior |
| --- | --- |
| `GrammaticalCatalog.builtIn` | Immutable definitions for the [34 categories and 160 pairs](catalog-research.md) with inspectable evidence. Keep the entries in dedicated data files separate from validation code. |
| `CategoryKey` and `ValueKey` | Hashable keys carry all D29 components. The convenience calls above supply the built-in namespace. Explicit keys can reference another contributor under the same category. Never parse a display label or a local ID to recover identity. |
| `try catalog.adding(extensions)` | Build a new catalog from documented contributions. Check duplicate full keys before indexing. Resolve all category and evidence references against the combined input regardless of order. Require definitions and supporting evidence. Linguistic review verifies attestation. |
| `Grammar.withCatalog(…)` | Named throwing factory with the arguments shown above. Reuse existing local validation. Preserve the exact old initializer, including its function-reference type. `Grammar.categories` remains the sole list of locally permitted assignments. |
| `Grammar.CategorySelection` | One local key, one shared category, optional role and scope, and an array of value selections. Use the local key as the default distinction on the current record. Name the roles or dimensions explicitly when multiple local keys select the same category. Scope identifies a local context. Neither identifier binds participants across words. |
| `Grammar.ValueSelection` | One declared local value, at most one optional shared key in the selected category and optional refinement text. Permit partial mappings and multiple local values pointing to one shared definition. Preserve each local value separately. |
| `grammar.catalogUsage` | Optional immutable catalog and selections indexed by local ID. Preserve extensions even with zero selections. Normalize built-ins alone with no selections to absent usage, as in legacy grammars. Compare authored usage in equality so [word and clause structures](../../LingvaKit/Models/Language/Configuration/LanguageDescription.swift) must agree. |

Use immutable, public, `Sendable` value types with explicit public initializers. Validate authored arrays before building lookup maps. Report the later duplicate or the broken reference at its original field and index. Preserve the variety ID in grammar diagnostics. Reject mismatched category anchors and undeclared local targets. Equal labels confer no permissions. Keep separate dimensions such as perfect and progressive possible on the same predicate.

## Saving safely

The [v24 grammar record](../../LingvaKit/Models/Language/Configuration/LanguageDescription+GrammarRecords.swift) writes only categories and morphemes. Attaching the catalog directly to a grammar keeps the same information available to both word and clause checks. A separate caller-owned mapping could be omitted when passing that grammar on.

Until C04, check for catalog usage at the start of [LanguageConfiguration.Entry.encode(to:)](../../LingvaKit/Models/Language/Configuration/LanguageConfiguration.swift). Throw `LanguageConfigurationError.invalidField` with the variety ID and coding path followed by `description/words/grammar/catalogUsage`. Explain that the current format cannot save catalog information. This covers direct entry encoding and both single and mixed files. Leave the destination untouched on failure. Preserve the existing reader, writer version selection and exact bytes for unchanged legacy configurations. C04 needs a separate file-format decision.

## Developer handoff

Start both tasks at the commit approving this proposal. Its package baseline is `d971241`. Use separate worktrees and the existing independent reviewer. Agree on the public key and lookup signatures first.

| Task | Ownership and checks |
| --- | --- |
| C02.1 · Catalog and extensions | Developer 1 owns new catalog types, built-in data, evidence and catalog tests. Compare the exact inventory to the research tables. Exercise Cavineña, repeated bare IDs, two contributors under one category, reversed load order, duplicate full keys, missing evidence and unresolved references. |
| C02.2 · Local use and compatibility | Developer 2 owns `Grammar`, selection types, the save guard, usage tests and a public example. Prepare legacy and negative fixtures in parallel. Compile the integration against the reviewed C02.1 types in the second worktree. Avoid duplicate public definitions. |

For C02.2 test both Hungarian roles, independent aspect dimensions, partial and many-to-one mappings, isolated refinements and an undeclared local value. Test differing usage in word and clause grammars. Check direct entry encoding, single and mixed saves, selection-only and extension-only usage, original destination bytes and the failing entry index. Reproduce the [B03 compatibility checks](toolkit-compatibility-brief.md) using the frozen B02 clients. The lead repeats package tests, a Release build and the public example on the combined change before requesting acceptance. Commits require separate authorization.
