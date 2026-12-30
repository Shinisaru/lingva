# Check shared usage restrictions

Use `UsageRestriction` to define a named set of requirements once per variety. Each `UsageRestriction.Link` names the restriction and its lexical entry. A link can also select an exact form on that entry. A revision to the definition applies to all of its links when you supply the revised definition to the checker. [Runnable Swift example](examples/SharedUsageRestrictions.swift)

```swift
let familiar = UsageRestriction(
    id: "familiar", languageID: language.id,
    requirements: [.init(.politeness(.addressee), allowedValues: ["familiar"])]
)
let links: [UsageRestriction.Link] = [
    .init(languageID: language.id, restrictionID: familiar.id, entryID: "du"),
    .init(languageID: language.id, restrictionID: familiar.id, entryID: "ihr", formID: "ihr")
]
let result = try clauses.checkUsageRestriction(
    familiar.id, restrictions: [familiar], links: links,
    for: "word", context: context, in: reading
)
```

An entry link applies to an occurrence selecting that entry, including selections of any of its forms. An exact link requires the supplied entry and its explicitly selected form. A form ID that happens to match under another entry leaves the link inapplicable. If entry and form links both apply, the result lists both in authored order and evaluates the restriction once.

Call `validateUsageRestrictions(_:links:)` to check the definitions and links before using them. The check rejects blank or duplicate definition IDs, repeated links, foreign variety IDs and missing targets at their authored fields. Selecting a restriction without an applicable link throws at `restrictionID`. Each check validates its supplied reading and the declarations and links. Use `checkUsageRestrictionWithCoverage` with `language` and `wholeForms` for [validated whole-form coverage](whole-form-coverage.md).

## Inspect one selection and its context

A result identifies the shared definition, its applicable links, and the original usage-check evidence for the occurrence. Use `result.check` to inspect the selected lexical form and sense, participants, each observed value, and the outcome. The condition records the occurrence used for that check. `result.links` retains the entry or form scope of each applicable link.

Each call selects one restriction and supplies its own context. Other linked restrictions are evaluated in separate calls. Omitted required values leave a check unresolved, a known disallowed value conflicts, and a linked definition with an empty requirement list is unconstrained. Participant IDs resolve in the supplied interpretation. Two roles can name the same person and keep separate evidence.

## German and Japanese examples

The German control shares one familiar-address requirement across *du* and *ihr*. Revising the accepted label changes both checks. A separate polite-address restriction for *Sie* leaves the number addressed open. An omitted count stays unspecified even when the reading supplies plural agreement.

The Japanese control links the listener-politeness requirement to *食べます* and *召し上がります*. A separate referent-honorific restriction applies to the latter’s entry. The listener cue can fit while referent evidence is missing, even when both roles name one person. These checks use the positive markings and independently supplied labels in the [register and politeness controls](register-politeness.md).

Supply definitions and links directly or [save them with the description](saved-usage.md). Use the [dictionary view](dictionary-usage.md) to inspect their targets. The original `checkUsage` remains available for an individual authored condition.
