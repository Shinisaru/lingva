# Language family hierarchy

Build a `LanguageFamilyHierarchy` from an existing `LanguageConfiguration`, family declarations and explicit associations to the configuration's flat labels. Each family has a stable ID, an editable display name and zero or more parent IDs. Display names can repeat.

```swift
let hierarchy = try LanguageFamilyHierarchy(configuration: configuration, families: [
    .init(id: "root", name: "Common family"),
    .init(id: "east", name: "Eastern group", parentIDs: ["root"]),
    .init(id: "west", name: "Western group", parentIDs: ["root"]),
    .init(id: "coast", name: "Coastal group", parentIDs: ["west", "east"])
], legacyGroups: [
    .init(familyName: "Legacy Coast", familyID: "coast")
])
let renamed = try hierarchy.renamingFamily("coast", to: "Coastal family")
```

This snippet assumes the supplied configuration's only populated family label is `Legacy Coast`. Associate each populated label with one stable ID. A label comparison uses the same string identity as the flat family view. Empty labels leave varieties unassigned. Unused associations can be reused with split files, and separate labels can be explicitly associated with the same stable ID. Renaming a display name returns a new hierarchy and preserves the ID, parent links and label associations.

## Inspect families and variety records

- `family(id:)` supplies the family's display name and direct parent IDs in authoring order.
- `ancestors(of:)` and `descendants(of:)` list each reachable family once in stable ID order. A diamond can keep both direct parents and still list the shared ancestor once.
- `directMembers(of:)` returns the configuration entries assigned directly to the family. `members(of:)` includes entries inherited through descendant families. Both preserve configuration order. A member reached through two branches occurs once.

A query for an unknown family ID returns nil. A known family with no matching entries or links returns an empty list. Member entries carry their original language and optional description, so each variety keeps its vocabulary, grammar and typed language relations. Typed relations supply no family links.

## Validation and example

Invalid references throw `LanguageFamilyHierarchy.ValidationError` with an authored path. A missing parent, self-link or cycle-closing edge reports its `families/<index>/parentIDs/<index>` field. An unmapped populated label points to the owning entry's `familyName`.

The initializer above builds an in-memory hierarchy from a flat configuration. Use [saved families](saved-families.md) to attach the metadata to the configuration for later use. [Split and reassemble selections](family-splits.md) to keep all ancestor paths for selected varieties and detect conflicting declarations. The [runnable example](examples/FamilyHierarchy.swift) uses a synthetic diamond and a separate root to show inheritance, renaming and typed variety relations. See [configuration files](README.md#configuration-files) for the flat format.
