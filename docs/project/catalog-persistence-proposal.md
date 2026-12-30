# C04 · Saving grammatical rules and catalog information

**Approved for implementation, 2026-12-29.** Named grammatical rules belong to the language definition. After reopening a file, an author can inspect a rule, revise it and check a word by selecting the saved rule. The package baseline at `7548d4e` includes C03 and the [permanent compatibility tests](../../Tests/LingvaKitTests/LegacyConfigurationCompatibilityTests.swift). Version 25 adds two independent fields. Files that use neither retain their existing minimum version.

[Roadmap](toolkit-implementation-roadmap.md#1-grammatical-categories) · [D28–D32](architecture.md#decision-register) · [Catalog definitions](catalog-definitions-contract.md) · [Local usage](catalog-usage-contract.md) · [Feature checks](feature-checks-proposal.md) · [Compatibility baseline](toolkit-compatibility-brief.md#file-sketch-and-version-selection)

## What survives reopening

| Information | Treatment |
| --- | --- |
| Local grammar, forms, readings, word patterns and clause agreement | Keep the existing records. Preserve the difference between what a form says and what a word in a particular reading says. |
| Catalog selections | Store each local key, shared category, role, scope, value links and refinements with its variety. Keep unlinked values and independent uses of the same category. |
| Built-in catalog | Reference a fixed revision, initially 1. This is separate from the file version. Keep revision 1 available to later readers. Reject unsupported revisions explicitly. |
| Documented extensions | Include all contributed definitions and evidence in the file, including contributions without a selection. No network or separately installed extension is needed to reopen them. |
| Named feature rules | Store the rule ID, conditions, required local category and optional allowed values. Each variety owns its rules, including those using only local declarations. |
| Individual checks | The caller selects the word and supplies any comparison endpoints, group relationship and allowed pairs for that call. Ad hoc rules stay available. Recompute results and evidence from the original records. |

## Named rules

Store an optional `featureRules` array directly under `description.words`. This example asks whether the listener is included for a first-person group in the selected Lavukaleve pronoun pattern.

```json
{
  "featureRules": [
    {
      "id": "first-person-group",
      "when": { "person": ["first"], "pronoun-number": ["two", "many"] },
      "require": "listener-inclusion",
      "allowedValues": ["exclusive", "inclusive"]
    }
  ]
}
```

With this rule selected, both *el* and *mel* fit. A rule allowing only `inclusive` conflicts with *el*. The same rule ID can mean something different in a different variety. Saving a valid example that conflicts with a rule remains possible. Declaring a rule does not automatically apply it to every word.

- Reuse [WordStructure.FeatureRule](../../LingvaKit/Models/Grammar/WordStructure+FeatureChecks.swift). Provide a named throwing factory such as `WordStructure.withFeatureRules(…)` accepting the existing structure inputs and a rule array. Expose read-only lookup by ID. Allow editing by reconstructing the immutable structure with revised rules. Preserve the existing initializer and inferred function references.
- Pass the retrieved definition to the existing `checkFeatures` query. An explicit ad hoc definition with the same ID cannot overwrite or silently select a saved rule. Include named rules in equality so word and clause structures must agree. Keep the existing lexical references, selected forms and supplied readings intact.
- Require unique nonempty IDs within a variety. Validate every rule against `Grammar.categories` at construction and decoding, even if never invoked. All conditions must hold. An empty `when` is unconditional. Omitted `allowedValues` accepts any known applicable local value. Reject nulls, empty value sets, duplicate array members, unknown keys and undeclared values. Reuse C03 validation. Preserve the original index of a bad value before converting arrays to sets.
- Encode the literal keys of `when` unchanged. Sort rules by ID and set members by value for deterministic output. Omit an empty rule collection. Normalize an accepted empty array to absence. Treat rule IDs as stable across edits unless the author explicitly changes them. Persist no check result, inferred value or invocation-specific binding.

## Catalog record

Add one optional `catalogUsage` object under `description.words.grammar`. Clauses continue to share that grammar. This excerpt links the number of owners to built-in number. The corresponding local keys are already declared in the existing categories map.

```json
{
  "catalogUsage": {
    "builtInRevision": 1,
    "extensions": [],
    "selections": [
      {
        "localID": "possessor-number",
        "role": "possessor",
        "scope": "possession",
        "shared": { "namespace": "built-in", "id": "number" },
        "values": [
          {
            "localID": "pl",
            "shared": {
              "category": { "namespace": "built-in", "id": "number" },
              "namespace": "built-in",
              "id": "plural"
            }
          }
        ]
      }
    ]
  }
}
```

- Omit absent usage. An extension alone counts as usage. Preserve the existing normalization of built-ins alone with no selections. Require the revision and both arrays whenever usage is present. Reject null. Validate the revision before normalizing an otherwise valid object with two empty arrays to absent usage.
- Give each extension its namespace and arrays of categories, values and evidence. Mirror the [catalog fields](../../LingvaKit/Models/Grammar/GrammaticalCatalog.swift), including labels, definitions, evidence keys, claims, sources, languages and optional locators. A value carries the full category key and its own contributor namespace. Group contributions by contributor, even for values added to another namespace’s category.
- Write dictionaries and sets in deterministic order. Sort selections by literal local ID and extension records by namespace and full key. Preserve the order of selection value arrays and evidence links. Never sort incoming arrays before reporting a failing index. Use strict nested records. Preserve literal identifiers through both versioned files and paired snake-case coding of a bare entry.
- Resolve extensions together against the specified revision through `GrammaticalCatalog.adding`, then validate selections through `Grammar.withCatalog`. Preserve duplicate detection before indexing and distinguish unknown namespaces, categories, values and evidence. Never repair references by matching a label or another contributor.

## Versions and diagnostics

Keep 24 as the first version supporting descriptions. In [LanguageConfiguration](../../LingvaKit/Models/Language/Configuration/LanguageConfiguration.swift), raise the reader maximum to 25, compute the minimum separately for each entry, then take the maximum for a collection. Either named rules alone or catalog usage alone requires 25. Removing the last new declaration restores the earlier minimum where applicable. Splitting a mixed collection recovers each minimum. Older readers reject version 25. An unchanged legacy description continues to write version 24 byte for byte.

In the [word and grammar records](../../LingvaKit/Models/Language/Configuration/LanguageDescription+GrammarRecords.swift), check key presence before optional decoding. A v24 header rejects even `"catalogUsage": null` or `"featureRules": null`. A v25 file also rejects explicit nulls. A bare entry has no header. Preserve its paired coding behavior. Replace the temporary save guard only when the new record round-trips. Keep atomic writes.

Use the existing variety ID and full path, including the collection index once. For example, changing only the shared value ID to a nonexistent value on the second entry must identify `data/1/description/words/grammar/catalogUsage/selections/0/values/0/shared/id`. Locate a wrong namespace at its namespace field. An undeclared second allowed value in the first rule on the second entry must identify `data/1/description/words/featureRules/0/allowedValues/1`. Preserve existing paths outside catalog usage. Keep raw duplicate-key checks for versioned files, including escaped duplicates.

## Developer handoff

Developer 2 owns rule storage, catalog and rule encoding and decoding, version selection, diagnostics, tests and a runnable public example. Ship the domain and file changes together to avoid dropping rules. Run against the committed compatibility suite. Other assignments have no dependency on this implementation.

1. Replace the temporary [save-rejection tests](../../Tests/LingvaKitTests/GrammarCatalogUsageTests.swift) with positive checks for selections alone, extensions alone, both together, bare entries and collections. Continue checking that failures preserve an existing file.
2. Save two varieties with overlapping rule and local IDs, different allowed values and different refinements. Reopen, retrieve each stored rule by ID without reconstructing it, inspect each mapping and compare results and source paths with the original check. Exercise Hungarian possessed and possessor number, unknown owner identity and Lavukaleve listener inclusion. Omitted and explicitly unknown evidence must remain distinguishable.
3. Reopen the documented Cavineña extension with both event-order values and its evidence. Exercise a contribution to a built-in category, a reversed extension order and an unused extension. Require identical canonical output on repeated saves.
4. Corrupt a revision, local target, shared category, contributor, value and evidence reference independently. Test old headers, null, duplicate declarations, unknown nested fields and raw duplicate keys. Require the precise field and variety.
5. Cover rules only, catalog only, both and neither. Test edits and removal, a valid conflicting example, an unused invalid rule, duplicate rule IDs, an unconditional rule and unknown versus inapplicable evidence. Repeat Hungarian comparisons with same, different and unknown groups. No relationship carries to a later check.
6. Check v23, v24 and v25 alone, mixed and split, then run all package tests, Release, guides and frozen client diagnostics. Retain the legacy fixture bytes unchanged.
